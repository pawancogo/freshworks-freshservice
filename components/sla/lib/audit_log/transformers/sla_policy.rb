# frozen_string_literal: true
class AuditLog::Transformers::SlaPolicy < AuditLog::Transformers::Base
  include AuditLog::Transformers::BaseLevelAgreement
  attr_accessor :humanized_changes

  TRANSFORMERS_HASH = {
    'ticket': Ticket::AuditLog::Transformers::SlaTransformer,
    'change': Change::AuditLog::Transformers::SlaTransformer,
    'problem': Problem::AuditLog::Transformers::SlaTransformer
  }

  def initialize(entry, options = {})
    super(entry, options)
    @action = @entry.dig(:content, :properties, :deleted) ? :delete : @entry[:action]
    @humanized_changes = []
  end

  def transform_description
    return [] if (parent_entity.eql?('change') && !Account.current.change_sla_policy_enabled?) ||
        (parent_entity.eql?('problem') && !Account.current.problem_sla_policy_enabled?)
    humanize_state_changes(@entry[:content][:changes])
  end

  private

  def sla_policy
    @sla_policy ||= @entry[:content][:properties] || {}
  end

  def t(key, options = {})
    sla_policy_object.t(key, options)
  end

  def parent_entity
    sla_policy.key?(:parent_entity) ? sla_policy[:parent_entity] : 'ticket'
  end

  def sla_policy_object
    @sla_policy_object ||= TRANSFORMERS_HASH[parent_entity.to_sym].new
  end

  def humanize_state_changes(changes)
    case @action.to_sym
    when :create
      name_desc_changes(changes)
      sla_detail_create(changes)
      get_changes(changes)
    when :update
      name_desc_changes(changes)
      update_changes(changes)
    when :delete
      @humanized_changes << t('delete.deleted_slapolicy', {sla_policy_name: changes[:name][0]})
    end
    @humanized_changes.compact
  end

  def object_name(properties)
    @entry.dig(:content, :properties, :deleted) ? @entry.dig(:content, :changes, :name)[0] : super
  end

  def object_type(content)
    sla_policy_object.object_type
  end

  def update_changes(changes)
    if changes[:active].present? || changes[:position].present?
      @humanized_changes << (changes[:active][1] ? t('update.enabled_slapolicy') : t('update.disabled_slapolicy')) if changes[:active].present?
      @humanized_changes << get_value(:position, changes.dig(:position, 0), changes.dig(:position, 1)) if changes.dig(:position, 0) && changes.dig(:position, 1)
    else
      @humanized_changes << t('update.title', {name: sla_policy[:name]}) if [:sla_detail_changes, :conditions, :escalation_rule, :escalation_hierarchy].any? { |k| changes[k].present? }
      sla_detail_update(changes) if changes[:sla_detail_changes].present?
      get_changes(changes)
    end
  end

  def get_changes(changes)
    if changes.key?(:conditions)
      @translated_keys = get_translation_keys
      state_change = changes[:conditions]
      v2_format = cond_v2_format(state_change)
      @humanized_changes << match_type_changes(state_change.delete(:match_type)) if state_change.key?(:match_type)
      v2_format ? condition_changes_v2(state_change) : condition_changes(state_change)
      unless v2_format
        sub_condition_changes(state_change[:ticket_type]) if state_change.key?(:ticket_type)
        sub_condition_changes(state_change[:category]) if state_change.key?(:category)
      end
    end
    get_escalation_rule(changes[:escalation_rule]) if changes.key?(:escalation_rule)
    escalation_hierarchy(changes[:escalation_hierarchy]) if changes.key?(:escalation_hierarchy)
  end

  def condition_changes(state_change)
    [:department_names, :group_names, :source_names].each do |condition|
      action = (state_change.dig(condition, 0).blank? ? 'create' : 'update')
      @humanized_changes << "<div>#{t("#{action}.condition").concat(condition_value(condition, state_change))}</div>" if state_change[condition]
    end
  end

  def sub_condition_changes(condition_change)
    changes = []
    [:category, :sub_category, :item_category, :ticket_type, :service_item, :service_category].each do |change_field|
      changes << condition_value(change_field, condition_change) if condition_change.key?(change_field)
    end
    @humanized_changes << "<div>#{ t("#{@action}.condition").concat changes.join(', ')}</div>"
  end

  def get_escalation_rule(state_change)
    changes = []
    head = (escalation_head_check(state_change, :response_time_1) ? t('create.escalation_rule', {}) : t('update.escalation_rule', {}))
    changes << get_value('response_time', get_escalation_time(state_change[:response_time_1][0]), get_escalation_time(state_change[:response_time_1][1])) if state_change[:response_time_1]
    changes << get_value('escalation_rule_agent', state_change[:response_to_escalate_to_1][0], state_change[:response_to_escalate_to_1][1]) if state_change[:response_to_escalate_to_1]
    @humanized_changes << "<div>#{head.concat(changes.join(', '))}</div>" unless changes.blank?
  end

  def sla_detail_create(changes)
    changes[:sla_detail_changes].map do |priority, priority_details|
      priority = priority.to_s.to_i
      sla_detail = t('create.sla_detail_desc', {
          sla_detail_label: sla_policy_object.customised_label_for_priority,
          sla_detail_priority: sla_policy_object.get_priority_name(priority),
          escalation_email: sladetail_changes_value(priority_details.dig(:escalation_enabled, 1), :escalation_enabled) || I18n.t('plain_yes'),
          operational_hours: sladetail_changes_value(priority_details.dig(:override_bhrs, 1), :override_bhrs) || I18n.t('admin.home.index.business-hours'),
          response_time: get_sla_time(:response_time, priority_details, 1, priority),
          response_unit: get_sla_unit(:response_time_unit, priority_details, 1, priority),
          resolution_unit: get_sla_unit(:resolution_time_unit, priority_details, 1, priority),
          resolution_time: get_sla_time(:resolution_time, priority_details, 1, priority)
      })
      @humanized_changes << "<div>#{t('create.sla_detail_head').concat(sla_detail)}</div>"
    end
  end

  def sla_detail_update(changes)
    (changes[:sla_detail_changes] || {}).map do |priority, priority_changes|
      priority = priority.to_s.to_i
      time_changes(priority_changes, priority, :response_time) if priority_changes[:response_time_unit].present? || priority_changes[:response_time].present?
      time_changes(priority_changes, priority, :resolution_time) if priority_changes[:resolution_time_unit].present? || priority_changes[:resolution_time].present?
      sla_detail_changes(priority_changes, priority, :override_bhrs) if priority_changes[:override_bhrs].present?
      sla_detail_changes(priority_changes, priority, :escalation_enabled) if priority_changes[:escalation_enabled].present?
    end
  end

  def time_changes(priority_changes, priority, key)
    changes = t("update.sla_detail.#{key}", {
        sla_detail_label: sla_policy_object.customised_label_for_priority,
        sla_detail_priority: sla_policy_object.get_priority_name(priority),
        "#{key}_unit_old": get_sla_unit("#{key}_unit", priority_changes, 0, priority),
        "#{key}_old": get_sla_time(key, priority_changes, 0, priority),
        "#{key}_unit_new": get_sla_unit("#{key}_unit", priority_changes, 1, priority),
        "#{key}_new": get_sla_time(key, priority_changes, 1, priority)
    })
    @humanized_changes << "<div>#{t('update.sla_detail.head').concat(changes)}</div>"
  end

  def sla_detail_changes(priority_changes, priority, key)
    changes = t( "update.sla_detail.#{key}", {
        sla_detail_label: sla_policy_object.customised_label_for_priority,
        sla_detail_priority: sla_policy_object.get_priority_name(priority),
        "#{key}_old": sladetail_changes_value(priority_changes[key.to_sym][0], key),
        "#{key}_new": sladetail_changes_value(priority_changes[key.to_sym][1], key)
    })
    @humanized_changes << "<div>#{t('update.sla_detail.head').concat(changes)}</div>"
  end

  def get_sla_unit(type, priority_details, state_change, priority)
    sla_unit = get_unit(priority, type.to_sym, priority_details, state_change)
    sla_unit.blank? ? '-' : I18n.t(Helpdesk::SlaDetail::SLA_OPTIONS_BY_SEC[Helpdesk::SlaDetail::TIME_UNITS[sla_unit]])
  end

  def get_sla_time(type, priority_details, state_change, priority)
    sla_time = priority_details.dig(type, state_change)
    sla_time.blank? ? '-' : sla_time / Helpdesk::SlaDetail::TIME_UNITS[get_unit(priority, "#{type}_unit".to_sym, priority_details, state_change)]
  end

  def get_unit(priority, type, priority_details, state_change)
    priority_details[type].present? ? priority_details[type][state_change] : (sla_policy[:sla_details].detect { |sla_detail| return sla_detail[type] if sla_detail[:priority].eql? priority })
  end

  def condition_value(key, changes)
    old_value = (changes.dig(key, 0).is_a?(Array) ? changes.dig(key, 0).join(', ') : changes.dig(key, 0))
    new_value = (changes.dig(key, 1).is_a?(Array) ? changes.dig(key, 1).join(', ') : changes.dig(key, 1))
    if old_value.blank?
      translate_key = ([:service_category, :service_item].include?(key) ? 'create.subcondition_set' : 'create.condition_set')
      t(translate_key, {label: @translated_keys[key], condition: new_value})
    else
      t('update.sub_condition_changed', {label: @translated_keys[key], condition_old: old_value, condition_new: new_value.blank? ? I18n.t('none') : new_value})
    end
  end

  def escalation_head_check(state_change, key)
    state_change[key].present? && state_change.dig(key, 0).nil?
  end

  def get_escalation_time(value)
    value.nil? ? nil : I18n.t(Helpdesk::SlaPolicy::ESCALATION_TIME_NAMES_BY_KEY[value])
  end

  def cond_v2_format(changes)
    changes.present? && changes.is_a?(Hash) && changes.key?(:match_type)
  end

  def translated_label(key)
    return @translated_keys[key] if @translated_keys.key?(key)
    key = key.to_s
    custom_field = sla_policy_object.get_custom_field(key)
    return custom_field.label if custom_field
    nested_field = sla_policy_object.get_nested_field(key)
    return nested_field.label if nested_field
    key
  end

  def get_translation_keys
    translation = super
    translation.merge(sla_policy_object.get_translation_keys)
  end
end