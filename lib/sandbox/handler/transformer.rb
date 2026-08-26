module Sandbox::Handler::Transformer

  include Sandbox::Constants
  include Sandbox::TableInfo

  def encode_field_name(model_data, column = FIELD_NAME_COLUMN)
    append_account_id_field(model_data, column, Account.current.id)
  end

  def decode_field_name(model_data, column = FIELD_NAME_COLUMN)
    append_account_id_field(model_data, column, Account.current.prod_account_id)
  end

  def append_account_id_field(model_data, column, account_id)
    col_items = model_data[column].split('_')[0..-2].push(account_id)
    model_data[column] = col_items.join('_')
  end

  def create_object_hash(object, options, class_name)
    object_hash = object.serializable_hash(options)
    transform_object_pk(object, object_hash, options, class_name) if Thread.current[:v2_diff] && Workspace.multi_workspace_mode? && Workspace.current.global_workspace? && Account.current.is_prod?
    transform_catalog_item_fields(object, object_hash) if object.is_a?(Catalog::ItemField)
    transform_agent_creation_data(object, object_hash) if object.is_a?(Agent)
    return transform_user_creation_data(object, object_hash) if object.is_a?(User)
    transform_account_additional_setting(object, object_hash) if object.is_a?(AccountAdditionalSettings)
    transform_creation_data(object_hash, class_name, true)
  end

  def transform_account_additional_setting(object, object_hash)
    return object_hash if object.flags.nil?
    existing_flags = object.flags.symbolize_keys
    object_hash["flags"] = existing_flags.select { |key, value| Sandbox::Constants::FLAG_CONFIGS.include?(key) && value }
    object_hash["flags"] = object_hash["flags"].to_json if Thread.current[:account_clone]
    object_hash
  end

  def transform_object_pk(object, object_hash, options, class_name)
    object_hash.deep_symbolize_keys!
    transform_model_data(class_name, object_hash, TABLE_DEPENDENCY[class_name], OPERATION_ADDED, object_hash[:id])
    transform_id_data(object_hash, class_name)
    object_hash.deep_stringify_keys!
  end

  def transform_id_data(model_data, table_association)
    return if @import_mapper_info.blank? || @import_mapper_info[table_association.to_sym].blank?
    old_id = model_data[:id]
    new_id = @import_mapper_info[table_association.to_sym][old_id]
    return if new_id.blank?
    model_data[:id] = new_id
  end

  def transform_creation_data(model_data, table_association, dump = false)
    transformable_types = [SandboxJob::JOB_TYPES[:data_migration], SandboxJob::JOB_TYPES[:diff_calculation]]
    if dump && table_association.in?(DECIMAL_TRANSFORMER_CLASSES)
      # Since BigDecimal is not behaving as expected in YAML load & dump
      MODEL_DECIMAL_FIELDS[table_association].each do |field_name|
        field_name = field_name.to_sym unless model_data.keys.first.is_a?(String)
        model_data[field_name] = model_data[field_name].to_s
      end
    end
    return model_data unless @job_type.in?(transformable_types)
    return model_data unless table_association.in?(CREATION_TRANSFORMER_MODELS)

    handler_class = get_cb_handler_class(table_association)
    klass = Sandbox::Transformer.const_get("#{handler_class}Transformer").new
    klass.instance_variable_set(:@field_transform_mapper, @field_transform_mapper)
    klass.instance_variable_set(:@mod, table_association)
    klass.instance_variable_set(:@import_mapper_info, @import_mapper_info)
    klass.instance_variable_set(:@import_column_mapper, @import_column_mapper)
    klass.instance_variable_set(:@field_transform_mapper, @field_transform_mapper)
    klass.instance_variable_set(:@field_ff_transform_mapper, @field_ff_transform_mapper)
    klass.instance_variable_set(:@service_catalog_field_name_mapper, @service_catalog_field_name_mapper)
    klass.instance_variable_set(:@pl_display_id_mapper, @pl_display_id_mapper)
    klass.instance_variable_set(:@bo_record_mod_mapper, @bo_record_mod_mapper)
    return klass.transform_pre_creation_data(model_data) if @job_type.eql?(SandboxJob::JOB_TYPES[:data_migration])
    return klass.transform_diff_calculation_data(model_data) if is_diff_transformable(handler_class)
    model_data
  end

  def transform_catalog_item_fields(object, model_data)
    model_data["field_options"] = model_data["field_options"].to_json if model_data["field_options"].present?
    model_data
  end

  def transform_agent_creation_data(object, model_data)
    model_data["license_type"] = Agent.license_types[object.license_type] if model_data["license_type"].present?
    model_data["agent_type"] = Agent.agent_types[object.agent_type] if model_data["agent_type"].present?
    model_data
  end

  def transform_user_creation_data(object, object_hash)
    object_hash["name"] = object.first_name
    object_hash[User.last_name.to_s] = object.last_name
    object_hash
  end

  def transform_cmdb_picklist_values(hash_data)
    return unless hash_data[:pickable_type]
    old_pk = hash_data[:pickable_id]
    hash_data[:pickable_id] = @import_mapper_info[hash_data[:pickable_type].to_sym][old_pk] if @import_mapper_info.dig(hash_data[:pickable_type].to_sym, old_pk).present?
  end

  def transform_model_data(mod, hash_data, dependencies, operation = nil, id = nil)
    transform_cmdb_picklist_values(hash_data) and return if mod.eql?(CMDB_PL_MODEL)
    dependencies.each do |model, mapper_column|
      old_pk = hash_data[mapper_column.to_sym]
      hash_data[mapper_column.to_sym] = @import_mapper_info[model.to_sym][old_pk] if @import_mapper_info.dig(model.to_sym,old_pk).present?
    end
    transform_column_data(mod, hash_data, operation, id)
  end


  def transform_column_data(mod, hash_data, operation, id, parent_id = nil)
    handler_class = get_cb_handler_class(mod)
    return unless handler_class.in?(TRANSFORMER_HANDLER_MODEL)
    klass = Sandbox::Transformer.const_get("#{handler_class}Transformer").new
    klass.instance_variable_set(:@mod, mod)
    klass.instance_variable_set(:@id, id)
    klass.instance_variable_set(:@operation, operation)
    klass.instance_variable_set(:@import_column_mapper, @import_column_mapper)
    klass.instance_variable_set(:@field_transform_mapper, @field_transform_mapper)
    klass.instance_variable_set(:@field_ff_transform_mapper, @field_ff_transform_mapper)
    klass.instance_variable_set(:@service_catalog_field_name_mapper, @service_catalog_field_name_mapper)
    klass.instance_variable_set(:@pl_display_id_mapper, @pl_display_id_mapper)
    klass.instance_variable_set(:@bo_record_mod_mapper, @bo_record_mod_mapper)
    klass.instance_variable_set(:@bo_record_display_id_mapper, @bo_record_display_id_mapper)
    if CI_TYPE_FIELD_TRANSACTION_MODELS.include?(mod)
      klass.instance_variable_set(:@available_ci_field_columns, @available_ci_field_columns)
      klass.instance_variable_set(:@ci_type_map, @ci_type_map)
    elsif LEGO_MODELS.include?(mod)
      klass.instance_variable_set(:@parent_id, parent_id)
    end
    klass.transform_data(hash_data, @import_mapper_info)
  end

