# frozen_string_literal: true
module Asset
  module CloudDiscovery
    class SoftwareInstallationUpdater < ApplicationService
      include Cmdb::CmdbHelper

      def initialize(cloud_asset, provider_type)
        @cloud_asset = cloud_asset
        @provider = provider_type
        @item_id = @provider.eql?('VMWARE_VCENTER') ? @cloud_asset.cmdb_ci_level_2_field&.read_attribute(Cmdb::CiLevel_2Field.vcenter_vm_bios_uuid_field) : @cloud_asset.cmdb_ci_level_1_field&.read_attribute(Cmdb::CiLevel_1Field.cloud_item_id_field)
      end

      def call
        Rails.logger.info("More than one vmware cloud asset found with bios uuid - #{item_id} for account_id:#{current_account.id}") and return if provider.eql?('VMWARE_VCENTER') && more_than_one_asset_match_for_bios_uuid?
        @probe_asset_payload = fetch_payload_from_s3
        return if probe_asset_payload.blank?
        @probe_data_hash = probe_asset_payload['items'].last
        @device_info = Cmdb::Client::DeviceInfoProvider.new(probe_data_hash)
        upsert_installations = Cmdb::Discovery::InstalledApplicationsUpsert.call(cloud_asset, probe_data_hash, true) if allow_software_discovery?(current_account, non_linux_machine?(os_name, nil))
        Rails.logger.error("Error occurred in upserting software installations for cloud_asset #{item_id}:#{provider} for account_id:#{current_account.id} - #{upsert_installations[:error]}") if upsert_installations.present? && !upsert_installations[:success]
        set_last_updated_source_and_hash_values_for_asset
      end

      private

      attr_reader :cloud_asset, :provider, :item_id, :probe_asset_payload, :probe_data_hash, :device_info

      def fetch_payload_from_s3
        s3_path = "#{current_account.id}/#{provider}/#{item_id}"
        return {} unless CloudAdapter::Storage.exists?(s3_path, S3_CONFIG[:cloud_vm_discovery_bucket])
        JSON.parse(CloudAdapter::Storage.read(s3_path, S3_CONFIG[:cloud_vm_discovery_bucket]))
      end

      def more_than_one_asset_match_for_bios_uuid?
        vm_asset_type = Cmdb::CiType::ci_types_by_ref_id_cache[Cmdb::CmdbConstants::CI_TYPES["#{provider.downcase}_vm".to_sym]]
        conditions = ActiveRecord::Base.send(:sanitize_sql_array, ["cmdb_config_items.ci_type_id in (?) AND #{Cmdb::CiLevel_2Field.vcenter_vm_bios_uuid_table_column} = ?", vm_asset_type.subtree_ids, item_id])
        Cmdb::ConfigItem.active.joins(:cmdb_ci_level_2_field).where(conditions).count > 1
      end

      def os_name
        device_info.os_name
      end

      def set_last_updated_source_and_hash_values_for_asset
        cloud_asset.from_discovery = true
        if probe_data_hash["Device"]["serial_number"].present?
          fields_values_for_hash = [ probe_data_hash["Device"]["serial_number"], device_info.mac_address, probe_data_hash["Device"]["uuid"], Cmdb::CiType.cloud.ref_id ]
          cloud_asset.identifier_hash = Asset::AssetMd5HashGenerator.call(fields_values_for_hash)
        end
        cloud_asset.last_updated_source = Cmdb::CmdbHelper::AUTHORS_LABEL.invert[RequestStore.store[:discovery_author]]
        cloud_asset.last_updated_source_id = get_probe_id
        cloud_asset.level_field_attributes = { "cloud_last_audit_date_#{Cmdb::CiType.cloud.id}" => probe_data_hash["Device"]["last_audit_time"] || get_audit_date(probe_data_hash["AuditInfo"]) }
        cloud_asset.save!
      end

      def get_probe_id
        probe_asset_payload['probe']['id']
      end
    end
  end
end
