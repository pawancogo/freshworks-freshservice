# frozen_string_literal: true

module Helpdesk::BaseLevelPolicy::CentralMethods
  include Helpdesk::SlaPolicy::AuditHelper

  def parse_model_changes(_changes)
    Sharding.run_on_replica do
      conditions = _changes.delete(:conditions) if _changes.key?(:conditions)
      condition_hash = cond_v2_format?(conditions.last) ? build_conditions_v2(*conditions) : build_conditions(*conditions) if conditions.present?
      _changes[:conditions] = condition_hash if condition_hash.present?
      return _changes unless _changes.key?(:escalations)
      central_escalation_hash = _changes.delete(:escalations)
      build_response_escalation_rule(central_escalation_hash, _changes)
      escalation_hierarchy_hash = {}
      escalation_levels = sla_policy_object? ? Helpdesk::SlaPolicy::ESCALATION_LEVELS_OPTIONS : Helpdesk::OlaPolicy::ESCALATION_LEVELS_OPTIONS
      escalation_levels.each do |level|
        escalation_hierarchy_hash.merge!(build_escalations(*central_escalation_hash, :resolution, level))
      end
      _changes[:escalation_hierarchy] = escalation_hierarchy_hash if escalation_hierarchy_hash.present?
      _changes
    end
  end

  def build_response_escalation_rule(central_escalation_hash, changes)
    return unless sla_policy_object?
    escalation_rule_hash = build_escalations(*central_escalation_hash, :response, 1)
    changes[:escalation_rule] = escalation_rule_hash if escalation_rule_hash.present?
  end

  def build_conditions_v2(source_hash, target_hash)
    changed_conditions = {}
    # First time migration case needs to be removed later
    source_hash = {} unless cond_v2_format?(source_hash)
    s_match_type = match_type(source_hash)
    t_match_type = match_type(target_hash)
    condition_changes = build_condition_names_v2(source_hash, target_hash, s_match_type, t_match_type)
    changed_conditions[:match_type] = t_match_type if condition_changes.present? || s_match_type != t_match_type
    changed_conditions.merge!(condition_changes)
    changed_conditions
  end

  def cond_v2_format?(condition)
    condition.present? && (condition.key?(:all) || condition.key?(:any))
  end

  def build_condition_names_v2(source_hash, target_hash, s_match_type, t_match_type)
    condition_names = {}
    source_condition = source_hash[s_match_type]
    target_condition = target_hash[t_match_type]
    updated_condition(source_condition, target_condition, condition_names) if source_condition.present?
    added_condition(target_condition, condition_names) if target_condition.present?
    handle_value_transformation(condition_names)
    condition_names
  end

  def updated_condition(source_condition, target_condition, condition_names)
    source_condition.each do |source|
      target, same_target_present = fetch_matching_target_condition(source, source_condition, target_condition)
      next unless same_target_present
      delete_from_target_condition(target_condition, target) if target.present?
      condition_names[source[:name]] ||= []
      condition_hash = condition_change(source, target)
      condition_names[source[:name]] << condition_hash if condition_hash.present?
      condition_names.delete(source[:name]) if condition_names[source[:name]].blank?
    end
    condition_names
  end

  def fetch_matching_target_condition(source, source_condition, target_condition)
    same_target = fetch_matching_condition(target_condition, source) if target_condition.present?
    target = nil
    if same_target.present? && (same_target.key?(:subcondition_data) || source.key?(:subcondition_data))
      target = same_target
    else
      (delete_from_target_condition(target_condition, same_target) && return) if same_target.present?
      target = fetch_matching_target_from_source(source, source_condition, target_condition)
    end
    return target, true
  end

  def delete_from_target_condition(target_condition, target)
    target_index = target_condition.find_index(target)
    target_condition.delete_at(target_index)
  end

  def fetch_matching_target_from_source(source, source_condition, target_condition)
    target = target_condition.detect { |h| h[:name] == source[:name] && (sla_policy_object? || (h[:evaluate_on] == source[:evaluate_on]) ) } if target_condition.present?
    present_in_source = fetch_matching_condition(source_condition, target) if target.present?
    target = nil if present_in_source.present?
    target
  end

  def fetch_matching_condition(conditions, current_condition)
    conditions.detect { |h| h[:name] == current_condition[:name] && h[:operator] == current_condition[:operator] && h[:value].presence == current_condition[:value].presence && (sla_policy_object? || (h[:evaluate_on] == current_condition[:evaluate_on])) }
  end

  def condition_change(source, target)
    condition_hash, target_subcond = generate_condition_diff_hash(source, target)
    sub_cond = build_conditions_v2(source[:subcondition_data] || {}, target_subcond) if source[:name].to_sym == :ticket_type
    condition_hash[:subcondition] = sub_cond if sub_cond.present?
    condition_hash
  end

  def generate_condition_diff_hash(source, target)
    condition_hash = {}
    if target.present?
      target_subcond = target[:subcondition_data] || {}
      condition_hash = { operator: [source[:operator], target[:operator]], value: [source[:value], target[:value]], evaluate_on: target[:evaluate_on] } if source[:operator] != target[:operator] || source[:value] != target[:value]
    else
      target_subcond = {}
      condition_hash = { operator: [source[:operator], nil], value: [source[:value], nil], evaluate_on: source[:evaluate_on] }
    end
    return condition_hash, target_subcond
  end

  def added_condition(target_condition, condition_names)
    target_condition.each do |condition|
      operator = condition[:operator]
      value = condition[:value]
      condition_names[condition[:name]] ||= []
      condition_hash = {operator: [nil, operator], value: [nil, value]}
      condition_hash.merge!(evaluate_on: condition[:evaluate_on]) if condition[:evaluate_on].presence
      sub_cond = build_conditions_v2({}, condition[:subcondition_data] || {}) if condition[:name].to_sym == :ticket_type
      condition_hash[:subcondition] = sub_cond if sub_cond.present?
      condition_names[condition[:name]] << condition_hash
    end
    condition_names
  end

  def build_escalations(source_hash, target_hash, escalation_type, level)
    return {} if source_hash[escalation_type].blank? && target_hash[escalation_type].blank?
    changed_escalations = {}
    [:time, :agents_id, :ag_list].each do |field|
      source_response, target_response = get_changed_escalations(source_hash, target_hash, escalation_type, level, field)
      if source_response != target_response
        changed_escalations["#{escalation_type}_#{field}_#{level}".to_sym] = [source_response, target_response]
        changed_escalations["#{escalation_type}_to_escalate_to_#{level}".to_sym] = [build_escalate_to(source_hash, escalation_type, level), build_escalate_to(target_hash, escalation_type, level)] if (field == :agents_id || field == :ag_list) && changed_escalations["#{escalation_type}_to_escalate_to_#{level}".to_sym].nil?
      end
    end
    changed_escalations
  end

  def get_changed_escalations(source_hash, target_hash, escalation_type, level, field)
    source_escalation = source_hash.dig(escalation_type, :"#{level}", field) if source_hash[escalation_type].present?
    target_escalation = target_hash.dig(escalation_type, :"#{level}", field) if target_hash[escalation_type].present?
    source_escalation = source_escalation.sort if source_escalation.is_a?(Array)
    target_escalation = target_escalation.sort if target_escalation.is_a?(Array)
    return source_escalation.presence, target_escalation.presence
  end

  def build_escalate_to(escalate_hash, escalation_type, level)
    return unless escalate_hash[escalation_type].present? && escalate_hash.dig(escalation_type, :"#{level}").present?
    escalation_response = escalate_hash.dig(escalation_type, :"#{level}")
    escalate_to_list = []
    escalate_to_list << build_escalation_agents(escalation_response[:agents_id]) if escalation_response[:agents_id].present?
    escalate_to_list << account.groups.where(id: escalation_response[:ag_list]).pluck(:name) if escalation_response[:ag_list].present?
    escalate_to_list.flatten
  end

  def build_escalation_agents(agent_ids)
    user_place_holder_translation_keys = {agent_assigned: I18n.t('sla_policy.assigned_agent'), reporting_manager: I18n.t('user.reporting_manager'),
      agent_assigned_in_parent_entity: I18n.t('js_translations.ola_policy.agent_assigned_in_parent_entity', entity: parent_module_name),
      reporting_manager_of_agent_assigned_in_parent_entity: I18n.t('js_translations.ola_policy.reporting_manager_of_agent_assigned_in_parent_entity', entity: parent_module_name)
    }
    escalation_user_place_holders = agent_ids & BaseLevelAgreement::USER_PLACE_HOLDER.values
    escalate_agents_list = account.users.get_users_by_ids(agent_ids).map(&:second)
    escalation_user_place_holders.each { |source_item| escalate_agents_list << user_place_holder_translation_keys[BaseLevelAgreement::USER_PLACE_HOLDER.key(source_item)] }
    escalate_agents_list
  end

  def parent_module_name
    return if sla_policy_object?
    OlaPolicy::Constants::PARENT_ENTITY_KEY_TO_VALUE_MAP[parent_entity].capitalize
  end
end
