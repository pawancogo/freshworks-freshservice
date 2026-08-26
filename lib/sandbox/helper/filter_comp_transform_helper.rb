# frozen_string_literal: true

module Sandbox::Helper::FilterCompTransformHelper
  include Sandbox::Utils
  include Sandbox::Constants
  include Itil::MultiselectMethods
  FILTER_COMP_CONDITION_CONFIG = {
    group_id: :Group,
    department_id: :"Itil::Department",
    source: :"Helpdesk::TicketSource",
    requested_parent_catalog_category: :"Catalog::Category",
    requested_parent_catalog_item: :"Catalog::Item",
    email: :User,
    responder_id: :User,
    agent_id: :User,
    status: :"Helpdesk::TicketStatus",
    departments: :"Itil::Department",
    locations: :"Cmdb::Location",
    reporting_manager_id: :User
  }

  def transform_condition_data(model_data, condition_col)
    model_data.deep_symbolize_keys!
    return model_data unless cond_v2?(model_data[condition_col])
    model_data[condition_col] = filter_comp_transform_data(model_data[condition_col])
    model_data
 end

  def filter_comp_transform_data(cond_data)
    cond_data = JSON.parse(cond_data) if (Thread.current[:account_clone] || Thread.current[:sandbox_data_migration]) && (cond_data.class.eql?(String) || cond_data == 'null')
    return nil unless cond_data.present?
    cond_data = cond_data.deep_symbolize_keys
    conditions = cond_data[:all] || cond_data[:any]
    return cond_data unless conditions.present?
    conditions.each do |condition|
      condition[:name] = filer_comp_get_field_name(condition[:name], condition[:evaluate_on].to_sym)
      transform_condition_values(condition) if @import_mapper_info.present?
      condition[:subcondition_data] = filter_comp_transform_data(condition[:subcondition_data]) if condition.dig(:subcondition_data).present?
    end
    cond_data
  end

  def filer_comp_get_field_name(name, execute_on = nil)
    return filer_comp_get_field_name_v2(name, execute_on) if v2?
    @field_transform_mapper[name].present? ? @field_transform_mapper[name] : name
  end

  def filer_comp_get_field_name_v2(name, execute_on = nil)
    return @field_ff_transform_mapper.dig(execute_on, name) if execute_on.present? && @field_ff_transform_mapper.dig(execute_on, name).present?
    return @field_transform_mapper[name] if @field_transform_mapper[name].present?
    return name if ticket_column_name(name) || change_column_name(name)
    return @service_catalog_field_name_mapper[name] if  @service_catalog_field_name_mapper && @service_catalog_field_name_mapper[name].present?
    acc = Account.current
    data_split = name.split('_')
    last_comp =  data_split.last
    name = data_split[0..-2].push(acc.prod_account_id).join('_') if sb_account? && last_comp == acc.id.to_s && !Thread.current[:sandbox_pk_transform]
    return name unless (sb_account? && last_comp == prod_acc_id) || (Thread.current[:account_clone] && last_comp == Thread.current[:clone_source_acc_id])
    name = data_split[0..-2].push(acc.id).join('_')
    name
  end

  # For tranforming field name while sanebox creation
  def sb_account?
    Account.current.configs.sandbox_config&.config&.key?(:prod)
  end

  def prod_acc_id
    Account.current.configs.sandbox_config.config[:prod][:id].to_s
  end

  def transform_condition_values(condition_data)
    if condition_data[:data_source].present?
      mapper_data = lookup_mapper_data(condition_data)
    elsif FILTER_COMP_CONDITION_CONFIG.key?(condition_data[:name].to_sym)
      mapper_data = @import_mapper_info[FILTER_COMP_CONDITION_CONFIG[condition_data[:name].to_sym]]
    else
      mapper_data = @pl_display_id_mapper[HELPDESK_PL_MODEL.to_sym]
    end
    mapper_data ||= {}
    value = condition_data[:value]
    if value.is_a?(Array)
      condition_data[:value] = value_mapper(mapper_data, value)
    else
      condition_data[:value] = mapper_data.dig(value.to_i).present? ? mapper_data[value.to_i].to_s : value.to_s
    end
    condition_data
  end

  def value_mapper(mapper_data, value)
    value.map! { |val| mapper_data.dig(val.to_i).present? ? mapper_data[val.to_i].to_s : val.to_s }
  end

  def v2?
    Account.current.is_sandbox? ? Account.current.v2_prod? : Account.current.v2_sandbox?
  end

  def cond_v2?(condition_data)
    condition_data.present? && (condition_data.key?(:all) || condition_data.key?(:any))
 end
end
