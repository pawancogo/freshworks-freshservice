# frozen_string_literal: true

class Sandbox::Transformer::BusinessRuleTransformer
  include Sandbox::Constants
  include Sandbox::Utils
  include Itil::MultiselectMethods
  POPULATE_ACTIONS = %w(populate remove)

  def transform_pre_creation_data(model_data)
    transform_hash_data(model_data)
  end

  def transform_rs_data(model_obj, rs_import_info)
    model_data = { rule_data: model_obj.rule_data }
    model_data = transform_hash_data(model_data)
    model_data[:rule_data] = transform_business_rule(model_data[:rule_data])
    model_obj.rule_data = model_data[:rule_data]
  end

  def transform_diff_calculation_data(model_data)
    transform_hash_data(model_data)
    model_data
   end

  def transform_data(hash_data, import_mapper_info)
    return unless hash_data[:rule_data].present?
    @import_mapper_info = import_mapper_info
    if hash_data[:item_id].present?
      prod_value = @import_mapper_info[CATALOG_ITEM_MODEL.to_sym][hash_data[:item_id].to_s.to_i] if @import_mapper_info[CATALOG_ITEM_MODEL.to_sym].present?
      hash_data[:item_id] = prod_value.present? ? prod_value : hash_data[:item_id]
    end
    rule_data = transform_business_rule(hash_data[:rule_data])
    hash_data[:rule_data] = rule_data.to_json
   end

  def transform_diff_creation_data(diff_hash, model_class)
    return diff_hash
    br_data = diff_hash['business_rule']
    return diff_hash if br_data.nil?
    conflict_data = br_data[:conflict]
    return diff_hash if conflict_data.nil?
    br_data[OPERATION_SYNC_ERROR] = {}
    conflict_data.each do |key, value|
      if (:rule_data).in?(value.keys)
        br_data[OPERATION_SYNC_ERROR][key] = {sync_error: I18n.t('js_translations.sandbox.business_rule.sync_error')}
        conflict_data.length.eql?(1) ? br_data.delete(:conflict) : conflict_data.delete(key)
      end
    end
    diff_hash
  end

  private

  def transform_condition_values(condition_data)
    value = condition_data[:value]
    mapper = module_mapper(condition_data, condition_data[:name])
    if condition_data[:placeholder]
      condition_data[:value] = transform_placeholder_value(condition_data[:value])
    elsif value.is_a?(Array)
      condition_data[:value] = value.map! { |val| mapper[val.to_i].present? ? mapper[val.to_i].to_s : val.to_s }
    else
      condition_data[:value] = mapper[value.to_i].present? ? mapper[value.to_i].to_s : value.to_s
    end
    condition_data
  end

  def transform_action_values(action_data)
    mapper = module_mapper(action_data, action_data[:name][0])
    value = action_data[:values]
    if value.present? && value[0].is_a?(Hash)
      action_data[:values] = transform_nested_data value
    elsif !POPULATE_ACTIONS.include?(action_data[:property])
      new_pk = mapper[action_data[:name][0]]
      action_data[:name][0] = new_pk if new_pk.present? && Account.current.sandbox_v3?
    else
      action_data[:values] = value.map! { |val| mapper[val.to_i].present? ? mapper[val.to_i] : val }
    end
    action_data
  end

  def transform_business_rule(rule_data)
    rule_data = JSON.parse(rule_data) if (Thread.current[:account_clone] || Thread.current[:sandbox_data_migration]) && (rule_data.class.eql?(String) || rule_data == 'null')
    rule_data.deep_symbolize_keys!
    rule_data = transform_rule_data(rule_data) if Thread.current[:account_clone]
    values = rule_data[:condition_data][:all] || rule_data[:condition_data][:any]
    actions = rule_data[:action_data][:action]
    all_actions = rule_data[:action_data][:action]
    return rule_data if values.nil? && actions.nil?
    transform_bundle_items(all_actions)
    values.each do |condition|
      transform_condition_values(condition)
    end if values.present?
    actions.each do |action_data|
      transform_action_values(action_data)
    end if actions.present?
    rule_data
  end

  def transform_rule_data(rule_data)
    action_data = rule_data[:action_data][:action]
    action_data = transform_actions action_data
    values = rule_data[:condition_data][:all] || rule_data[:condition_data][:any]
    values = transform_conditions values unless values.nil?
    rule_data
  end

  def transform_actions(action_data)
    action_data.each do |action|
      transformed_action_names = []
      action[:name].each do|name|
        transformed_name = get_field_name(name)
        transformed_action_names.push(transformed_name)
      end
      action[:name] = transformed_action_names
      action[:nested_levels] = transform_nested_level action[:nested_levels] if action[:nested_levels].present?
    end
    action_data
  end

  def transform_conditions values
    values.each do |condition|
      condition[:name] = get_field_name(condition[:name], condition[:evaluate_on])
    end
    values
  end

  def transform_hash_data(model_data)
    model_data.deep_symbolize_keys!
    rule_data = model_data[:rule_data]
    action_data = rule_data[:action_data][:action]
    action_data.each do |action|
      transformed_action_names = []
      action[:name].each do|name|
        transformed_name = get_field_name(name)
        transformed_action_names.push(transformed_name)
      end
      action[:name] = transformed_action_names
      action[:nested_levels] = transform_nested_level action[:nested_levels] if action[:nested_levels].present?
    end
    values = rule_data[:condition_data][:all] || rule_data[:condition_data][:any]
    return model_data if values.nil?
    values.each do |condition|
      condition[:name] = get_field_name(condition[:name])
      condition[:value] = transform_placeholder_value(condition[:value]) if condition[:placeholder]
    end
    model_data
  end

  # rubocop:disable Metrics/AbcSize

  def transform_nested_data(value)
    mapper = @pl_display_id_mapper[HELPDESK_PL_MODEL.to_sym] || {}
    value.each do |field|
      field[:display_id] = mapper[field[:display_id]].present? ? mapper[field[:display_id]] : field[:display_id]
      field[:nested_options].each do |nested_field|
        nested_field[:display_id] = mapper[nested_field[:display_id]].present? ? mapper[nested_field[:display_id]] : nested_field[:display_id]
        nested_field[:nested_options].each do |last_level|
          last_level[:display_id] = mapper[last_level[:display_id]].present? ? mapper[last_level[:display_id]] : last_level[:display_id]
        end
      end
    end
    value
  end
  # rubocop:enable Metrics/AbcSize

  def transform_nested_level(nested_levels)
    transformed_nested_names = []
    nested_levels.each do|name|
      transformed_name = get_field_name(name)
      transformed_nested_names.push(transformed_name)
    end
    transformed_nested_names
  end

  def transform_placeholder_value(value)
    field_name = value.split('.')[1]
    data_split = field_name.split('_')
    field_name = data_split[0..-2].push(Account.current.id).join('_') if !Account.current.is_sandbox? && data_split.last == Account.current.sandbox_account_id&.to_s
    value = "#{value.split('.')[0]}.#{field_name}"
    return value
  end

  def get_field_name(name, execute_on = nil)
    return @field_ff_transform_mapper.dig(execute_on, name) if execute_on.present? && @field_ff_transform_mapper.dig(execute_on, name).present?
    return @field_transform_mapper[name] if @field_transform_mapper[name].present?
    return name if ticket_column_name(name) || change_column_name(name)
    return @service_catalog_field_name_mapper[name] if  @service_catalog_field_name_mapper && @service_catalog_field_name_mapper[name].present?
    acc = Account.current
    data_split = name.split('_')
    last_comp =  data_split.last
    name = data_split[0..-2].push(acc.prod_account_id).join('_') if sb_account? && last_comp == acc.id.to_s && !Thread.current[:sandbox_pk_transform]
    if (sb_account? && last_comp == prod_acc_id) || (Thread.current[:account_clone] && last_comp == Thread.current[:clone_source_acc_id])
      name = data_split[0..-2].push(acc.id).join('_')
    end
    name
  end

  def module_mapper(condition_data, condition_name)
    mapper = {}
    if condition_data[:data_source].present?
      mapper = lookup_mapper_data(condition_data)
    elsif BUSINESSRULE_COLUMN_MOD_MAP.key?(condition_name.to_sym)
      mapper = @import_mapper_info[BUSINESSRULE_COLUMN_MOD_MAP[condition_name.to_sym]]
      mapper.merge!(@import_mapper_info[BUSINESSRULE_REQ_GROUP_MAP[condition_name.to_sym]]) if condition_name.to_sym.in?(BUSINESSRULE_REQ_GROUP_MAP)
    elsif !POPULATE_ACTIONS.include?(condition_data[:property])
      mapper = @field_transform_mapper if Account.current.sandbox_v3?
    elsif !condition_data[:placeholder]
      mapper = @pl_display_id_mapper[HELPDESK_PL_MODEL.to_sym]
    end
    return mapper || {}
  end

  def transform_bundle_items(actions)
    actions.each do |action_data|
      values = action_data[:name]
      if values.is_a?(Array)
        values.map! { |val| val.include?('bundleitem_') ? bundle_id(val) : val }
      end
      action_data[:name] = values
    end
  end

  def bundle_id(value)
    id = value.split('_')[1]
    id = @import_mapper_info.dig(CATALOG_ITEM_MODEL.to_sym, id.to_s.to_i).present? ? @import_mapper_info[CATALOG_ITEM_MODEL.to_sym][id.to_s.to_i] : id
    value = "bundleitem_#{id}"
    return value
  end
  # For tranforming field name while sanebox creation
  def sb_account?
    Account.current.configs.sandbox_config&.config&.key?(:prod)
  end

  def prod_acc_id
    Account.current.configs.sandbox_config.config[:prod][:id].to_s
  end
end
