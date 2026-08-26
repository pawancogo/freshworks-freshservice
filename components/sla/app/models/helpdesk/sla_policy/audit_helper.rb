# frozen_string_literal: true

module Helpdesk::SlaPolicy::AuditHelper
  include Helpdesk::BaseLevelPolicy::CommonMethods

  META_FIELDS = {group_id: :groups, requester_id: :users, reporting_manager_id: :users, owner_id: :users, responder_id: :users, department_id: :departments, department_ids: :departments, requested_parent_catalog_item: :catalog_items, requested_parent_catalog_category: :catalog_categories, change_window_id: :change_windows, workspace_id: :workspaces }
  def handle_value_transformation(condition_names)
    condition_names.each do |key, conditions|
      handle_parent_entity_value_transformation(key, conditions)
    end
  end

  # same method been referenced in OLA for transforming default fields
  def handle_parent_entity_value_transformation(key, conditions)
    conditions.each do |condition|
        value = condition[:value]
        case key.to_sym
        when :group_id, :department_id, :responder_id, :requester_id, :requested_parent_catalog_item, :requested_parent_catalog_category, :owner_id, :change_window_id, :workspace_id
          condition[:value] = construct_condition_names(value[0], value[1], META_FIELDS[key.to_sym])
        when :source
          condition[:value] = transform_value(value[0], value[1], key)
        when :urgency, :impact, :risk, :change_type
          condition[:value] = transform_value(value[0], value[1], key) if sla_policy_object?
        else
          handle_custom_field_transformation(key, condition)
        end
    end
  end

  def handle_custom_field_transformation(key, condition)
    condition[:value] = handle_dropdown_field_transformation(key, condition[:value], condition.dig(:evaluate_on)) if msf_lf_dropdown_field?(key)
  end

  def msf_lf_dropdown_field?(key)
    Import::CustomField::MSF_VIR_COL_PREFIX.any? { |_k, v| key.starts_with?(v) } || key.starts_with?(Import::CustomField::LF_VIR_COL_PREFIX)
  end

  def construct_condition_names(source_condition_ids, target_condition_ids, table_name)
    key, columns_to_fetch = :id, 'id, name'
    condition_ids = [source_condition_ids, target_condition_ids].flatten.compact
    if table_name.eql?(:workspaces)
      key = :display_id
      columns_to_fetch = 'display_id, name'
    end
    condition_hash = account.safe_send(table_name).where(key => condition_ids).select(columns_to_fetch).each_with_object({}) { |condition, hsh| hsh[condition.safe_send(key)] = condition.name }
    source_condition_ids = source_condition_ids.is_a?(Array) ? source_condition_ids.map(&:to_i) : source_condition_ids.to_i
    target_condition_ids = target_condition_ids.is_a?(Array) ? target_condition_ids.map(&:to_i) : target_condition_ids.to_i
    old_condition_name = condition_hash.values_at(*source_condition_ids) if source_condition_ids.present?
    new_condition_name = condition_hash.values_at(*target_condition_ids) if target_condition_ids.present?
    [old_condition_name, new_condition_name]
  end

  def transform_value(old_ids, new_ids, field_type)
    old_value = old_ids.is_a?(Array) ? old_ids.map { |value| I18n.t(default_value_list(field_type)[value.to_i], default: default_value_list(field_type)[value.to_i]) } :
      I18n.t(default_value_list(field_type)[old_ids.to_i], default: default_value_list(field_type)[old_ids.to_i]) if old_ids.present?
    new_value = new_ids.is_a?(Array) ? new_ids.map { |value| I18n.t(default_value_list(field_type)[value.to_i], default: default_value_list(field_type)[value.to_i]) } :
      I18n.t(default_value_list(field_type)[new_ids.to_i], default: default_value_list(field_type)[new_ids.to_i]) if new_ids.present?
    [old_value, new_value]
  end

  def default_value_list(field_type)
    case field_type
    when 'urgency' then
      TicketConstants.urgency_list
    when 'impact' then
      TicketConstants.impact_list
    when 'source' then
      Helpdesk::TicketSource.source_choices_by_id(Account.current).to_h
    when 'risk' then
      Itil::ChangeConstants.risk_list.to_h.invert
    when 'change_type' then
      Itil::ChangeConstants.change_type_list_name.to_h
    else
      {}
    end
  end

  def match_type(target_hash)
    t_match_type = RuleEngine::NestedCondition::ANY if target_hash.key?(RuleEngine::NestedCondition::ANY)
    t_match_type ||= RuleEngine::NestedCondition::ALL
    t_match_type
  end

  def sla_policy_object?
    self.class.name.eql?('Helpdesk::SlaPolicy')
  end
end