private

   def is_diff_transformable(handler_class)
     Account.current.is_sandbox? && handler_class.in?(DIFF_TRANSFORMER_MODELS)
   end

  def get_cb_handler_class(mod)
    return FIELD_HANDLER_CLASS if (mod.in?(FIELD_MODELS) || mod.in?(PICKLIST_MODELS))
    return STATEFLOW_HANDLER_CLASS if (mod.eql?(STATE_TRANSITION_MODEL)|| mod.eql?(STATE_FLOW_MODEL))
    return CATALOG_ITEM_HANDLER_CLASS if CATALOG_ITEM_TRANSACTION_MODELS.include?(mod)
    return "Workflow" if mod.in?(WORKFLOW_MODELS)
    return CI_TYPE_FIELD_HANDLER_CLASS if CI_TYPE_FIELD_TRANSACTION_MODELS.include?(mod)
    return CONTACT_FIELD_MODEL if mod == CONTACT_FIELD_MODEL || mod == CONTACT_FIELD_CHOICE_MODEL
    return BUSINESS_OBJECT_HANDLER_CLASS if LEGO_MODELS.include?(mod)
    return SLA_POLICY_HANDLER_CLASS if mod == SLA_POLICY_MODEL
    return ASSIGNMENT_POLICY_HANDLER_CLASS if mod == ASSIGNMENT_POLICY_MODEL
    return OLA_POLICY_HANDLER_CLASS if mod == OLA_POLICY_MODEL
    return REQUESTER_GROUP_HANDLER_CLASS if mod == REQ_GROUP_MODEL
    return CONFIG_ITEM_HANDLER_CLASS if CMDB_FIELD_DATA_MODEL_MAPPING.value?(mod)
    mod.demodulize
  end
end