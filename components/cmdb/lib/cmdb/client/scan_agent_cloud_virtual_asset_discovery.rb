# frozen_string_literal: true
module Cmdb
  module Client
    class ScanAgentCloudVirtualAssetDiscovery < Cmdb::Client::CloudVirtualAssetDiscovery
      attr_reader :scan_agent

      def initialize(args)
        super(args)
        @scan_agent = args[:scan_agent]
      end

      def retry_software_update?
        # find asset with provider and item ID
        set_asset(scan_agent.config_item) and return 'no_retry' if cloud_asset_associated?
        matched_assets = find_cloud_vm_asset
        (log_error('Asset not found') and return 'every_day') if matched_assets.blank?
        # asset found no need to retry
        log_error('More than one asset match found') and return if matched_assets.size > 1
        link_asset_to_scan_agent(matched_assets.first)
        # log_error('Could not update deactivated asset through discovery') if asset.deactivated_asset?
        'no_retry'
      end

      def cloud_asset_matched_by_instance_id?
        set_asset(scan_agent.config_item) and return true if cloud_asset_associated?
        matched_assets = find_cloud_vm_asset
        is_matched = false
        if matched_assets.blank?
          log_info('Asset not found')
        elsif matched_assets.size > 1 # more than one asset with same uuid for vmware vcenter vms.
          log_info('More than one asset match found')
          @more_than_one_asset_matched = true
        else
          is_matched = true
          link_asset_to_scan_agent(matched_assets.first)
        end
        is_matched
      end

      def cloud_asset_matched_by_uuid? # for azure vms alone, uuid is same as instance_id
        return if uuid.blank?
        asset = azure_vm_asset_by_uuid
        link_asset_to_scan_agent(asset) if asset.present?
        asset.present?
      end

      def cloud_asset
        cloud_asset_linked_to_scan_agent? ? scan_agent.config_item : nil
      end

      def link_asset_to_scan_agent(asset)
        @asset = asset
        unlink_asset(asset.id)
        scan_agent.reload.update(ci_display_id: asset.display_id, config_item_id: asset.id, updated_at: Time.current)
      end

      def set_asset(asset)
        @asset = asset
      end

      private

      def cloud_asset_linked_to_scan_agent?
        scan_agent.present? && scan_agent.config_item.present? && (@new_hierarchy ? (@asset && scan_agent.config_item.is_computer?) : scan_agent.config_item.cloud? )
      end

      def unlink_asset(config_item_id)
        Itil::ScanAgent.where(config_item_id: config_item_id).find_each { |scan_agent| scan_agent.update(config_item_id: nil) }
      end

      def cloud_asset_associated?
        scan_agent.present? && scan_agent.config_item.present? && vm_asset_type.subtree_ids.include?(scan_agent.config_item.ci_type_id) && item_id_matched?
      end

      def item_id_matched?
        if vmware_vcenter_vm?
          asset_item_id = vcenter_vm_bios_uuid_field
        else
          asset_item_id = item_id_field
        end
        (asset_item_id == item_id)
      end

      def vcenter_vm_bios_uuid_field
        @new_hierarchy ? scan_agent.config_item.cmdb_ci_level_3_field&.read_attribute(Cmdb::CiLevel_3Field.compute_vcenter_vm_bios_uuid_field) : scan_agent.config_item.cmdb_ci_level_2_field&.read_attribute(Cmdb::CiLevel_2Field.vcenter_vm_bios_uuid_field)
      end

      def item_id_field
        @new_hierarchy ? scan_agent.config_item.cmdb_ci_level_1_field&.read_attribute(Cmdb::CiLevel_1Field.compute_item_id_field) : scan_agent.config_item.cmdb_ci_level_1_field&.read_attribute(Cmdb::CiLevel_1Field.cloud_item_id_field)
      end
    end
  end
end
