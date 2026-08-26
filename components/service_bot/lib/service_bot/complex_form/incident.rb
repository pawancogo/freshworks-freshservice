# frozen_string_literal: true

class ServiceBot::ComplexForm::Incident
  include ServiceBot::ComplexForm::IncidentSectionFieldsHelper
  REDIS_TEMPLATE_KEYS = [:complex_incident_form, :complex_portal_incident_form, :slack_complex_incident_form, :slack_complex_portal_incident_form]
  SLACK_SUPPORTED_FIELDS = %w(default_subject default_requester default_ticket_type
        default_status default_priority default_group default_agent default_source
        default_description default_urgency default_impact default_department
        default_category custom_text custom_paragraph custom_checkbox custom_number
        custom_date custom_decimal custom_dropdown nested_field custom_multi_select_dropdown)

  CHANNEL_COMPLEX_FORM = {
    msteams: {
      app_name: :msteams,
      dropdown_choices_limit: 100,
      field_size_limit: 20,
      dropdown_fields: %w(
        custom_dropdown default_status default_agent default_priority
        default_group default_urgency default_impact default_department
      ),
      requester_key: :complex_portal_incident_form,
      agent_key: :complex_incident_form,
      supported_fields: -> { %w(default_subject default_requester default_ticket_type
        default_status default_priority default_group default_agent default_source
        default_description default_urgency default_impact default_department
        custom_text custom_paragraph custom_checkbox custom_number custom_date
        custom_decimal custom_dropdown) },
      supported_logic: -> (field) { !field.has_section? }
    },
    slack: {
      app_name: :service_bot_slack,
      dropdown_choices_limit: 100,
      field_size_limit: 20,
      dropdown_fields: %w(
        custom_dropdown default_status default_agent default_priority
        default_group default_urgency default_impact default_department default_category
        nested_field custom_multi_select_dropdown
      ),
      requester_key: :slack_complex_portal_incident_form,
      agent_key: :slack_complex_incident_form,
      supported_fields: -> { SLACK_SUPPORTED_FIELDS },
      supported_logic: -> (_) { true }
    }
  }.deep_freeze

  def initialize(params:)
    @channel = params[:channel]
    @slack_workspace_id = params[:workspace_id]
    @msteams_tenant_id = params[:tenant_id]
    @account = Account.current
  end

  def complex?
    if BaseRedis.key_exists?(complex_form_key)
      BaseRedis.get_key(complex_form_key).try(:to_bool) || business_rules_supported?
    else
      BaseRedis.set_key_and_expiry(complex_form_key, complex_form?, 24.hours.to_i)
      complex_form?
    end
  end

  def clear_cache
    REDIS_TEMPLATE_KEYS.each { |key| BaseRedis.remove_key(Redis::RedisKeys.key(key, @account.id)) }
    REDIS_TEMPLATE_KEYS.each { |key| BaseRedis.remove_key(Redis::RedisKeys.multi_key(key, @account.id, Workspace.current.try(:display_id))) }
  end

  private

  def requester?
    User.current.customer?
  end

  def complex_form_key
    @_complex_form_key ||= Redis::RedisKeys.multi_key(CHANNEL_COMPLEX_FORM[@channel][key_type], @account.id, Workspace.current.try(:display_id))
  end

  def key_type
    requester? ? :requester_key : :agent_key
  end

  def complex_form?
    return @_complex_form if defined?(@_complex_form)
    @_complex_form = (business_rules_supported? || fields_limit_exceeded? || complex_fields_present?)
  end

  def business_rules_supported?
    VirtualAgent::App.new(name: CHANNEL_COMPLEX_FORM[@channel][:app_name], workspace_id: @slack_workspace_id, tenant_id: @msteams_tenant_id).mandate_business_rules? && @account.business_rules_enabled? && @account.business_rules.ticket_rules_count > 0
  end

  def fields_limit_exceeded?
    esm_enabled_total_fields_size > CHANNEL_COMPLEX_FORM[@channel][:field_size_limit]
  end

  def incident_fields
    @_incident_fields ||= ServiceBot::IncidentFields.new(requester_scope: requester?, channel: @channel).call
  end

  def esm_enabled_total_fields_size
    incident_fields.size + section_fields_size + nested_field_size + workspace_field_size
  end

  def complex_fields_present?
    incident_fields.any? { |field| complex_field?(field) || (field.has_section? ? section_complex_fields_present?(field) : dropdown_limit_exceeded?(field) ) }
  end

  def complex_field?(field)
    !(CHANNEL_COMPLEX_FORM[@channel][:supported_fields].call.include?(field.field_type) &&
      CHANNEL_COMPLEX_FORM[@channel][:supported_logic].call(field))
  end

  def dropdown_limit_exceeded?(field)
    return unless like_dropdown_field?(field)
    field.choices.count > CHANNEL_COMPLEX_FORM[@channel][:dropdown_choices_limit] || any_level_choices_count_exceeds_limit?(field)
  end

  def like_dropdown_field?(field)
    field.field_type.in?(CHANNEL_COMPLEX_FORM[@channel][:dropdown_fields])
  end

  def any_level_choices_count_exceeds_limit?(field)
    return unless field.like_nested_field?
    picklist_values = field.category_field? ? @account.category_picklist_values : field.picklist_values
    picklist_values.includes(sub_picklist_values: :sub_picklist_values).any? do |level1|
      nested_choices_exceeds_limit?(level1) || level1.sub_picklist_values.any? { |level2| nested_choices_exceeds_limit?(level2) }
    end
  end

  def nested_choices_exceeds_limit?(level)
    level.sub_picklist_values.count > CHANNEL_COMPLEX_FORM[@channel][:dropdown_choices_limit]
  end

  def workspace_field_size
    Workspace.multi_workspace_mode? ? 1 : 0
  end

  def nested_field_size
    nested_fields = incident_fields.select { |field| field.field_type.in?(%w(nested_field default_category)) && !field.section_field? }
    nested_fields.sum { |nested_field| nested_field.nested_ticket_fields.size }
  end

  def section_complex_fields_present?(field)
    section_fields_dropdown_limit_exceeded?(field) || section_fields_complex_field_present?(field)
  end
end
