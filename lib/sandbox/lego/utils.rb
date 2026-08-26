# frozen_string_literal: true

module Sandbox::Lego::Utils
  include Sandbox::Helper::FileHelper
  include Itil::BusinessObject::BoConstants
  include Sandbox::ModelConstants
  include Sandbox::Constants
  include Itil::BusinessObject::LegoUtil
  include Itil::BusinessObject::Helpers

  ENTITY_ALLOWED_KEYS = %w(product_name name prefix title description fields form_options)
  FIELD_ALLOWED_KEYS = %w(id name label type required editable visible deleted searchable field_options filterable fields related_entity_id relationship_name child_relationship_name choices)

  def dump_entity(object, path, lego_entity)
    entity_hash = JSON.parse(lego_entity.to_json)
    remove_unallowed_keys_from_entity_data(entity_hash)
    sanitize_fields(entity_hash['fields'])
    entity_hash.merge!({ 'last_updated_user_id' => object.last_updated_user_id, 'workspace_id' => object.workspace_id })
    entity_hash['title'] = entity_hash['title'] + ' ' if Account.current.co_lookup_field_type? && Account.current.is_sandbox? # since skipping records this is used to show diff
    entity_hash.deep_symbolize_keys!
    transform_column_data(BUSINESS_OBJECT_MODEL, entity_hash, OPERATION_ADDED, object.id) if @sb_acc_available && Workspace.multi_workspace_mode? && !Workspace.current.global_workspace?
    transform_lookup_field_data(entity_hash, object.id) if Account.current.co_lookup_field_type? && Account.current.is_sandbox? # only during diff generation
    Rails.logger.info("after lookup field transformation ::: #{entity_hash.inspect}")
    entity_hash.deep_stringify_keys!
    write_to_file(object.id, YAML.dump(entity_hash), path)
  end

  def remove_unallowed_keys_from_entity_data(entity_hash)
    is_searchable_entity = entity_hash.dig('form_options', 'searchable_entity')
    ent_id_fields = entity_hash.dig('form_options', 'fs_identity_fields')

    form_options = {}
    form_options.merge!('searchable_entity' => is_searchable_entity) if is_searchable_entity.present?
    form_options.merge!('fs_identity_fields' => ent_id_fields) if ent_id_fields.present?

    if form_options.blank?
      entity_hash.delete('form_options')
    else
      entity_hash['form_options'] = form_options
    end
    entity_hash.delete_if { |key| ENTITY_ALLOWED_KEYS.exclude?(key) }
  end

  def sanitize_fields(fields_hash)
    fields_hash.each do |field|
      remove_unallowed_keys_from_field_data(field)
      field['field_options'] = field['field_options'].sort.to_h
      sanitize_fields(field['fields']) unless field['fields'].nil?
    end
  end

  def remove_unallowed_keys_from_field_data(field)
    field.delete('searchable') if field['searchable'].blank?
    field.delete_if { |key| FIELD_ALLOWED_KEYS.exclude?(key) }
  end

  def dump_records(path, lego_entity, object)
    return if Account.current.co_lookup_field_type? && @job_type&.eql?(SandboxJob::JOB_TYPES[:diff_calculation])
    set_copyable_fields(lego_entity)
    create_directory(path)
    @requester_ids = Set.new
    @bo_copyable_asset_ids = Set.new
    fetch_and_dump_records(path, lego_entity, object)
    create_files_for_batch(USER_MODEL, Sandbox::TableInfo::TABLE_ORDER[USER_MODEL], @requester_ids.to_a) unless @requester_ids.empty?
    create_files_for_batch(CMDB_CONFIG_ITEM_MODEL, Sandbox::TableInfo::TABLE_ORDER[CMDB_CONFIG_ITEM_MODEL], @bo_copyable_asset_ids.to_a) if @bo_copyable_asset_ids.present?
  end

  def fetch_and_dump_records(path, lego_entity, object)
    fetch_count = compute_fetch_count(lego_entity.id)
    next_page_link = nil
    sort_params = { sort_field: 'bo_display_id', sort_order: 'ASC' } # sorting based on display id to maintain the same order in lego
    relationship_field_entity_hash = fetch_relationship_mapper(lego_entity)
    fetch_count.times do
      all_records = fetch_paginated_lego_records(lego_entity.id, next_page_link, sort_params)
      next_page_link = all_records.links['next']['href'] if all_records.links.present? && all_records.links.dig('next', 'href').present?
      all_records.data.each do |record|
        set_copyable_ids(record)
        transform_column_data(OBJECT_RECORDS_MODEL, record.data, OPERATION_ADDED, record.data[:bo_display_id], object.id) if @sb_acc_available && Workspace.multi_workspace_mode? && !Workspace.current.global_workspace?
        record_data = record.data
        convert_lego_id_to_display_id(record_data, relationship_field_entity_hash) if Account.current.co_lookup_field_type? && relationship_field_entity_hash.present?
        write_to_file("#{object.id}_#{record.data[:bo_display_id]}", YAML.dump(JSON.parse(record_data.to_json)), path)
      end
    end
  end

  def compute_fetch_count(lego_entity_id)
    records_count = fetch_lego_records_count(lego_entity_id)
    fetch_count = records_count / RECORD_PAGE_COUNT
    fetch_count += 1 if (RECORD_PAGE_COUNT * fetch_count) < records_count
    fetch_count
  end

  def set_copyable_ids(record)
    record.data.each do |key, val|
      next if val.blank?
      @requester_ids.add(val) if @requester_fields.include?(key.to_s)
      @bo_copyable_asset_ids.add(val.to_i) if @bo_asset_fields.include?(key.to_s)
    end
  end

  def set_copyable_fields(lego_entity)
    @requester_ids = Set.new
    @bo_copyable_asset_ids = Set.new
    @requester_fields = []
    @bo_asset_fields = []
    lego_entity.fields.each do |field|
      if (field.type.eql?(FIELD_TYPES[:auto_complete]) || field.type.eql?(FIELD_TYPES[:relationship])) && field.field_options['field_type'].eql?(FIELD_OPTIONS_FIELD_TYPE[:auto_complete].to_s) && !field.deleted
        @requester_fields.push(field.name) if field.field_options['source_id'].eql?(LOOKUP_ID_BY_NAME[:requester].to_s)
        @bo_asset_fields.push(field.name) if field.field_options['source_id'].eql?(LOOKUP_ID_BY_NAME[:asset].to_s)
      end
    end
  end

  def fetch_relationship_mapper(lego_entity)
    lego_entity.fields.each_with_object({}) do |field, lookup_hash|
      lookup_hash[field.name] = field.related_entity_id if visible_field?(field) && relationship_field?(field) && field.field_options['source_id'].to_i.eql?(LOOKUP_ID_BY_NAME[:custom_object])
    end
  end

  def convert_lego_id_to_display_id(record_data, relationship_hash)
    record_data.each do |f_name, f_value|
      next unless relationship_hash.key?(f_name.to_s)
      entity_id = relationship_hash[f_name.to_s]
      lkp_record = load_record(f_value, entity_id)
      record_data[f_name] = lkp_record.data[:bo_display_id] if lkp_record.present?
    end
  end

  def import_records(path, lego_entity)
    files = Dir[path]
    files.each do |file|
      record_params = YAML.load_file(file)
      lego_record = Lego::LegoRecord.new({ entity_id: lego_entity.id, data: record_params })
      lego_record.save
    end
  end

  def update_records(path, lego_entity)
    files = Dir[path]
    relationship_field_entity_hash = fetch_relationship_mapper(lego_entity)
    files.each do |file|
      record_params = YAML.load_file(file).symbolize_keys
      record_params[:version] = 1 # since it is newly created record in sandbox, version will be one
      lego_record = load_record_by_display_id(lego_entity.id, record_params[:bo_display_id])
      next if lego_record.nil?
      convert_display_id_lego_id(record_params, relationship_field_entity_hash) if relationship_field_entity_hash.present?
      lego_record.data = record_params
      lego_record.save
    end
  end

  def convert_display_id_lego_id(record_data, relationship_hash)
    record_data.each do |f_name, f_value|
      next unless relationship_hash.key?(f_name.to_s)
      entity_id = relationship_hash[f_name.to_s]
      lkp_record = load_record_by_display_id(entity_id, f_value)
      record_data[f_name] = lkp_record.id if lkp_record.present?
    end
  end

  def transform_lookup_field_data(sandbox_data, bo_id)
    lookup_field_mapping = fetch_lookup_field_mapping(bo_id) || {}
    sandbox_data[:fields].each do |field|
      next unless field[:type].eql?(FIELD_TYPES[:relationship]) && field[:field_options][:source_id].to_i == LOOKUP_ID_BY_NAME[:custom_object] && lookup_field_mapping.key?(field[:name])
      field[:id] = lookup_field_mapping[field[:name]][:id]
      field[:related_entity_id] = lookup_field_mapping[field[:name]][:related_entity_id]
    end
  end

  def fetch_lookup_field_mapping(bo_id)
    lookup_field_mapping = {}
    account = Account.current
    prod_account_id = Account.current.prod_account_id
    begin
      Sharding.select_shard_of(prod_account_id) do
        Account.fetch_by_id(prod_account_id).make_current
        ActsAsTenant.current_tenant = Account.current
        lego_entity = load_bo(bo_id)
        if lego_entity.present?
          entity_json = JSON.parse(lego_entity.to_json).deep_symbolize_keys!
          entity_json[:fields].each do |field|
            lookup_field_mapping[field[:name]] = { id: field[:id], related_entity_id: field[:related_entity_id] } if field[:type].eql?(FIELD_TYPES[:relationship]) && field[:field_options][:source_id].to_i == LOOKUP_ID_BY_NAME[:custom_object]
          end
        end
      end
    ensure
      account.make_current
      ActsAsTenant.current_tenant = Account.current
    end
    lookup_field_mapping
  end

  def remove_lookup_fields(entity_fields)
    lookup_fields = []
    Rails.logger.info("entity fields with lookup_fields: #{entity_fields.inspect}")
    entity_fields.delete_if do |entity_field|
      lookup_field_check = (entity_field[:type].eql?(FIELD_TYPES[:relationship]) && entity_field[:field_options][:source_id].to_i.eql?(LOOKUP_ID_BY_NAME[:custom_object])) ||
                      (entity_field['type'].eql?(FIELD_TYPES[:relationship]) && entity_field['field_options']['source_id'].to_i.eql?(LOOKUP_ID_BY_NAME[:custom_object]))
      lookup_fields << entity_field if lookup_field_check
      lookup_field_check
    end
    Rails.logger.info("entity fields without lookup_fields: #{entity_fields.inspect}")
    lookup_fields
  end

  def fetch_record_mod_map(bo_id)
    bo_id = bo_id.to_i
    unless @bo_record_mod_mapper.key?(bo_id)
      entity_id = nil
      prod_account = Account.current
      if prod_account.is_prod?
        Sharding.select_sandbox_shard do
          Account.fetch_by_id(Account.current.sandbox_account_id).make_current
          entity_id = Account.current.business_objects.find_by(id: bo_id)&.lego_entity_id
        end
      else
        entity_id = Account.current.business_objects.find_by(id: bo_id)&.lego_entity_id
      end
      Account.reset_current
      prod_account.make_current
      if entity_id.blank?
        Rails.logger.info("Sandbox::Lego::Utils fetch_record_mod_map unable to find matching record for #{bo_id}")
        return
      end
      entity_json = JSON.parse(Lego::LegoEntity.find(entity_id).to_json).deep_symbolize_keys!
      set_record_mod_map(bo_id.to_i, entity_json[:fields]) if entity_json.key?(:fields)
    end
    @bo_record_mod_mapper[bo_id]
  end

  def fetch_std_obj_map(bo_id)
    return @bo_record_mod_mapper[bo_id] if @bo_record_mod_mapper.key?(bo_id)
    fields = safe_send("list_#{bo_id}")
    set_record_mod_map(bo_id, fields)
    @bo_record_mod_mapper[bo_id]
  end

  def set_record_mod_map(bo_id, entity_fields)
    entity_fields.each do |field|
      is_transformable = field_transformable?(field)
      @bo_record_mod_mapper[bo_id][field[:name].to_sym] = fetch_mod(field[:field_options]).to_sym if is_transformable
      if field[:fields] && is_transformable
        field[:fields].each do |sub_field|
          @bo_record_mod_mapper[bo_id][sub_field[:name].to_sym] = fetch_mod(field[:field_options]).to_sym
        end
      end
    end
  end

  def field_transformable?(field)
    # return false for text, number.
    # return false for dropdown, dep dd from of catalog items
    return false if field[:type].eql?(FIELD_TYPES[:text]) || field[:type].eql?(FIELD_TYPES[:number]) || field[:type].eql?(FIELD_TYPES[:paragraph]) || field[:type].eql?(FIELD_TYPES[:date_time]) || field[:type].eql?(FIELD_TYPES[:date])
        ((field.dig(:field_options, :source_id).to_i.eql?(DD_SOURCE_ID_BY_NAME[:service_item])) &&
            (field.dig(:field_options, :field_type).to_i.eql?(FIELD_OPTIONS_FIELD_TYPE[:drop_down]) || field.dig(:field_options, :field_type).to_i.eql?(FIELD_OPTIONS_FIELD_TYPE[:dependent_dd])))
    true
  end

  def fetch_mod(field_options)
    type = field_options[:field_type]
    source_id = field_options[:source_id].to_i
    return LOOKUP_MOD_BY_ID[source_id] if type.to_i.eql?(FIELD_OPTIONS_FIELD_TYPE[:auto_complete])
    return SHARED_PL_MODEL if type.to_i.eql?(FIELD_OPTIONS_FIELD_TYPE[:category_dep_dd])
    return HELPDESK_PL_MODEL if type.to_i.eql?(FIELD_OPTIONS_FIELD_TYPE[:dependent_dd] && source_id.eql?(DD_SOURCE_ID_BY_NAME[:ticket]))
    return ITIL_PL_MODEL if type.to_i.eql?(FIELD_OPTIONS_FIELD_TYPE[:dependent_dd] && pcr_source?(source_id))
    DD_CHOICE_MOD_BY_ID[source_id]
  end

  def pcr_source?(source_id)
    (source_id.eql?(DD_SOURCE_ID_BY_NAME[:problem]) || source_id.eql?(DD_SOURCE_ID_BY_NAME[:change]) || source_id.eql?(DD_SOURCE_ID_BY_NAME[:release]))
  end

  def ignorable_records?(ancestor, _prod_content, sand_box_content)
    # ignore modified, conflict
    # case: after sb creation, new field added in sb, records modified in prod
    ancestor_data = ancestor.except(*BO_RECORDS_CONFLICT_IGNORE)
    sb_data = sand_box_content.except(*BO_RECORDS_CONFLICT_IGNORE)

    common_keys = ancestor_data.keys & sb_data.keys
    new_sb_keys = sb_data.keys - ancestor_data.keys
    common_hash = sb_data.select { |key, _val| common_keys.include?(key) }
    common_field_changed = Hashdiff.diff(common_hash, ancestor_data).present?
    new_field_changed = false
    new_sb_keys.each { |key| new_field_changed = true if sb_data[key].present? }
    return true if !common_field_changed && !new_field_changed
    false
  end

  # rubocop:disable Metrics/AbcSize
  def same_property_modified?(prod_data, sandbox_data, ancestor_data)
    prod_to_ancestor_diff_data = Hashdiff.diff(ancestor_data, prod_data)
    sandbox_to_ancestor_diff_data = Hashdiff.diff(ancestor_data, sandbox_data)
    sandbox_to_prod_diff_data = Hashdiff.diff(prod_data, sandbox_data)
    if prod_to_ancestor_diff_data && sandbox_to_ancestor_diff_data
      modified_fields_in_prod_val = prod_to_ancestor_diff_data.map { |k| k[1] }
      modified_fields_in_prod = modified_fields_in_prod_val.is_a?(Hash) ? modified_fields_in_prod_val.deep_dup.each { |field| field&.delete(:id) } : modified_fields_in_prod_val
      modified_fields_in_sandbox_val = sandbox_to_ancestor_diff_data.map { |k| k[1] }
      modified_fields_in_sandbox = modified_fields_in_sandbox_val.is_a?(Hash) ? modified_fields_in_sandbox_val.deep_dup.each { |field| field&.delete(:id) } : modified_fields_in_sandbox_val
      field_values_modified_val = sandbox_to_prod_diff_data.map { |k| k[1] }
      field_values_modified = field_values_modified_val.is_a?(Hash) ? field_values_modified_val.deep_dup.each { |field| field&.delete(:id) } : field_values_modified_val
      return true if (field_values_modified & (modified_fields_in_prod & modified_fields_in_sandbox) ).present?
    end
    false
  end
  # rubocop:enable Metrics/AbcSize
end
