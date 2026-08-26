# frozen_string_literal: true

class ServiceBot::ComplexForm::CatalogItem
  SLACK_SUPPORTED_FIELDS = %w(text paragraph checkbox number decimal date url dropdown dropdown_blank multi_select_dropdown)
  MULTITURN_APP_NAMES = {
    'MS_TEAMS' => :msteams,
    'SLACK' => :service_bot_slack,
    'SUPPORT_PORTAL' => :support_portal,
    'GCHAT' => :gchat
  }.with_indifferent_access
  MULTITURN_APP_NAMES.default = :service_bot_slack

  CHANNEL_COMPLEX_FORM = {
    msteams: {
      app_name: -> (_channel_type) { :msteams },
      mandatory_fields_only: false,
      dropdown_choices_limit: 100,
      field_size_limit: 20,
      requester_key: :va_complex_portal_sr_form,
      agent_key: :va_complex_sr_form,
      supported_fields: -> { %w(text paragraph checkbox number decimal date url dropdown) },
      section_field_supported: -> (field) { !field.has_section? }
    },
    slack: {
      app_name: -> (_channel_type) { :service_bot_slack },
      mandatory_fields_only: false,
      dropdown_choices_limit: 100,
      field_size_limit: 20,
      requester_key: :va_slack_complex_portal_sr_form,
      agent_key: :va_slack_complex_sr_form,
      supported_fields: -> { SLACK_SUPPORTED_FIELDS },
      section_field_supported: -> (_) { true }
    },
    gchat: {
      app_name: -> (_channel_type) { :gchat },
      mandatory_fields_only: false,
      dropdown_choices_limit: 100,
      field_size_limit: 20,
      requester_key: :va_slack_complex_portal_sr_form,
      agent_key: :va_slack_complex_sr_form,
      supported_fields: -> { %w(text paragraph checkbox number decimal date url dropdown) },
      section_field_supported: -> (_) { true }
    },
    multiturn: {
      app_name: -> (channel_type) {
        MULTITURN_APP_NAMES[channel_type&.upcase]
      },
      dropdown_choices_limit: 20,
      mandatory_fields_only: true,
      field_size_limit: 5,
      requester_key: :slack_multiturn_complex_sr_requester,
      agent_key: :slack_multiturn_complex_sr_agent,
      supported_fields: -> { %w(text paragraph checkbox number decimal date url dropdown) },
      section_field_supported: -> (field) { !field.has_section? }
    }
  }.with_indifferent_access

  def initialize(item: , channel:, workspace_id: nil, channel_type: nil)
    @item = item
    @channel = channel
    @slack_workspace_id = workspace_id
    @account = Account.current
    @channel_type = channel_type
  end

  def complex?
    form_complexity_from_cache || business_rules_supported?
  end

  def clear_cache
    [:va_complex_sr_form, :va_complex_portal_sr_form, :va_slack_complex_portal_sr_form, :va_slack_complex_sr_form, :slack_multiturn_complex_sr_requester, :slack_multiturn_complex_sr_agent].each do |key_id|
      key = MemcacheKeys.multi_key(key_id, @account.id, @item.id)
      MemcacheKeys.delete_from_cache(key)
    end
  end

  private

  def business_rules_supported?
    return @item.business_rules.present? if @channel_type.eql?('support_portal')
    @item.business_rules.present? && VirtualAgent::App.new(name: app_name, workspace_id: @slack_workspace_id).mandate_business_rules?
  end

  def app_name
    CHANNEL_COMPLEX_FORM[@channel][:app_name].call(@channel_type)
  end

  def form_complexity_from_cache
    MemcacheKeys.fetch(key) { check_form_complexity? }
  end

  def key
    key_id = CHANNEL_COMPLEX_FORM[@channel][key_type]
    MemcacheKeys.multi_key(key_id, @account.id, @item.id)
  end

  def key_type
    requester? ? :requester_key : :agent_key
  end

  def check_form_complexity?
    complex_item? || complex_fields_present?
  end

  def complex_item?
    @item.loaned? || @item.package? || @item.attachment_mandatory || fields_limit_exceeded?
  end

  def fields_limit_exceeded?
    place_request_total_fields > CHANNEL_COMPLEX_FORM[@channel][:field_size_limit]
  end

  def complex_fields_present?
    item_fields.any? { |field| complex_field?(field) || field.validation_enabled? || (field.has_section? ? complex_section_field?(field) : dropdown_limit_exceeded?(field) ) }
  end

  def complex_field?(field)
    !(CHANNEL_COMPLEX_FORM[@channel][:supported_fields].call.include?(field.dom_type) and CHANNEL_COMPLEX_FORM[@channel][:section_field_supported].call(field))
  end

  def requester?
    User.current.customer?
  end

  def item_fields
    @_item_fields ||= if CHANNEL_COMPLEX_FORM[@channel][:mandatory_fields_only]
      @item.mandatory_fields
    else
      @item.servicebot_fields
    end
  end

  def dropdown_limit_exceeded?(field)
    field.choices.count > CHANNEL_COMPLEX_FORM[@channel][:dropdown_choices_limit] || any_level_choices_count_exceeds_limit?(field)
  end

  def any_level_choices_count_exceeds_limit?(field)
    return unless field.dependent?
    level2 = field.fields.first
    level3 = level2.fields.first
    field.choices.any? do |field|
      nested_choices_exceeds_limit?(level2, field) || sub_picklist_values(level2, field.dependent_ids[:choice]).any?  { |field| nested_choices_exceeds_limit?(level3, field) }
    end
  end

  def nested_choices_exceeds_limit?(level, field)
    sub_picklist_values(level, field.dependent_ids[:choice]).count > CHANNEL_COMPLEX_FORM[@channel][:dropdown_choices_limit]
  end

  def sub_picklist_values(field, dep_ids)
    field ? (field.choices.select { |choice| dep_ids.include?(choice.id) }) : []
  end

  def place_request_total_fields
    item_fields.sum { |field| field_count(field) }
  end

  def field_count(field)
    field.has_section? ? section_field_count(field) + 1 : non_section_field(field)
  end

  def non_section_field(field)
    field.nested_fields ? field.nested_fields.size + 1 : 1
  end

  def section_field_count(field)
    field.choices.map { |choice| section_fields_count(field.section_for(choice.value)) }.max
  end

  def section_fields_dropdown_limit_exceeded?(section_field)
    section_field.fields.any? { |field| dropdown_limit_exceeded?(field) }
  end

  def section_fields_complex_field?(section_field)
    section_field.fields.any? { |field| complex_field?(field) }
  end

  def section_fields_count(fields)
    fields.sum { |field| field.nested_fields ? field.nested_fields.size + 1 : 1 }
  end

  def complex_section_field?(field)
    section_fields_complex_field?(field) || section_fields_dropdown_limit_exceeded?(field) || dropdown_limit_exceeded?(field)
  end
end
