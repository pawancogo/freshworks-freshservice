# frozen_string_literal: true

class ServiceBot::Slack::TicketType::ServiceRequestParams
  include ServiceBot::Slack::TicketFieldHelper
  def initialize(field:, params:)
    @field = field
    @params = params
  end

  def call
    service_request_params.merge(initial_values)
  end

  private

  def service_request_params
    case @field.dom_type
    when 'text'
      text_field_params
    when 'number', 'integer'
      number_field_params
    when 'decimal'
      decimal_field_params
    when 'paragraph', 'url'
      paragraph_field_params
    when 'checkbox'
      checkbox_field_params
    when 'dropdown', 'multi_select_dropdown'
      select_field_params
    when 'date'
      date_only_field? ? date_field_params : datetime_field_params
    when 'dropdown_blank'
      nested_field_params
    end
  end

  def initial_values
    {
      initial_value: initial_value,
      initial_option: initial_option,
      initial_date: initial_date,
      initial_time: initial_time,
      initial_checked: initial_checked?
    }
  end

  def initial_checked?
    ActiveModel::Type::Boolean.new.cast(@params.dig('field_value_map', @field.name))
  end

  def initial_value
    @params.dig('field_value_map', @field.name)
  end

  def initial_option
    return if @params.dig('field_value_map', @field.name).blank?
    {
      value: @params.dig('field_value_map', @field.name),
      id: @params.dig('field_value_map', @field.name)
    }
  end

  def initial_date
    value = @params.dig('field_value_map', @field.name)
    return if !@field.dom_type.eql?('date') || value.blank?
    Date.parse(value).strftime('%Y-%m-%d')
  end

  def initial_time
    value = @params.dig('field_value_map', @field.name)
    return if !@field.dom_type.eql?('date') || date_only_field? || value.blank?
    date_time = DateTime.parse(value)
    choice = round_to_nearest_15_minutes(date_time)
    {
      value: choice.strftime("%I:%M %p"),
      id: choice.strftime("%I:%M %p")
    }
  end

  def date_only_field?
    @field.date_only?
  end

  def block_id_json
    form_field_block_id(@field).to_json
  end

  def place_holder(field_ph)
    field_ph.present? ? trim_place_holder(field_ph) : I18n.t('answer_bot.templates.write_something')
  end

  def trim_place_holder(placeholder)
    new_placeholder = handle_special_characters(placeholder)
    (new_placeholder.length > 150) ? "#{new_placeholder[0..146]}..." : new_placeholder
  end

  def handle_special_characters(value_string)
    value_string.sub!('\"', '\\\"')
    CGI.unescapeHTML(value_string)
  end

  def field_choices(choices)
    choices.map { |choice| { id: @field.multi_select_dropdown? ? choice.id : choice.value, value: choice.value } }
  end

  def default_field_params(block_id)
    { block_id: block_id, action_id: @field.has_section? ? "FS_SERVICE_BOT_SERVICE_REQUEST_NESTED_FIELD_CHANGED_IN_#{@params[:scope]}" : @field.api_name, label: handle_special_characters(@field.label), required: @field.required }
  end

  def text_field_params
    default_field_params(@field.name).merge(placeholder: place_holder(@field.placeholder))
  end

  def number_field_params
    default_field_params(block_id_json).merge(placeholder: place_holder(@field.placeholder), validations: true)
  end

  def decimal_field_params
    default_field_params(block_id_json).merge(placeholder: place_holder(@field.placeholder), validations: true)
  end

  def paragraph_field_params
    default_field_params(@field.name)
  end

  def checkbox_field_params
    default_field_params(@field.name)
  end

  def select_field_params
    @params.merge(default_field_params(@field.name)
                    .merge(
                      {
                        placeholder: I18n.t('integrations.slack_template.field.pick_an_option'),
                        select_type: dropdown_select_type,
                        choice_data: field_choices(@field.choices),
                        dispatch_action: @field.has_section?,
                        section_fields: section_field_params
                      }))
  end

  def date_field_params
    { block_id: "#{@field.name}_date", action_id: "#{@field.api_name}_date", label: handle_special_characters(@field.label), required: @field.required }
  end

  def datetime_field_params
    { block_id: { date: "#{@field.name}_date", time: "#{@field.name}_time" }, label: handle_special_characters(@field.label), required: @field.required,
      action_id: { date: "#{@field.api_name}_date", time: "#{@field.api_name}_time" }, time_options: TIME_ARRAY }
  end

  def nested_field_params
    @params.merge({ field: nested_field, action_id: "FS_SERVICE_BOT_SERVICE_REQUEST_NESTED_FIELD_CHANGED_IN_#{@params[:scope]}", required: @field.required })
  end

  def nested_field
    { name: @field.name, label: @field.label, nested_field_choices: @field.nested_catalog_picklist_value, nested_fields: @field.nested_fields }
  end

  def section_field_params
    return if @params.dig(:state).nil? || !(@field.has_section?)
    selected_value = @params.dig(:state, @field.name) && @params.dig(:state, @field.name).values.first['selectedOption']
    @field.section_for(selected_value[:value]) if selected_value
  end

  def dropdown_select_type
    @field.multi_select_field? ? "multi_static_select" : "static_select"
  end

  def round_to_nearest_15_minutes(time)
    rounded_minutes = (time.min / 15).round * 15
    rounded_time = time.change(min: rounded_minutes)
    rounded_time
  end
end
