# frozen_string_literal: true
module Cmdb
  module Client
    class DeviceDataProcessIdentifier
      include Cmdb::Probe::Util
      include Cmdb::CmdbHelper
      include Cmdb::Discovery::DiscoveryHelper

      SNMP_TYPES = %w(printer router switch access_point firewall snmp)

      attr_reader :probe, :scan_agent, :current_account, :payload, :params, :is_cloud_discovery, :cloud_asset, :cloud_discovery_client, :process_sw, :retry_method
      def initialize(params, probe, scan_agent, cloud_discovery_client_obj)
        @params = params
        @payload = @params['items'].last
        @current_account = Account.current
        @probe = probe
        @scan_agent = scan_agent
        @cloud_asset = nil
        @is_cloud_discovery = false
        @cloud_discovery_client = cloud_discovery_client_obj
        @process_sw = false
        @retry_method = 'no_retry'
        @is_sccm_probe = probe.present? && probe.sccm?
      end

      def call
        return if payload['CloudInfo'].nil? || (probe && process_via_hardware_discovery)
        begin
          process_cloud_info
        rescue => e
          Rails.logger.error("Error occurred while processing cloud info: #{payload['CloudInfo']} for account #{current_account.id} | message: #{e.message} | backtrace: #{e.backtrace}")
        end
      end

      def process_via_hardware_discovery
        @is_sccm_probe || SNMP_TYPES.include?(payload["Device"]["type"].downcase)
      end

      def process_cloud_info
        check_under_both_hierarchies
        @is_cloud_discovery = true if @cloud_discovery_client.more_than_one_asset_matched && !@is_cloud_discovery
        @cloud_asset = @cloud_discovery_client.cloud_asset
      end

      def check_under_both_hierarchies
        process_cloud_info_based_on_recon_v2
        set_is_cloud_discovery and return if @cloud_discovery_client.cloud_asset.present?
        if current_account.itam_cloud_compute_old? # existing cloud discovery customers will only have old hierarchy once D42 phase one is enabled
          change_to_cloud_hierarchy
          search_in_cloud_hierarchy
          @is_cloud_discovery = @process_sw = true and return if @cloud_discovery_client.cloud_asset.present?
          retry_logic and return
        end
        change_to_hardware_hierarchy
        find_by_serial_number_or_hostname
        set_is_cloud_discovery if !@is_cloud_discovery && cloud_info_present? # setting cloud_discovery true to create under h/w hierarchy
      end

      def find_by_serial_number_or_hostname
        find_or_ignore_by_serial_number if !@cloud_discovery_client.vmware_host_payload? && payload["Device"]["serial_number"].present?
        return if @cloud_discovery_client.cloud_asset.present?
        find_or_ignore_by_hostname if find_by_hostname?
      end

      def find_by_hostname?
        return false if payload["Device"]["name"].blank?
        cloud_provider_identifier = Cmdb::Client::CloudProviderIdentifier.new(item_data: payload, serial_number: payload['Device']['serial_number']&.strip)
        cloud_provider_identifier.provider.present? || cloud_provider_identifier.virtual_machine? # retaining the condition we have in discovery_handler
      end

      def set_is_cloud_discovery
        @is_cloud_discovery = true
      end

      def search_in_cloud_hierarchy
        cloud_info_presence_and_asset_matched_by_instance_id? || ( probe.present? ? cloud_asset_matched_by_identifier_digest? : @cloud_discovery_client.cloud_asset.present?  )
      end

      def cloud_info_presence_and_asset_matched_by_instance_id?
        cloud_info_present? && cloud_asset_matched_by_instance_id?
      end

      def retry_logic
        return false unless @cloud_discovery_client.cloud_discovery_with_app_installation?
        probe.present? ? probe_retry_logic : scan_agent_retry_logic
      end

      def probe_retry_logic
        store_payload_for_later_processing if !cloud_asset_matched_by_instance_id? && !@cloud_discovery_client.vmware_host_payload?
        @is_cloud_discovery = true
      end

      def scan_agent_retry_logic
        @retry_method = @cloud_discovery_client.retry_software_update?
        @is_cloud_discovery = true
      end

      def process_cloud_info_based_on_recon_v2
        change_to_hardware_hierarchy
        probe.present? ? probe_recon_v2 : scan_agent_recon_v2
      end

      def probe_recon_v2
        if cloud_info_present?
          cloud_asset_matched_by_instance_id?
        else
          @cloud_discovery_client.cloud_asset_matched_by_uuid?
        end
      end

      def scan_agent_recon_v2
        if cloud_info_present?
          cloud_asset_matched_by_instance_id? || ( !@cloud_discovery_client.more_than_one_asset_matched && scan_agent.config_item_id.nil? )
        else
          cloud_asset_linked_to_scan_agent? || @cloud_discovery_client.cloud_asset_matched_by_uuid?
        end
      end

      def find_or_ignore_by_serial_number
        serial_no_matched_assets = find_by_serial_number
        return if serial_no_matched_assets.blank?
        set_asset_and_cloud_discovery(serial_no_matched_assets.first) and return if serial_no_matched_assets.length == 1
        touched_by_cloud = assets_touched_by_cloud(serial_no_matched_assets)
        return if touched_by_cloud.blank?
        if touched_by_cloud.length == 1
          set_asset_and_cloud_discovery(touched_by_cloud.first)
        else
          @is_cloud_discovery = true
          @cloud_discovery_client.more_than_one_asset_matched = true
          Rails.logger.error("Ignoring the asset payload as more than one cloud discovered assets found with same serial number: #{payload["Device"]["serial_number"]} for account #{current_account.id}")
        end
      end

      def find_or_ignore_by_hostname
        hostname_matched_assets = find_by_hostname
        return if hostname_matched_assets.blank?
        set_asset_and_cloud_discovery(hostname_matched_assets.first) and return if hostname_matched_assets.length == 1
        touched_by_cloud = assets_touched_by_cloud(hostname_matched_assets)
        if touched_by_cloud.length == 1
          set_asset_and_cloud_discovery(touched_by_cloud.first)
        else
          @is_cloud_discovery = true
          @cloud_discovery_client.more_than_one_asset_matched = true
          Rails.logger.error("Ignoring the asset payload as more than one asset found with same hostname: #{payload["Device"]["name"]} for account #{current_account.id}")
        end
      end

      def set_asset_and_cloud_discovery(asset)
        @is_cloud_discovery = true
        scan_agent ? @cloud_discovery_client.link_asset_to_scan_agent(asset) : (@cloud_discovery_client.asset = asset)
      end

      def find_by_serial_number
        computer_ci_types = Cmdb::CiType::ci_types_by_ref_id_cache[Cmdb::CmdbConstants::CI_TYPES[:computer]].subtree_ids
        current_account.config_items.select("cmdb_config_items.*").joins("inner join cmdb_ci_level_0_fields on cmdb_config_items.id=cmdb_ci_level_0_fields.config_item_id and cmdb_config_items.account_id=cmdb_ci_level_0_fields.account_id").
          where(["cmdb_config_items.ci_type_id in (?) and cmdb_ci_level_0_fields.string_ci_02=?", computer_ci_types, payload["Device"]["serial_number"].strip])
      end

      def find_by_hostname
        computer_ci_types = Cmdb::CiType::ci_types_by_ref_id_cache[Cmdb::CmdbConstants::CI_TYPES[:computer]].subtree_ids
        current_account.config_items.select("cmdb_config_items.*").joins("inner join cmdb_ci_level_1_fields on cmdb_config_items.id=cmdb_ci_level_1_fields.config_item_id and cmdb_config_items.account_id=cmdb_ci_level_1_fields.account_id").
          where(["cmdb_config_items.ci_type_id in (?) and cmdb_ci_level_1_fields.string_ci_50=?", computer_ci_types, payload["Device"]["name"].strip])
      end

      def assets_touched_by_cloud(assets)
        touched_by_cloud = []
        assets.each { |asset| touched_by_cloud << asset if (asset.sources.pluck(:name) & [AUTHORS_LABEL[AWS_DISCOVERY_AUTHOR], AUTHORS_LABEL[VMWARE_VCENTER_DISCOVERY_AUTHOR]]).present? }
        touched_by_cloud
      end

      def cloud_asset_linked_to_scan_agent?
        @cloud_discovery_client.cloud_asset.present?
      end

      def cloud_asset_matched_by_instance_id?
        @cloud_discovery_client.cloud_asset_matched_by_instance_id?
      end

      def cloud_info_present?
        @info_present ||= @cloud_discovery_client.cloud_info_present?
      end

      def cloud_asset_matched_by_identifier_digest?
        @cloud_discovery_client.cloud_asset_matched_by_identifier_digest?
      end

      def store_payload_for_later_processing
        Rails.logger.info("Storing payload in s3 for later processing after cloud asset is created for the account #{current_account.id}: Payload: #{params['items'].last['CloudInfo']}")
        s3_path = "#{current_account.id}/#{@cloud_discovery_client.provider}/#{@cloud_discovery_client.item_id}"
        set_probe_id_in_payload # Need this id to set last_updated_source_id for the cloud asset after updating software installation from s3
        store_in_s3(s3_path, params.to_json, S3_CONFIG[:cloud_vm_discovery_bucket])
        @retry_method = 'every_day'
      end

      def set_probe_id_in_payload
        params[:probe][:id] = probe.id
      end

      def change_to_cloud_hierarchy
        @cloud_discovery_client.new_hierarchy = false
      end

      def change_to_hardware_hierarchy
        @cloud_discovery_client.new_hierarchy = true
      end
    end
  end
end
