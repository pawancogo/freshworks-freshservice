# frozen_string_literal: true
class AuditLog::Transformers::OlaPolicy < AuditLog::Transformers::Base
  include AuditLog::Transformers::BaseLevelAgreement
  include AuditLog::Transformers::TpcrDefaultFieldValueTransformer
  attr_accessor :humanized_changes
  def initialize(entry, options = {})
    super(entry, options)
    @action = @entry.dig(:content, :properties, :deleted) ? :delete : @entry[:action]
    @humanized_changes = []
  end

  def transform_description
    @ola_policy = @entry[:content][:properties] || {}
    humanize_state_changes(@entry[:content][:changes])
  end

  private

  def t(key, options = {})
    options[:default] = I18n.t("audit_log.sla_policy.#{key}", **options)
    I18n.t("audit_log.ola_policy.#{key}", **options)
  end

  def object_type(content)
    'ola_policy'.freeze
  end

  def object_name(properties)
    @entry.dig(:content, :properties, :deleted) ? @entry.dig(:content, :changes, :name)[0] : super
  end

  def humanize_state_changes(changes)
    case @action.to_sym
    when :create
      name_desc_changes(changes)
      ola_detail_create(changes)
      get_other_changes(changes)
    when :update
      name_desc_changes(changes)
      update_changes(changes)
    when :delete
      @humanized_changes << t('delete.deleted_olapolicy', {ola_policy_name: changes[:name][0]})
    end
    @humanized_changes.compact
  end

  def ola_detail_create(changes)
    ola_detail = t('create.ola_detail_head', {
      resolution_time: get_ola_time(changes.dig(:ola_detail_changes, :resolution_time, 1), changes.dig(:ola_detail_changes, :resolution_time_unit, 1)),
      resolution_time_unit: ola_resolution_time_unit(changes.dig(:ola_detail_changes, :resolution_time_unit, 1)),
      override_bhrs: ola_detail_change_value(changes.dig(:ola_detail_changes, :override_bhrs, 1), :override_bhrs) || I18n.t('admin.home.index.business-hours')
    })
    @humanized_changes << "<div>#{ola_detail}</div>"
  end

  def get_ola_time(resolution_time, resolution_time_unit)
    (resolution_time && resolution_time_unit) ? resolution_time / Helpdesk::SlaDetail::TIME_UNITS[resolution_time_unit] : '-'
  end

  def ola_resolution_time_unit(resolution_time_unit)
    resolution_time_unit ? I18n.t(Helpdesk::SlaDetail::SLA_OPTIONS_BY_SEC[Helpdesk::SlaDetail::TIME_UNITS[resolution_time_unit]]) : '-'
  end

  def get_other_changes(changes)
    if changes.key?(:conditions)
      @translated_keys = get_translation_keys
      @humanized_changes << match_type_changes(changes[:conditions].delete(:match_type)) if changes[:conditions].key?(:match_type)
      parent_entity_conditions = {}
      task_conditions = {}
      separate_task_and_parent_changes(changes[:conditions], parent_entity_conditions, task_conditions)
      construct_parent_entity_conditions(parent_entity_conditions) if parent_entity_conditions.presence
      if task_conditions.presence
        @humanized_changes << I18n.t('audit_log.ola_policy.task_conditions_msg')
        condition_changes_v2(task_conditions)
      end
    end
    escalation_hierarchy(changes[:escalation_hierarchy]) if changes.key?(:escalation_hierarchy)
  end

  def separate_task_and_parent_changes(policy_conditions, parent_entity_conditions, task_conditions)
    policy_conditions.each do |key, conditions|
      if key.eql?(:ticket_type)
        parent_entity_conditions[key] = conditions
        next
      end
      conditions.each do |condition|
        if condition[:evaluate_on].exclude?('task_form')
          parent_entity_conditions[key] ||= []
          parent_entity_conditions[key] << condition
        else
          task_conditions[key] ||= []
          task_conditions[key] << condition
        end
      end
    end
  end

  def construct_parent_entity_conditions(parent_entity_conditions)
    parent_entity_name = parent_entity_conditions.key?(:ticket_type) ? :ticket : parent_entity_conditions.values.first.first[:evaluate_on]
    @humanized_changes << I18n.t('audit_log.ola_policy.parent_entity_conditions_msg', parent_entity: I18n.t("breadcrumb.#{parent_entity_name}_singular"))
    condition_changes_v2(parent_entity_conditions)
  end

  def update_changes(changes)
    @humanized_changes << (changes[:active][1] ? t('update.enabled_olapolicy') : t('update.disabled_olapolicy')) if changes[:active].present?
    @humanized_changes << get_value(:position, changes.dig(:position, 0), changes.dig(:position, 1)) if changes.dig(:position, 0) && changes.dig(:position, 1)
    @humanized_changes << t('update.title', {name: @ola_policy[:name]}) if ([:ola_detail_changes, :conditions, :escalation_hierarchy] & changes.keys).any?
    ola_detail_update(changes[:ola_detail_changes]) if changes[:ola_detail_changes].present?
    get_other_changes(changes)
  end

  def ola_detail_update(ola_detail_changes)
    ola_detail_changes.keys.map(&:to_sym) & [:override_bhrs].each do |key|
      performed_changes = t("update.ola_detail.#{key}", {
      "#{key}_old": ola_detail_change_value(ola_detail_changes[key][0], key),
      "#{key}_new": ola_detail_change_value(ola_detail_changes[key][1], key),
    })
      @humanized_changes << "<div>#{t('update.ola_detail.head').concat(performed_changes)}</div>"
    end
    return unless ola_detail_changes[:resolution_time_unit]
    resolution_changes = t("update.ola_detail.resolution_time", {
      resolution_time_unit_old: ola_resolution_time_unit(ola_detail_changes.dig(:resolution_time_unit, 0)),
      resolution_time_unit_new: ola_resolution_time_unit(ola_detail_changes.dig(:resolution_time_unit, 1)),
      resolution_time_old: get_ola_time(ola_detail_changes.dig(:resolution_time, 0), ola_detail_changes.dig(:resolution_time_unit, 0)),
      resolution_time_new: get_ola_time(ola_detail_changes.dig(:resolution_time, 1), ola_detail_changes.dig(:resolution_time_unit, 1))
    })
    @humanized_changes << "<div>#{t('update.ola_detail.head').concat(resolution_changes)}</div>"
  end

  # For Ola policy custom field labels are passed in central payload, only for default fields translation applied
  def translated_label(key)
    @translated_keys = get_translation_keys
    @translated_keys.key?(key) ? @translated_keys[key] : key
  end
end
