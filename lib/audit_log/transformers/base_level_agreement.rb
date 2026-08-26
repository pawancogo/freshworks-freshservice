# frozen_string_literal: true
module AuditLog::Transformers::BaseLevelAgreement
  def name_desc_changes(changes)
    @humanized_changes << get_value(:name, changes.dig(:name, 0), changes.dig(:name, 1)) if changes[:name].present?
    @humanized_changes << get_value(:description, changes.dig(:description, 0), changes.dig(:description, 1)) if changes.dig(:description, 0).present? || changes.dig(:description, 1).present?
  end

  def get_value(key, old_val, new_val)
    old_val = (old_val.is_a?(Array) ? old_val.join(', ') : old_val)
    new_val = (new_val.is_a?(Array) ? new_val.join(', ') : new_val)
    if old_val.blank?
      t("create.#{key}", {"#{key}": new_val})
    else
      t("update.#{key}", {"old_#{key}": old_val, "new_#{key}": new_val.presence || I18n.t('none')})
    end
  end

  def sladetail_changes_value(change, key)
    if key.eql? :override_bhrs
      change ? I18n.t('sla_policy.calendar_time') : I18n.t('admin.home.index.business-hours') unless change.nil?
    else
      change ? I18n.t('plain_yes') : I18n.t('plain_no') unless change.nil?
    end
  end
  alias_method :ola_detail_change_value, :sladetail_changes_value

  def match_type_changes(match_type, ticket_type_field = false)
    match_type = match_type.is_a?(Array) ? match_type[1] : match_type
    return if match_type.blank?
    label = ticket_type_field ? :ticket_type_match : :match
    match_type = (match_type.to_sym == :all) ? I18n.t('js_translations.filter_component.placeholders.condition_all') : I18n.t('js_translations.filter_component.placeholders.condition_any')
    t("create.#{label}", {match: match_type})
  end

  def condition_changes_v2(state_change)
    state_change.each do |key, values|
      values.each do |value|
        set_evaluate_on_entity(value)
        @humanized_changes << "<div>#{condition_value_v2(key, value[:operator], value[:value])}</div>" if value[:operator].present?
        subcondition_changes(value[:subcondition]) if key.to_sym == :ticket_type && value[:subcondition].present?
      end
    end
  end

  def subcondition_changes(condition_change)
    changes = []
    changes << match_type_changes(condition_change.delete(:match_type), true) if condition_change.key?(:match_type)
    condition_change.each do |key, values|
      values.each do |value|
        changes << condition_value_v2(key, value[:operator], value[:value])
      end
    end
    return @humanized_changes if changes.blank?
    @humanized_changes << "<div>#{ t("create.subcondition_set", {label: translated_label(:ticket_type), condition: ''})} #{ t("#{@action}.condition").concat(changes.join(', '))}</div>"
  end

  def condition_value_v2(key, operator, value)
    old_operator = Va::Constants.operator_list[operator[0]&.to_sym]&.downcase
    new_operator = Va::Constants.operator_list[operator[1]&.to_sym]&.downcase
    old_value = translate_default_field_values(value[0], key, @evaluate_on.to_sym) if value.present? && value[0].present?
    new_value = translate_default_field_values(value[1], key, @evaluate_on.to_sym) if value.present? && value[1].present?
    traslated_value(old_operator, new_operator, key, old_value, new_value)
  end

  def traslated_value(old_operator, new_operator, key, old_value, new_value)
    trans_value = []
    if old_operator.present?
      if old_value.present?
        trans_value << t('update.deleted').concat(t('create.new_condition_set', {label: translated_label(key), operator: old_operator, condition: old_value}))
      else
        trans_value << t('update.deleted').concat(t('create.condition_with_no_value', {label: translated_label(key), operator: old_operator}))
      end
    end
    if new_operator.present?
      if new_value.present?
        trans_value << t('create.added').concat(t('create.new_condition_set', {label: translated_label(key), operator: new_operator, condition: new_value}))
      else
        trans_value << t('create.added').concat(t('create.condition_with_no_value', {label: translated_label(key), operator: new_operator}))
      end
    end
    trans_value.to_sentence
  end

  def escalation_hierarchy(state_change)
    escalation_changes = {}
    (state_change.sort || {}).map do |escalation, escalation_change|
      name = escalation.to_s
      if name.include?('resolution_time') || name.include?('resolution_to_escalate_to')
        level = name[-1]
        state = escalation_change[0] ? @action : 'create'
        get_escalation_changes(escalation_changes, escalation_change, level, state, name)
      end
    end
    hierarchy_changes(state_change, escalation_changes)
  end

  def get_escalation_changes(escalation_changes, escalation_change, level, state, name)
    escalation_changes[level] = t("#{state}.escalation_level", {level: level}) if escalation_changes[level].blank?
    escalation_changes[level].concat get_value('resolution_time', get_escalation_time(escalation_change[0]), get_escalation_time(escalation_change[1])) if name.include? 'resolution_time'
    escalation_changes[level].concat get_value('escalation_agent', escalation_change[0], escalation_change[1]) if name.include? 'resolution_to_escalate_to'
  end

  def get_escalation_time(value)
    value.nil? ? nil : I18n.t(Helpdesk::SlaPolicy::ESCALATION_TIME_NAMES_BY_KEY[value])
  end

  def hierarchy_changes(state_change, escalation_changes)
    head = (escalation_head_check(state_change, 'resolution_time_1') ? t('create.escalation_hierarchy') : t('update.escalation_hierarchy'))
    escalation_changes.values.sort.each_with_index do |changes, index|
      (index == 0) ? @humanized_changes << "<div>#{head.concat(changes)}</div>" : @humanized_changes << "<div>#{changes}</div>"
    end
  end

  def escalation_head_check(state_change, key)
    state_change[key.to_sym].present? && state_change.dig(key.to_sym, 0).nil?
  end

  def set_evaluate_on_entity(value)
    @evaluate_on = (value.is_a?(Hash) && value[:evaluate_on].presence) ? value[:evaluate_on] : :ticket
  end

  def get_translation_keys
    translation = {}
    dep_trans_name = (Account.current.msp_enabled? ? I18n.t('js_translations.company') : I18n.t('js_translations.department'))
    translation[:department_names] = dep_trans_name
    translation[:department_ids] = dep_trans_name
    translation[:department_id] = dep_trans_name
    group_trans_name = I18n.t('js_translations.default_field_labels.Group')
    translation[:group_names], translation[:group_id] = group_trans_name, group_trans_name
    translation[:requester_id] = I18n.t('ticket_fields.form_fields.requester')
    translation[:source_names] = I18n.t('js_translations.default_field_labels.Source')
    translation[:category] = I18n.t('ticket_fields.fields.category')
    translation[:sub_category] = I18n.t('ticket_fields.fields.sub_category')
    translation[:item_category] = I18n.t('ticket_fields.fields.item_category')
    translation[:ticket_type] = I18n.t('helpdesk.time_sheets.ticket_type')
    translation[:service_item] = I18n.t('portal.search.filters.catalog_items')
    translation[:service_category] = I18n.t('catalog.category.add_category')
    translation[:responder_id] = I18n.t('module_names.Agent')
    translation[:requested_parent_catalog_item] = I18n.t('catalog.list.item')
    translation[:requested_parent_catalog_category] = I18n.t('catalog.list.service_category')
    [:urgency, :impact, :source, :priority].each { |key| translation[key] = I18n.t("ticket_fields.form_fields.#{key}") }
    [:risk, :change_type, :change_window].each { |key| translation[key] = I18n.t("change_fields.fields.#{key}") }
    [:title, :notify_before, :due_date].each { |key| translation[key] = I18n.t("itil.task.#{key}") }
    translation[:description] = I18n.t('itil.task.note')
    translation[:change_window_id] = I18n.t("change_fields.fields.change_window")
    translation[:owner_id] = I18n.t('itil.task.assign_to')
    translation[:release_type] = I18n.t("release_fields.fields.release_type")
    translation[:approval_status] = I18n.t('js_translations.business_rules.fields.approval_status')
    translation[:planned_end_date] = I18n.t('filter_options.planned_end_date')
    translation[:planned_start_date] = I18n.t('filter_options.planned_start_date')
    translation
  end

  def translate_default_field_values(value, key, mod)
    value.is_a?(Array) ? value.map { |val| tpcr_default_field_value(key, mod, val ) }.to_sentence : tpcr_default_field_value(key, mod, value )
  end

  def tpcr_default_field_value(key, mod, value)
    value
  end
end
