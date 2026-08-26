# frozen_string_literal: true
module Cmdb
  module Client
    class ProbeCloudVirtualAssetDiscovery < Cmdb::Client::CloudVirtualAssetDiscovery
      attr_reader :probe, :mac_address

      def initialize(args)
        super(args)
        @probe = args[:probe]
        @mac_address = Cmdb::Client::DeviceInfoProvider.new(item_data).mac_address
      end

      def cloud_asset_matched_by_instance_id?
        @asset = nil
        matched_assets = find_cloud_vm_asset
        if matched_assets.size > 1 # more than one asset with same uuid for vmware vcenter vms.
          log_info('More than one asset match found')
          @more_than_one_asset_matched = true
        elsif matched_assets.blank?
          log_info('Asset not found')
        else
          @asset = matched_assets.first
        end
        @asset.present?
      end

      def cloud_asset_matched_by_identifier_digest?
        @asset = asset_from_identifier_hash(:cloud)
        @asset&.cloud?
      end

      def cloud_asset_matched_by_uuid? # for azure vms alone, uuid is same as instance_id
        return if uuid.blank?
        @asset = azure_vm_asset_by_uuid
        @asset.present?
      end

      def cloud_asset
        (@asset && cloud_asset?) ? @asset : nil
      end

      def cloud_asset?
        @new_hierarchy ? @asset.is_computer? : @asset.cloud?
      end

      private

      def asset_from_identifier_hash(root_asset_type)
        if vmware_host_payload? || (device_sno.blank?) # for vmware host assets identifier hash will not generate it will always be nil
          asset_from_hash = nil
        else
          field_values = [device_sno, mac_address, uuid, ref_id_for_asset_type(root_asset_type)] # order should not be changed.
          digest_hash = Asset::AssetMd5HashGenerator.call(field_values) # order should not be changed
          asset_from_hash = Cmdb::ConfigItem.find_by(identifier_hash: digest_hash)
        end
        asset_from_hash
      end

      def ref_id_for_asset_type(asset_type)
        Cmdb::CiType.send(asset_type).ref_id
      end
    end
  end
end
