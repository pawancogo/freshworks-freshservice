# frozen_string_literal: true
class Cmdb::Client::CloudVirtualAssetDiscovery
  include Cmdb::CmdbHelper
  include Cmdb::Client::SerialNumberHandler
  include Marketplace::ApiHelper
  attr_reader :account, :item_id, :provider, :item_data, :device_sno, :uuid
  attr_accessor :new_hierarchy, :more_than_one_asset_matched, :asset

  def initialize(args)
    args = HashWithIndifferentAccess.new(args)
    @account = args[:account]
    @item_id = args[:item].dig('CloudInfo', 'instance_id')
    @device_sno = filter_serial_number(args[:item]['Device']['serial_number']&.strip)
    @uuid = args[:item].dig('Device', 'uuid')
    @provider = Cmdb::Client::CloudProviderIdentifier.new({ item_data: args[:item], serial_number: @device_sno }).provider
    @item_data = args[:item]
    @more_than_one_asset_matched = false
    @new_hierarchy = nil
    @asset = nil
  end

  def cloud_discovery_with_app_installation?
    cloud_info_present? && cloud_discovery_integrations_enabled?(provider)
  end

  def cloud_info_present?
    item_id.present? && NATIVE_DISCOVERY_SUPPORTED_CLOUD_PROVIDERS.include?(provider)
  end

  def cloud_discovery_integrations_enabled?(provider)
    return false if provider.blank? || Cmdb::Discovery::Constants::CLOUD_DISCOVERY_APPS[provider].nil?
    cloud_app_info = Cmdb::Discovery::Constants::CLOUD_DISCOVERY_APPS[provider]
    apps_installed = installed_mkp_apps(:integrations_list)
    mkp_app_display_names, mkp_app_names = [], []
    apps_installed[:installed_mkp_apps]&.each do |app|
      mkp_app_display_names << app[:extension_details]['display_name']
      mkp_app_names << app[:extension_details]['name']
    end
    mkp_app_display_names.include?(cloud_app_info[:display_name]) || mkp_app_names.include?(cloud_app_info[:name])
  end

  def vmware_host_payload?
    item_data.key?("virtual_machines")
  end

  private

  def vm_asset_type
    if vmware_host_payload?
      Cmdb::CiType::ci_types_by_ref_id_cache[Cmdb::CmdbConstants::CI_TYPES["#{prefix}#{@provider.downcase}_host".to_sym]]
    else
      Cmdb::CiType::ci_types_by_ref_id_cache[Cmdb::CmdbConstants::CI_TYPES["#{prefix}#{@provider.downcase}_vm".to_sym]]
    end
  end

  def find_cloud_vm_asset
    if vmware_vcenter_vm?
      assets_matched = find_vcenter_vm_asset
    elsif vmware_vcenter_host?
      assets_matched = find_vcenter_host_asset
    else
      ci_type = (@new_hierarchy ? Cmdb::CiType::ci_types_by_ref_id_cache[Cmdb::CmdbConstants::CI_TYPES[:computer]] : vm_asset_type)
      assets_matched = Cmdb::ConfigItem.joins(:cmdb_ci_level_1_field).where({ Cmdb::CiLevel_1Field.send("#{prefix}cloud_item_id_table_column") => item_id, ci_type_id: ci_type.subtree_ids })
    end
    assets_matched
  end

  def find_vcenter_vm_asset
    find_assets_with_item_id(vcenter_vm_bios_uuid_table_column)
  end

  def vcenter_vm_bios_uuid_table_column
    @new_hierarchy ? Cmdb::CiLevel_3Field.compute_vcenter_vm_bios_uuid_table_column : Cmdb::CiLevel_2Field.vcenter_vm_bios_uuid_table_column
  end

  def find_vcenter_host_asset
    find_assets_with_item_id(vcenter_host_bios_uuid_table_column)
  end

  def vcenter_host_bios_uuid_table_column
    @new_hierarchy ? Cmdb::CiLevel_3Field.compute_vcenter_host_bios_uuid_table_column : Cmdb::CiLevel_2Field.vcenter_host_bios_uuid_table_column
  end

  def level_field
    @new_hierarchy ? :cmdb_ci_level_3_field : :cmdb_ci_level_2_field
  end

  def find_assets_with_item_id(column_name)
    conditions = ActiveRecord::Base.send(:sanitize_sql_array, ["cmdb_config_items.ci_type_id in (?) AND #{column_name} = ?", vm_asset_type.subtree_ids, item_id])
    Cmdb::ConfigItem.joins(level_field).where(conditions)
  end

  def azure_vm_asset_by_uuid
    azure_vm_type = "#{prefix}azure_vm".to_sym
    azure_vm_asset_type = Cmdb::CiType::ci_types_by_ref_id_cache[Cmdb::CmdbConstants::CI_TYPES[azure_vm_type]]
    Cmdb::ConfigItem.joins(:cmdb_ci_level_1_field).where({ Cmdb::CiLevel_1Field.send("#{prefix}cloud_item_id_table_column") => uuid, ci_type_id: azure_vm_asset_type.subtree_ids }).first
  end

  def log_error(message)
    Rails.logger.error "Error in the cloud virtual asset discovery for the account #{account.id} - #{message};  Payload: #{item_data['CloudInfo']}"
  end

  def log_info(message)
    Rails.logger.info "Inside cloud virtual asset discovery for the account #{account.id} - #{message}\;  Payload: #{item_data['CloudInfo']}"
  end

  def vmware_vcenter_vm?
    @new_hierarchy ? vm_asset_type.is_compute_vmware_vcenter_vm? : vm_asset_type.is_vmware_vcenter_vm?
  end

  def vmware_vcenter_host?
    @new_hierarchy ? vm_asset_type.is_compute_vmware_vcenter_host? : vm_asset_type.is_vmware_vcenter_host?
  end

  def prefix
    @new_hierarchy ? 'compute_' : ''
  end
end
