# frozen_string_literal: true
module Asset::CloudDiscovery::CloudDiscoveryUtilities
  include Redis::OthersRedis
  include Asset::CloudDiscovery::CloudDiscoveryConstants

  def get_category_mapping
    category_mapping = SUB_CATEGORIES_MAPPING.dup
    vm_host_node_mappings = {
      cloud_ci_types: {
        VIRTUAL_MACHINE: 'VIRTUAL_MACHINE',
        GCP_VIRTUAL_MACHINE: 'GCP_VM',
        AZURE_VIRTUAL_MACHINE: 'AZURE_VM',
        AWS_VIRTUAL_MACHINE: 'AWS_VM',
        VMWARE_VCENTER_VIRTUAL_MACHINE: 'VMWARE_VCENTER_VM',
        HOST: 'HOST',
        VMWARE_VCENTER_HOST: 'VMWARE_VCENTER_HOST',
        AWS_NODE: 'AWS_NODE',
        NODE: 'NODE'
      },

      compute_ci_types: {
        GCP_VIRTUAL_MACHINE: 'COMPUTE_GCP_VM',
        AZURE_VIRTUAL_MACHINE: 'COMPUTE_AZURE_VM',
        AWS_VIRTUAL_MACHINE: 'COMPUTE_AWS_VM',
        VMWARE_VCENTER_VIRTUAL_MACHINE: 'COMPUTE_VMWARE_VCENTER_VM',
        HOST: 'COMPUTE_HOST',
        VMWARE_VCENTER_HOST: 'COMPUTE_VMWARE_VCENTER_HOST',
        AWS_NODE: 'COMPUTE_AWS_NODE',
        NODE: 'COMPUTE_NODE'
      }
    }
    mapping_to_be_used = write_to_hardware? ? vm_host_node_mappings[:compute_ci_types] : vm_host_node_mappings[:cloud_ci_types]
    category_mapping.merge!(mapping_to_be_used)
    category_mapping.freeze
  end

  def write_to_hardware?
    Account.current.advanced_cloud_hierarchy_migration? && !Account.current.itam_cloud_compute_old?
  end

  def get_relation_map
    RELATIONS_MAP.dup
  end

  def fetch_asset_type_id (asset_type)
    begin
      Cmdb::CiType.find_from_cache({ ref_id: Cmdb::CmdbConstants::CI_TYPES["#{asset_type.downcase}".to_sym] })&.id
    rescue => e
      @properties.errors << { code: 'missing_asset_type', message: "Missing asset type: '#{asset_type}'" }
      Rails.logger.error("module=cloud_discovery_utilities, method=fetch_asset_type_id, #{@properties.log_string}, exception_message=#{e.message}, exception_backtrace=#{e.backtrace.take(20)}")
      NewRelic::Agent.notice_error(e, { args: @properties.inspect, error_msg: "Missing asset type: '#{asset_type}'" })
      raise "Missing asset type: #{asset_type}"
    end
  end

  def fetch_asset_type_ids(ci_type_ids)
    get_category_mapping.map { |_k, v| ci_type_ids[v] = fetch_asset_type_id v }
    ci_type_ids.deep_symbolize_keys!
  end

  def upsert_asset (asset, asset_props_hash, provider_type)
    if asset.nil?
      save_asset(asset_props_hash, provider_type)
    else
      update_asset(asset, asset_props_hash, provider_type)
    end
  end

  def save_asset (asset_props_hash, provider_type)
    begin
      Rails.logger.info("#{@properties.log_string}, module=cloud_discovery_utilities, method=save_asset, message=Saving a new asset #{asset_props_hash[:name]}")
      asset = Account.current.config_items.build(asset_props_hash.with_indifferent_access)
      assign_default_asset_attributes asset, provider_type, :save
      saved = asset.save!
      increment_success_failure(saved)
      store_failed_asset_in_redis(asset) if @properties.metadata.is_hagrid_payload && !saved
      update_software_details(asset, provider_type) if use_cloud_old_hierarchy?
    rescue => exception
      Rails.logger.error("#{@properties.log_string}, module=cloud_discovery_utilities, method=save_asset, asset_name=#{asset_props_hash[:name]}, exception_message=#{exception.message}, backtrace=#{exception.backtrace.take(20)}")
      increment_success_failure(false)
      asset_error_handler(exception.message, asset, 'asset_save')
    end
  end

  def use_cloud_old_hierarchy?
    !Account.current.advanced_cloud_hierarchy_migration? || Account.current.itam_cloud_compute_old?
  end

  def update_asset(asset, asset_props_hash, provider_type)
    begin
      Rails.logger.info("#{@properties.log_string}, module=cloud_discovery_utilities, method=update_asset, message=Updating asset, asset_id=#{asset.id}, asset_name=#{asset.name}")
      assign_default_asset_attributes asset, provider_type, :update
      assign_alias_name asset, asset_props_hash
      restore_if_inactive asset
      updated = asset.update!(asset_props_hash.with_indifferent_access)
      increment_success_failure(updated)
      store_failed_asset_in_redis(asset) if @properties.metadata.is_hagrid_payload && !updated
      update_software_details(asset, provider_type) if use_cloud_old_hierarchy?
    rescue => exception
      Rails.logger.error("#{@properties.log_string}, module=cloud_discovery_utilities, method=update_asset, asset_id=#{asset.id}, asset_name=#{asset.name}, exception_message=#{exception.message}, backtrace=#{exception.backtrace.take(10)}")
      increment_success_failure(false)
      asset_error_handler(exception.message, asset, 'asset_update')
    end
  end

  def update_software_details(cloud_asset, provider_type)
    begin
      return if cloud_asset.application_installations.exists?(source: Cmdb::ApplicationInstallation::SOURCE[:discovery]) || !app_discovery_applicable_asset?(cloud_asset) || !app_installations_probe_payload_exists?(cloud_asset, provider_type)
      SidekiqWorker.enqueue(Asset::CloudDiscovery::SoftwareInstallationUpdateWorker, { cloud_asset_id: cloud_asset.id, provider_type: provider_type })
    rescue => err
      Rails.logger.error("Error occurred on enqueuing software installation update job for cloud_asset #{cloud_asset.id} of account_id:#{Account.current.id} : #{err} - #{err.backtrace[0..3].join("\n")}")
    end
  end

  def app_discovery_applicable_asset?(cloud_asset)
    (cloud_asset.is_aws_vm? || cloud_asset.is_azure_vm? || cloud_asset.is_vmware_vcenter_vm?)
  end

  def app_installations_probe_payload_exists?(cloud_asset, provider_type)
    item_id = provider_type.eql?('VMWARE_VCENTER') ? cloud_asset.cmdb_ci_level_2_field.read_attribute(Cmdb::CiLevel_2Field.vcenter_vm_bios_uuid_field) : cloud_asset.cmdb_ci_level_1_field.read_attribute(Cmdb::CiLevel_1Field.cloud_item_id_field)
    s3_path = "#{Account.current.id}/#{provider_type}/#{item_id}"
    CloudAdapter::Storage.exists?(s3_path, S3_CONFIG[:cloud_vm_discovery_bucket])
  end

  def process_deleted_assets(payload)
    Rails.logger.info("#{@properties.log_string}, message=deleting assets")
    # verified
    deleted_assets = Cmdb::ConfigItem.joins(:cmdb_ci_level_1_field).where(["cmdb_ci_level_1_fields.#{@item_id_column_name} in (?)", payload.data])
    handle_absent_assets(deleted_assets, payload.data)
    source = get_source(@properties.entity_provider)
    RequestStore.store[:discovery_author] = Cmdb::CmdbHelper::AUTHORS_LABEL[source]
    deleted_assets.each do |asset|
      if asset.present?
        is_deleted = delete_asset(asset, @properties.log_string)
        increment_success_failure(is_deleted)
      else
        increment_success_failure(true)
      end
    end
    Rails.logger.info("#{@properties.log_string}, message=assets deletion completed")
  end

  def delete_asset(asset, log_string = nil)
    begin
      Cmdb::CiRelationship.from("(#{fetch_relations_sql(asset)}) AS cmdb_ci_relationships").each do |relation|
        begin
          relation.destroy!
        rescue => exception
          Rails.logger.error("#{log_string}, module=cloud_discovery_utilities, method=process_deleted_assets, asset_id=#{asset.id}, asset_name=#{asset.name}, exception_message=#{exception.message}, exception_backrace=#{exception.backtrace.take(20)}")
        end
      end
      is_deleted = asset.update!(deleted: true)
      Rails.logger.info("#{log_string}, module=cloud_discovery_utilities, method=process_deleted_assets, asset_id=#{asset.id}, asset_name=#{asset.name}, message=Deleted asset")
      Rails.logger.info("#{fetch_trace_id} | Unlinking scan agent from asset with ID #{asset.id} for account #{Account.current.id}") if unlink_scan_agent(asset)
      is_deleted
    rescue => excep
      Rails.logger.error("#{log_string}, module=cloud_discovery_utilities, method=process_deleted_assets, asset_id=#{asset.id}, asset_name=#{asset.name}, failure_count=#{@properties&.failure_count}, exception_message=#{excep.message}, exception_backtrace=#{excep.backtrace.take(20)}")
      false
    end
  end

  def fetch_relations_sql(asset)
    primary_sql = Cmdb::CiRelationship.where('relationship_id IN (?) AND primary_id = ? AND is_manual = false AND primary_type = ?', @relation_type_ids.values, asset.id, RELATION_OBJECT_CLASS).to_sql
    secondary_sql = Cmdb::CiRelationship.where('relationship_id IN (?) AND secondary_id = ? AND is_manual = false AND secondary_type = ?', @relation_type_ids.values, asset.id, RELATION_OBJECT_CLASS).to_sql
    "#{primary_sql} UNION ALL #{secondary_sql}"
  end

  def unlink_scan_agent(asset)
    asset.scan_agent.update(config_item_id: nil) if asset.scan_agent.present?
  end

  def get_asset(asset_id, payload_type = nil)
    item_id_field = payload_type ? fetch_item_id_field(payload_type) : @item_id_column_name
    Cmdb::ConfigItem.joins(:cmdb_ci_level_1_field).find_by(["cmdb_ci_level_1_fields.#{item_id_field}=?", asset_id])
  end

  def get_native_discovery_authored_vmware_asset_by_bios_uuid(bios_uuid, payload_type)
    level = write_to_hardware? ? 'level_3' : 'level_2'
    table = "cmdb_ci_#{level}_field".to_sym
    column = payload_type.eql?('HOST') ? 'string_ci_10' : (write_to_hardware? ? 'string_ci_06' : 'string_ci_07')
    table_name_and_column = "cmdb_ci_#{level}_fields.#{column}"
    Cmdb::ConfigItem.joins(table).where(["author_type in (?) AND #{table_name_and_column} = ?", [Cmdb::CmdbHelper::PROBE_AUTHOR, Cmdb::CmdbHelper::SCAN_AGENT_AUTHOR], bios_uuid]).first
  end

  def get_assets(asset_ids)
    # to be verified in relationship
    asset_ids_array = asset_ids.map { |n| n[:id] }
    cmdb_assets_query = Account.current.config_items.joins(:cmdb_ci_level_1_field).where('cmdb_config_items.deleted = false')
    if write_to_hardware?
      cloud_assets = cmdb_assets_query.where('cmdb_config_items.roots_ref_id = ? AND cmdb_ci_level_1_fields.string_ci_50 IN (?)',
                                             Cmdb::CmdbConstants::CI_TYPES[:cloud],
                                             asset_ids_array)
      hardware_assets = cmdb_assets_query.where('cmdb_config_items.roots_ref_id = ? AND cmdb_ci_level_1_fields.string_ci_51 IN (?)',
                                                Cmdb::CmdbConstants::CI_TYPES[:hardware],
                                                asset_ids_array)
      hardware_assets + cloud_assets
    else
      cmdb_assets_query.where('cmdb_ci_level_1_fields.string_ci_50 IN (?)', asset_ids_array)
    end
  end

  def fetch_asset_id(asset_payload)
    asset_payload[:data][:item_id]
  end

  def fetch_item_id_field(payload_type)
    (write_to_hardware? && payload_type.in?(COMPUTE_ASSET_TYPES)) ?
      Cmdb::CiLevel_1Field.compute_item_id_field :
      Cmdb::CiLevel_1Field.cloud_item_id_field
  end

  def fetch_vmware_asset_bios_uuid(asset_payload)
    asset_payload[:data][:bios_uuid]
  end

  def fetch_relation_type_ids(relation_type_ids)
    # rubocop:disable Rails/FindBy
    get_relation_map.map { |k, v| relation_type_ids["#{k.parameterize.underscore}-#{v.parameterize.underscore}"] = Account.current.relationship_types.where('forward_relationship in (?) AND backward_relationship in (?)', k, v).first.id }
    # rubocop:enable Rails/FindBy
    relation_type_ids
  end

  def put_trace_id(trace_id)
    Thread.current[:trace_id] = trace_id
  end

  def fetch_trace_id
    Thread.current[:trace_id]
  end

  def assign_asset_name(asset_name, asset_id)
    asset_name.present? ? asset_name : asset_id
  end

  def generate_asset_type(metadata)
    get_category_mapping["#{metadata.sub_category}_#{metadata.payload_type}".to_sym]
  end

  def validate_props(subcategory, payload_type)
    raise "#{fetch_trace_id} Invalid subcategory provided for account #{Account.current.id} " if SUB_CATEGORIES.exclude? subcategory
    raise "#{fetch_trace_id} Invalid payload type provided for account #{Account.current.id}" if PAYLOAD_TYPES.exclude? payload_type
  end

  def get_source(provider_type)
    case provider_type
    when 'AZURE';
      Cmdb::CmdbHelper::AZURE_DISCOVERY_AUTHOR
    when 'AWS';
      Cmdb::CmdbHelper::AWS_DISCOVERY_AUTHOR
    when 'VMWARE_VCENTER';
      Cmdb::CmdbHelper::VMWARE_VCENTER_DISCOVERY_AUTHOR
    when 'GCP';
      Cmdb::CmdbHelper::GCP_DISCOVERY_AUTHOR
    end
  end

  def assign_default_asset_attributes(asset, provider_type, operation_type)
    source = get_source(provider_type)
    asset.last_updated_source = source
    asset.author_type = source if operation_type == :save
    asset.from_cloud_discovery = true
    set_config_id(asset)
    RequestStore.store[:discovery_author] = Cmdb::CmdbHelper::AUTHORS_LABEL[source]
  end

  def assign_alias_name(asset, asset_props_hash)
    payload_name = "#{asset_props_hash[:name]}_#{Account.current.id}"
    asset_props_hash[:name] = asset.name unless asset.name.eql?(asset.alias_name&.sub(/_\d+\z/, ''))
    asset.alias_name = payload_name unless payload_name.eql? asset.alias_name # Updating alias name
  end

  def read_s3_payload(s3_path)
    JSON.parse(CloudAdapter::Storage.read(s3_path, S3_CONFIG[:temp_bucket])).deep_symbolize_keys!
  end

  def enable_asset_types
    Account.current.ci_types.where('ref_id in (?) AND disabled=true', Cmdb::CmdbConstants::CLOUD_DISCOVERY_CI_TYPES.map { |_k, v| v }).order(:ref_id).each do |ci_type|
      begin
        ci_type.update!(disabled: false)
      rescue => e
        Rails.logger.error("#{@properties.log_string}, message=exception occurred when enabling asset type #{ci_type}, exception_message=#{e.message}")
      end
    end
  end

  def before_asset_processing(message)
    @properties = message.properties
    enable_asset_types # Enable the required asset types, in case they're disabled
    @ci_type_ids = fetch_asset_type_ids({}) if @ci_type_ids.nil?
    @relation_type_ids = fetch_relation_type_ids({}) if @relation_type_ids.nil?
    @item_id_column_name = fetch_item_id_field(@properties.entity_type)
    put_trace_id(message.metadata.trace_id)
    validate_props(message.metadata.sub_category, message.metadata.payload_type) # sub_category key holds the provider value (AWS,Azure,etc)
    validate_set_sync_trace_id(message)
    schedule_rel_cleanup if last_asset_payload(message.metadata)
  end

  def validate_set_sync_trace_id(message)
    set_sync_id_for_relation message.payload, fetch_trace_id if message.payload.present? && !(delete_payload? message)
  end

  def schedule_rel_cleanup
    SidekiqWorker.enqueue_in(1.hour, Asset::CloudDiscovery::RelationsCleanup, { account_id: Account.current.id, msg: { sync_trace_id: fetch_trace_id } })
  end

  def set_sync_id_for_relation(payload, sync_trace_id)
    ids = payload.data.map { |k, _v| k[:data][:item_id] }
    ids.each_slice(500) do |id_set|
      Account.current.ci_relationships.joins("INNER JOIN `cmdb_ci_level_1_fields` ON `cmdb_ci_level_1_fields`.`config_item_id` = `cmdb_ci_relationships`.`primary_id` AND `cmdb_ci_level_1_fields`.`account_id` = `cmdb_ci_relationships`.`account_id` AND `cmdb_ci_relationships`.`primary_type` = 'Cmdb::ConfigItem' AND `cmdb_ci_relationships`.`secondary_type` = 'Cmdb::ConfigItem'").where("cmdb_ci_level_1_fields.#{@item_id_column_name} in (?)", id_set).find_each do |ci_relationship|
        ci_relationship.update!(sync_trace_id: sync_trace_id)
      end
    end
  end

  def delete_payload?(message)
    message.metadata.action.eql? 'DELETE_ASSET'
  end

  def restore_if_inactive(asset)
    asset.deleted = asset.disabled = asset.trashed = false
  end

  def increment_success_failure(is_success)
    is_success ? (@properties.success_count += 1) : (@properties.failure_count += 1)
    Rails.logger.info("module=cloud_discovery_utilities, method=increment_success_failure, " + @properties.log_string + ", success_count=#{@properties.success_count.to_s}, failure_count=#{@properties.failure_count.to_s}")
  end

  # def generate_properties(message)
  #   @properties = Asset::CloudDiscovery::Properties.new(message.metadata) # This obj will hold the entity count data
  #   @properties.total_count = message.payload.data_count # Write the total assets count in current payload
  #   @properties.log_string += ", total_count=#{message.payload.data_count}"
  # end

  def get_relations_total_count(relations_data)
    relations_count = 0
    relations_data.map { |item| relations_count += item[:child].length }
    relations_count
  end

  def column_violation_error_builder(exception_message)
    column_name = exception_message[/column '([^']*)'/, 1]
    table_name = exception_message[/UPDATE `([^`]+)` SET/, 1]
    "Data too long for column '#{column_name}' in table '#{table_name}'"
  end

  def asset_error_handler(exception_message, asset, action)
    exception_message = column_violation_error_builder(exception_message) if exception_message.include?('Mysql2::Error: Data too long for column')
    if asset.present?
      @properties.errors << { code: 'asset_error', cmdb_id: asset.id, asset_name: asset.name, asset_id: asset.cmdb_ci_level_1_field&.safe_send(@item_id_column_name), failure_cause: exception_message, action: action }
      store_failed_asset_in_redis(asset) if @properties.metadata.is_hagrid_payload
    else
      @properties.errors << { code: 'asset_error', failure_cause: exception_message, action: action }
    end
  end

  def get_absent_assets(db_assets, payload_assets)
    if db_assets.size > 0 && db_assets.size < payload_assets.size
      # some assets are already deleted
      payload_assets - db_assets.map { |asset| asset.cmdb_ci_level_1_field.safe_send(@item_id_column_name) }
    elsif db_assets.size.zero?
      payload_assets
    end
  end

  # Update success count if all assets are already not present in DB, or if some assets sent in delete payload are not present in DB
  def mark_absent_assets_as_success(absent_assets)
    absent_assets.each_with_index do |asset|
      @properties.errors << { code: 'asset_error', failure_cause: "asset #{asset} is not present in cmdb" }
      increment_success_failure(true)
    end
  end

  def handle_absent_assets(db_assets, payload_assets)
    absent_assets = get_absent_assets(db_assets, payload_assets)
    Rails.logger.info("#{@properties.log_string}, message=finding assets which are already deleted, absent assets=#{absent_assets}")
    mark_absent_assets_as_success(absent_assets) unless absent_assets.nil? || absent_assets.size.zero?
  end

  def set_config_id(asset)
    asset.source_account_id = @properties.metadata.config_id
  end

  # The failed assets will be stored in redis, so that they can be ignored during asset cleanup
  def store_failed_asset_in_redis(asset)
    return if asset.id.blank?
    Rails.logger.info("#{@properties.log_string}, message=Failed to process asset, storing asset in redis, asset_id=#{asset.id}")
    redis_key = FAILED_ASSET_REDIS_KEY % { account_id: Account.current.id, trace_id: fetch_trace_id }
    get_others_redis_sadd(redis_key, asset.id)
  end
end
