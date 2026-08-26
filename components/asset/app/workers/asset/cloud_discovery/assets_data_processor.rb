# frozen_string_literal: true
class Asset::CloudDiscovery::AssetsDataProcessor < BaseWorker
  sidekiq_options queue: :cloud_discovery_asset_data_processor, retry: 3
  include Asset::CloudDiscovery::CloudDiscoveryUtilities
  include Asset::CloudDiscovery::CloudDiscoveryPayloadPreprocessor

  def initialize
    @ci_type_ids = nil
    @relation_type_ids = nil
    @item_id_column_name = nil
    # rubocop:disable Rails/FindBy
    Account.current.all_users.where(user_role: User::USER_TYPE_CODE[:system_user]).first.make_current unless User.current.nil?
    # @log_string = nil
    @properties = nil
    # rubocop:enable Rails/FindBy
  end

  def perform(args)
    message = Asset::CloudDiscovery::Message.new(args)
    Rails.logger.info("#{message.log_string}, class=assets_data_processor, method=perform, message=Starting to process assets payload..")
    before_asset_processing(message)
    route_payload(message)
    Rails.logger.info("#{@properties.log_string}, class=assets_data_processor, method=perform, message=finished processing assets payload, success_count=#{@properties.success_count}, failure_count=#{@properties.failure_count}")
  ensure
    if @properties.nil?
      Rails.logger.error("message=payload properties are empty, trace_id=#{args.dig(:msg, :metadata, :trace_id)}, account_id=#{Account.current.id}, class=assets_data_processor, method=perform, payload_id=#{args.dig(:msg, :metadata, :payload_id)}, payload_type=#{args.dig(:msg, :metadata, :payload_type)}, sub_category=#{args.dig(:msg, :metadata, :sub_category)}, payload=#{args}")
    else
      Asset::CloudDiscovery::SyncStatus.push_sync_status(@properties) if message.metadata.is_sync_status_enabled
      Rails.logger.info("trace_id=#{args.dig(:msg, :metadata, :trace_id)}, account_id=#{Account.current.id}, class=assets_data_processor, method=perform, message=sync status payload sent, payload_id=#{args.dig(:msg, :metadata, :payload_id)}, payload_type=#{args.dig(:msg, :metadata, :payload_type)}, sub_category=#{args.dig(:msg, :metadata, :sub_category)}, errors=#{@properties.errors}")
    end
  end

  private

  # Maps the asset fields to CMDB and saves to CMDB
  def process_assets_payload (payload, asset_type, provider_type)
    payload.data.each do |asset|
      # Sample payload: [[{"type":"VIRTUAL_MACHINE","data":{"item_id":"1f089db9-36c0-475d-8f49-28cc9ea0ee24","region":"westus","cd_availability_zone":"2","cd_instance_type":"Standard_DS","public_address":"1.26.2.64","vm_state":"STOPPED","private_address":"192.168.1.210","item_name":"AZURE-instance-1","tags":"","os_name":"Windows"}},{"type":"AZURE","data":{"subscription_id":"71bbd9e7-6c47-4abc-8eca-12871d14cbcd","publisher":"Canonical","offer":"UbuntuServer","sku":"16.04-LTS","os_disk_name":"operatingSystem","computer_name":"AZURE-instance-1","resource_uri":"/subscriptions/71bbd9e7-6c47-4abc-8eca-12871d14cbcd/resourceGroups/HEIMDALLS-TEST/providers/Microsoft.Compute/virtualMachines/AZURE-instance-1"}}]]
      begin
        asset = transform_asset(asset, @properties.entity_type)
        log_validation_failure(asset, 'item_id') && return unless item_id_present?(asset)
        asset_props_hash = { ci_type_id: @ci_type_ids[asset_type.to_sym] }
        build_asset_level_fields asset_props_hash, asset, asset_type, provider_type
        upsert_asset fetch_asset_for_upsert(asset, provider_type), asset_props_hash, provider_type
      rescue => processing_exception
        Rails.logger.error("#{@properties.log_string}, class=assets_data_processor, method=process_assets_payload, exception_message=#{processing_exception.message}, backtrace=#{processing_exception.backtrace.take(20)}")
      end
    end
  end

  def fetch_asset_for_upsert(asset_payload, provider_type)
    asset_id = fetch_asset_id(asset_payload[0])
    asset  = get_asset(asset_id)
    if asset.nil? && provider_type == 'VMWARE_VCENTER' && %w(HOST VIRTUAL_MACHINE COMPUTER).include?(asset_payload[0][:type])
      # To get the VMware asset created by the scan agent/probe which will have bios_uuid and not item id.
      asset_bios_uuid = fetch_vmware_asset_bios_uuid(asset_payload[1])
      asset = get_native_discovery_authored_vmware_asset_by_bios_uuid(asset_bios_uuid, @properties.entity_type)
    end
    asset
  end

  # Build the level fields data for each asset
  def build_asset_level_fields (asset_props_hash, asset, asset_type, provider_type)
    level_field_data = {}
    asset.each do |props_list|
      begin
        case props_list[:type]
        when *LEVEL_0_TYPE
          build_level0_props level_field_data, props_list, provider_type
        when *LEVEL_1_TYPE
          build_level1_props props_list, level_field_data, asset_props_hash
          set_provider_type props_list[:type], level_field_data, provider_type if props_list[:type] == COMPUTER
        else
          asset_props_hash = build_level2_props props_list[:data], asset_props_hash, level_field_data, asset_type
        end
      rescue => asset_processing_excep
        Rails.logger.error("#{@properties.log_string}, class=assets_data_processor, method=build_asset_level_fields, exception_message=#{asset_processing_excep.message}, exception_backtrace=#{asset_processing_excep.backtrace.take(20)}")
      end
    end
    return asset_props_hash
  end

  def build_level0_props(level_field_data, props_list, provider_type)
    last_audit_date level_field_data, props_list[:type]
    set_provider_type props_list[:type], level_field_data, provider_type if props_list[:type] == CLOUD
    set_product_and_manufacture_name(level_field_data, props_list[:type])
    set_asset_state(level_field_data, props_list[:type])
    set_type_and_virtual_subtype(level_field_data, props_list[:type])
    props_list[:data].each do |key, value|
      level_field_data["#{key}_#{@ci_type_ids[props_list[:type].to_sym]}"] = value
    end
  end

  def build_level1_props(props_list, level_field_data, asset_props_hash)
    type_id = @ci_type_ids[props_list[:type].to_sym]
    asset_props_hash[:name] = assign_asset_name(props_list[:data][:item_name], props_list[:data][:item_id])
    props_list[:data].each do |key, value|
      level_field_data["#{key}_#{type_id}"] = value
    end
  end

  def build_level2_props(data, asset_props_hash, level_field_data, ci_type)
    type_id = @ci_type_ids[ci_type.to_sym]
    data.each do |key, value|
      level_field_data["#{key}_#{type_id}"] = value
    end
    asset_props_hash[:level_field_attributes] = level_field_data
  end

  def set_provider_type(ci_type, level_field_data, provider_type)
    level_field_data["provider_type_#{@ci_type_ids[ci_type.to_sym]}"] = provider_type.tr('_', ' ')
  end

  def set_product_and_manufacture_name(level_field_data, props_list_type)
    return unless props_list_type == HARDWARE
    product = find_or_create_product
    level_field_data["product_#{@ci_type_ids[props_list_type.to_sym]}"] = product.id
  end

  def fetch_product_and_manufacturer_name
    asset_type_mapping = COMPUTE_VIRTUAL_CI_TYPES_PRODUCT_MAPPING[@properties.metadata.asset_type]
    [asset_type_mapping[:product_name], asset_type_mapping[:manufacturer]]
  end

  def find_or_create_product
    product_name, manufacturer_name = fetch_product_and_manufacturer_name
    product = Account.current.itil_products.find_by(name: product_name)
    return product if product
    Cmdb::CiType.safe_send(@properties.metadata.asset_type.downcase).products.create(name: product_name, manufacturer: manufacturer_name)
  end

  def set_asset_state(level_field_data, props_list_type)
    level_field_data["asset_state_#{@ci_type_ids[props_list_type.to_sym]}"] = Cmdb::CmdbHelper::IN_USE
  end

  def set_type_and_virtual_subtype(level_field_data, props_list_type)
    return unless props_list_type == HARDWARE
    level_field_data["compute_type_#{@ci_type_ids[props_list_type.to_sym]}"] = COMPUTE_VIRTUAL_TYPE
    level_field_data["virtual_subtype_#{@ci_type_ids[props_list_type.to_sym]}"] = COMPUTE_VIRTUAL_CI_TYPES_PRODUCT_MAPPING[@properties.metadata.asset_type][:virtual_type]
  end

  def last_audit_date(level_field_data, ci_type)
    prefix = (ci_type == HARDWARE) ? 'last_audit_date' : 'cloud_last_audit_date'
    key = "#{prefix}_#{@ci_type_ids[ci_type.to_sym]}"
    level_field_data[key] = DateTime.now.utc.iso8601
  end

  def route_payload(message)
    case message.metadata.action
    when *ACTION_NAMES
      process_assets_payload(message.payload, message.metadata.asset_type, message.metadata.sub_category) if message.payload.present?
    when DELETE_ASSET
      process_deleted_assets(message.payload)
    else
      raise "No matching action to perform for cloud discovery data with #{fetch_trace_id}. Account ID: #{Account.current.id}. Action: #{message.metadata.action}"
    end
  end

  def last_asset_payload(metadata)
    metadata.page_index.eql? 'END'
  end

  def item_id_present?(asset)
    asset[0][:data][:item_id].present?
  end

  def log_validation_failure(asset, attribute)
    @properties.failure_count += 1
    @properties.errors << {code: 'required_property_absent', asset_name: asset[0][:data][:item_name], failure_cause: "#{attribute} is absent", account_id: Account.current.id}
  end
end
