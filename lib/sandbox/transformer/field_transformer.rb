class Sandbox::Transformer::FieldTransformer

  include Sandbox::Constants
  include Sandbox::Helper::TicketFieldsHelper
  include Sandbox::Utils
  include Sandbox::SandboxMapperUtil

  def transform_data(hash_data, import_mapper_info)
    @import_mapper_info = import_mapper_info
    # TODO John Collins to remove this change after 6 months, as we won't need the reverse compatibility changes then
    hash_data[:state] = hash_data.delete(:active) || hash_data.delete('active') if @mod.eql?(TICKET_FIELD_MODEL) && (hash_data.key?(:active) || hash_data.key?('active'))
    if OPERATION_ADDED.eql?(@operation)
      modify_picklist_options(hash_data) if PICKLIST_MODELS.include?(@mod)
      handle_field_transformation(hash_data, @mod) unless Thread.current[:account_clone] || Thread.current[:v2_diff] || Thread.current[:sandbox_pk_transform]
      transform_pre_creation_data(hash_data.stringify_keys!) if Thread.current[:account_clone] && !PICKLIST_MODELS.include?(@mod)
      transform_display_id(hash_data, @mod) if PICKLIST_DISPLAY_ID_MODELS.include?(@mod) && !Thread.current[:account_clone]
      transform_col_name(hash_data, @mod) if vir_col_field?(hash_data) && !Thread.current[:v2_diff] && !Thread.current[:sandbox_pk_transform] && !Account.current.sandbox_v3?
    elsif OPERATION_MODIFIED.eql?(@operation) && Account.current.sandbox_v3?
      transform_col_name_v2(hash_data, @mod)
    end
    transform_lookup_conditions(hash_data) if @mod.eql?(TICKET_FIELD_MODEL) || @mod.eql?(ITIL_CHANGE_MODEL)
    handle_field_options(hash_data) if @mod.eql?(TICKET_FIELD_MODEL)
  end

  def transform_pre_creation_data(model_data)
    # Since file was written with prod account id replacing it to SB account id, so that custom fields field_<sb_acc_id>
    account_id = Account.current.id
    account_id = Thread.current[:clone_account] if Thread.current[:account_clone]
    handle_field_options(model_data) if @mod.eql?(TICKET_FIELD_MODEL)
    return model_data if @mod.eql?(ITIL_FILED_WS_MAPPING) || @mod.eql?(TICKET_FIELD_WS_MAPPING) || @mod.eql?(TICKET_PICKLIST_WS_MAPPING) || @mod.eql?(ITIL_PICKLIST_WS_MAPPING)
    handle_transformation(model_data, account_id)
  end

  def transform_diff_calculation_data(model_data)
    # Since file was written with prod account id replacing it, so that it will not be shown as diff
    account_id = Account.current.prod_account_id
    return model_data if @mod.eql?(ITIL_FILED_WS_MAPPING) || @mod.eql?(TICKET_FIELD_WS_MAPPING) || @mod.eql?(TICKET_PICKLIST_WS_MAPPING) || @mod.eql?(ITIL_PICKLIST_WS_MAPPING)
    return {} if @mod.eql?(ITIL_FIELD_MODEL) && model_data['field_type'] == 'default_due_by' && !Account.current.is_prod? && ignore_due_by?
    handle_transformation(model_data, account_id)
  end

  def transform_rs_data(model_obj, rs_import_info)
    return if model_obj.is_default_field?
    col_items = model_obj.name.split('_')[0..-2].push(Account.current.id)
    transformed_value = col_items.join('_')
    model_obj.name = transformed_value
  end

  def handle_transformation(model_data, account_id)
    # once reads flag is cleaned up, we can move text/para fields to NON_FLEXI_FIELD_TYPES
    if @mod.eql?(TICKET_FIELD_MODEL) || @mod.eql?(TICKET_NESTED_MODEL)
      replace_account_id(model_data, account_id) if model_data['flexifield_def_entry_id'] || NON_FLEXI_FIELD_TYPES.include?(model_data['field_type']) || (model_data['flexifield_def_entry_id'].nil? && non_filterable_field?(model_data['field_type'])) || (model_data['flexifield_def_entry_id'].nil? && model_data['workspace_id'] == Workspace::GLOBAL_WORKSPACE_DISPLAY_ID && model_data['prefered_ff_col'].present?)
    elsif @mod.eql?(ITIL_FIELD_MODEL) || @mod.eql?(ITIL_NESTED_MODEL)
      if model_data['column_name'].present? || (model_data['field_type'] == "custom_content".freeze) || (model_data['type'].eql?(ITIL_CHANGE_PLANNING) && model_data['name'].starts_with?('cfp_'))
        replace_account_id(model_data, account_id)
      end
    elsif @mod.eql?(SHARED_PL_MODEL)
      model_data["shareable_id"] = account_id if model_data["shareable_type"].eql?("Account")
    else
      name = @mod.eql?(FLEXI_FIELD_DEF_MODEL) ? FLEXI_FIELD_COLUMN : FIELD_NAME_COLUMN
      replace_account_id(model_data, account_id, name)
    end
    model_data
  end

  def transform_diff_creation_data(diff_hash, model_class)
    field_data = diff_hash[model_class.underscore]
    return diff_hash unless field_data.present? && Account.current.v2_prod?
    diff_field_handler(diff_hash, model_class) if model_class.eql?(TICKET_FIELD_MODEL) || model_class.eql?(ITIL_FIELD_MODEL)
    picklist_value_handler(diff_hash, model_class) if model_class.eql?(SHARED_PL_MODEL) || model_class.eql?(HELPDESK_PL_MODEL)
    diff_hash
  end

  def diff_field_handler(diff_hash, model_class)
    field_data = diff_hash[model_class.underscore]
    mapping_model_class = ((model_class == TICKET_FIELD_MODEL) ? TICKET_FIELD_WS_MAPPING : ITIL_FILED_WS_MAPPING)
    deleted_from_prod_reorder(diff_hash, model_class.underscore, mapping_model_class.underscore) if field_data[:added].present?
    field_data = filter_prod_deleted_fields(field_data) if field_data[:conflict].present?
    field_data[:modified] ||= {}
    delete_from_mapping_table(diff_hash, field_data , mapping_model_class.underscore)
    diff_hash
  end

  def picklist_value_handler(diff_hash, model_class)
    deleted_from_prod_reorder(diff_hash, model_class.underscore, nil) if diff_hash.dig(model_class.underscore, :added).present?
    diff_hash
  end

  def filter_prod_deleted_fields(field_data)
    field_data[:modified] ||= {}
    field_data[:conflict].each do |field_id, data|
      next unless data.key?(:deleted) || data.key?(:position)
      # Handle case where field is deleted in prod and not in sandbox
      transform_field_data(field_data, field_id, data)
    end
    field_data
  end

  def transform_field_data(field_data, field_id, data)
    field_data[:conflict].delete(field_id) if data.key?(:deleted) && data[:deleted][0] == true && data[:deleted][1] == false
    field_data[:modified][field_id] = field_data[:conflict].delete(field_id) if data.keys.length == 1 && data.key?(:position)
    field_data
  end

  def deleted_from_prod_reorder(diff_hash, model_class, mapping_model_class)
    module_name = Account.current.sandbox_v3? ? model_class.camelize : model_class
    added_ids = execute_on_sandbox_mapper(:find_list, { module_name: module_name, mapper_key: :added, workspace_id: Workspace.current.try(:display_id) }).pluck(:sb_record_id)

    deleted_ids = []
    diff_hash[model_class][:added].each do |file_name, _data|
      record_id = get_id_from_file(file_name)
      next if record_id.to_s.in?(added_ids)
      diff_hash[model_class][:added].delete(file_name)
      deleted_ids << record_id
    end
    delete_dependent_mapping(diff_hash, mapping_model_class, deleted_ids)
    diff_hash
  end

  def delete_dependent_mapping(diff_hash, module_name, deleted_ids)
    return diff_hash if diff_hash.dig(module_name, :added).blank?
    diff_hash[module_name][:added].each do |id, _data|
      file_id = id.to_s.split('_')[0].to_i
      diff_hash[module_name][:added].delete(id) if file_id.in?(deleted_ids)
    end
    diff_hash
  end

  def handle_field_transformation(hash_data, model)
    compute_user_column if compute_user_column_for_field_models?
    transform_ff_columns(hash_data) if FLEXI_FIELD_DEF_MODEL.eql?(model)
    transform_itil_cust_column(hash_data) if ITIL_FIELD_MODEL.eql?(model) && !Account.current.sandbox_v3?
    transform_itil_nest_column(hash_data) if ITIL_NESTED_MODEL.eql?(model) && !Account.current.sandbox_v3?
  end

  def modify_picklist_options(hash_data)
    new_pk = @import_mapper_info[hash_data[:pickable_type].to_sym][hash_data[:pickable_id]]
    hash_data[:pickable_id] = new_pk if new_pk.present?
  end

  private

  # Ignoring Due By field sandbox changes if problem sla is enabled in the production account.
  def ignore_due_by?
    current_account = Account.current
    Sharding.select_shard_of(current_account.prod_account_id) do
      account = Account.fetch_by_id(current_account.prod_account_id).make_current
      ActsAsTenant.current_tenant = account
      return account.problem_sla_policy_enabled?
    end
  ensure
    ActsAsTenant.current_tenant = current_account.make_current
  end

  def replace_account_id(model_data, account_id, column = FIELD_NAME_COLUMN)
    original_value = model_data[column]
    col_items = original_value.split('_')[0..-2].push(account_id)
    transformed_value = col_items.join('_')
    @field_transform_mapper[original_value] = transformed_value
    model_data[column] = transformed_value
  end

  def transform_itil_nest_column(hash_data)
    type = hash_data[:module_type]
    return if type.eql?(ITIL_CHANGE_PLANNING)
    field_class = Object.const_get(type)
    update_used_column(hash_data, field_class, type, "text")
  end

  def transform_itil_cust_column(hash_data)
    type = hash_data[:type]
    return if type.eql?(ITIL_CHANGE_PLANNING) || %w(custom_multi_select_dropdown custom_lookup custom_multi_lookup custom_content).include?(hash_data[:field_type])
    field_class = Object.const_get(type)
    dom_type = field_class::FIELD_CLASS[hash_data[:field_type].to_sym][:dom_type]
    dom_type = "text" if %w(dropdown dropdown_blank).include?(dom_type)
    update_used_column(hash_data, field_class, type, dom_type)
  end

  def transform_ff_columns(hash_data)
    col_type = hash_data[:flexifield_coltype]
    dom_type = get_master_dom_type(col_type)
    used_columns = @column_hash[TICKET_FIELD_MODEL][dom_type]
    total_columns = %w(dropdown date).include?(dom_type) ? Import::CustomField::FLEXIFIELDS_COLUMNS_SPECIAL_LIMITS[dom_type.to_sym] : Import::CustomField::FIELD_COLUMN_MAPPING[dom_type][1]
    transformed_value = (total_columns - used_columns).first
    original_value = hash_data[:flexifield_name]
    @field_transform_mapper[original_value] = transformed_value
    hash_data[:flexifield_name] = transformed_value
    used_columns << transformed_value
  end


  def update_used_column(hash_data, field_class, type, dom_type)
    used_columns = @column_hash[type][dom_type]
    transformed_value = (field_class::FIELD_COLUMN_MAPPING[dom_type][1] - used_columns).first
    original_value = hash_data[:column_name]
    @field_transform_mapper[original_value] = transformed_value
    hash_data[:column_name] = transformed_value
    used_columns << transformed_value
  end

  def compute_user_column
    current_account = Account.current
    @column_hash = {}

    # @column_hash[TICKET_FIELD_MODEL] will be computed only for ticketfield modules
    if ticket_field_modules?(@mod)
      ff_list = current_account.flexifield_def_entries.reload
      mod_hash = {}
      non_flexi_fields = %w(content multi_select lookup text paragraph)
      TICKET_FIELD_COLUMN_MAPPING.keys.each do |type|
        dom_type = get_master_dom_type(type)
        if non_flexi_fields.include?(dom_type)
          mod_hash[dom_type] = []
        else
          mod_hash[dom_type] = ff_list.select { |f| f.flexifield_coltype == dom_type }.map(&:flexifield_name)
        end
      end
      @column_hash[TICKET_FIELD_MODEL] = mod_hash
    end

    %i(problem change release).each do |modul|
      mod_fields = current_account.public_send("#{modul}_fields").reload
      mod_hash = {}
      field_type_list = ITIL_FIELD_COLUMN_MAPPING.keys
      field_type_list << "dropdown_blank"
      field_type_list.each { |type|  mod_hash[type] = mod_fields.select{|f| f.dom_type == type && !f.column_name.nil?}.map(&:column_name) }
      nest_column_names = current_account.public_send("#{modul}_nested_fields").where.not(column_name: nil).pluck(:column_name)

      mod_hash["text"].concat(nest_column_names) if nest_column_names
      mod_hash["text"].concat(mod_hash.delete("dropdown")) if mod_hash["dropdown"]
      mod_hash["text"].concat(mod_hash.delete("dropdown_blank")) if mod_hash["dropdown_blank"]

      @column_hash[ITIL_MOD_FIELD_MAP[modul]] = mod_hash
    end
    @column_hash
  end

  def transform_display_id(hash_data, mod)
    return if Account.current.new_choice_display_id_logic?
    pl_type = (mod == "Itil::SharedPicklistValue") ? mod : hash_data[:pickable_type]
    redis_key_name = PL_DISPLAY_ID_MAPPER[pl_type]
    prod_redis_key = Redis::RedisKeys.key(redis_key_name, Account.current.id)
    prod_display_id = RedisDisplayId.increment(prod_redis_key, 1)
    @pl_display_id_mapper[mod.to_sym] ||= {}
    @pl_display_id_mapper[mod.to_sym][hash_data[:display_id]] = prod_display_id
    hash_data[:display_id] = prod_display_id
  end

  def transform_col_name(hash_data, mod)
    if mod.eql?(TICKET_FIELD_MODEL)
      original_value, transformed_value = transform_ticket_vir_col_names(hash_data, mod)
    elsif hash_data[:type].eql?("Itil::ChangeField")
      field_constant = (hash_data[:field_type] == 'custom_lookup') ? 'LOOKUP_FIELDS' : 'MS_FIELDS'
      available_columns = Itil::ChangeField.const_get(field_constant)
      original_value = hash_data[:column_name]
      used_col_list = Account.current.change_fields.reload.select { |f| f.multi_select_field? || f.all_lookup_field? }.map(&:column_name)
      transformed_value = (available_columns - used_col_list).first
      hash_data[:column_name] = transformed_value
    end
    @field_transform_mapper[original_value] = transformed_value
  end

  def transform_col_name_v2(hash_data, mod)
    if (mod.eql?(TICKET_FIELD_MODEL) || mod.eql?(TICKET_NESTED_MODEL)) && hash_data.key?(:prefered_ff_col)
      hash_data.delete(:prefered_ff_col)
    elsif (mod.eql?(ITIL_FIELD_MODEL) || mod.eql?(ITIL_NESTED_MODEL)) && hash_data.key?(:column_name)
      hash_data.delete(:column_name)
    end
    hash_data
  end

  def transform_ticket_vir_col_names(hash_data, mod)
    field_type = hash_data[:field_type]
    if prefix_key_field?(field_type) || non_filterable_field?(field_type)
      original_value = hash_data[:prefered_ff_col]
      field_types = Import::CustomField::MULTISELECT_TYPES.include?(field_type) ? Import::CustomField::MULTISELECT_TYPES : field_type
      used_col_list = Account.current.all_ticket_fields.reload.where("field_type IN (?)", field_types).map(&:prefered_ff_col)
      transformed_value = (virtual_columns(field_type) - used_col_list).first
      hash_data[:prefered_ff_col] = transformed_value
    end
    [original_value, transformed_value]
  end

  def transform_lookup_conditions(hash_data)
    field_type = hash_data.dig(:field_type) || hash_data.dig('field_type')
    return unless Itil::LookupMethods::LOOKUP_FIELD_TYPES.include?(field_type)
    field_options = hash_data.dig(:field_options) || hash_data.dig('field_options')
    field_options.deep_symbolize_keys!
    conditions = field_options.dig(:conditions)
    return if conditions.blank?
    conditions.each do |cond|
      old_id = cond[:value]
      model_name = WORKFLOW_COLUMN_MOD_MAP[cond[:name].to_sym]
      next unless old_id.present? && @import_mapper_info.dig(model_name, old_id.to_i).present?
      cond[:value] = @import_mapper_info.dig(model_name, old_id.to_i)
    end
    field_options[:conditions] = conditions
  end

  def handle_field_options(hash_data)
    field_options = hash_data.dig(:field_options) || hash_data.dig('field_options')
    field_options.deep_stringify_keys! if field_options.present?
    handle_bo_lookup_conditions(field_options) if field_options&.dig('bo_id').present?
    hash_data
  end

  def compute_user_column_for_field_models?
    [TICKET_FIELD_MODEL, ITIL_FIELD_MODEL, TICKET_NESTED_MODEL, ITIL_NESTED_MODEL, FLEXI_FIELD_DEF_MODEL].include?(@mod)
  end

  def handle_bo_lookup_conditions(field_options)
    field_options['conditions'].each do |condition|
      condition['value'] = transform_field_name(condition['value']) if condition['parent_value'].eql?('ticket_fields')
    end
  end

  def transform_field_name(field_name)
    replace_acc_id = Thread.current[:account_clone] ? Thread.current[:clone_account] : Account.current.id
    field_name = field_name.split('_')[0..-2].push(replace_acc_id)
    field_name.join('_')
  end
end
