# frozen_string_literal: true

class ServiceBot::Slack::TicketType::IncidentTicketParams
  include ServiceBot::Slack::TicketFieldHelper

  def initialize(field:, params:)
    @field = field
    @params = params
    @ticket = params[:ticket]
  end

  def call
    ticket_params
  end

  private

  # rubocop:disable Metrics/CyclomaticComplexity
  def ticket_params
    case @field.field_type
    when 'custom_checkbox'
      checkbox_field_params
    when 'default_requester'
      requester_field_params
    when 'default_description'
      description_field_params
    when 'custom_paragraph'
      custom_paragraph_params
    when 'default_subject'
      subject_field_params
    when 'custom_text'
      text_field_params
    when 'default_number', 'custom_number', 'custom_decimal'
      number_params
    when 'default_source', 'default_ticket_type', 'custom_dropdown'
      dropdown_field_params
    when 'default_status', 'default_priority', 'default_urgency', 'default_impact'
      default_choice_params
    when 'custom_date'
      date_field_params
    when 'default_department'
      department_field_params
    when 'default_category', 'nested_field'
      nested_field_params
    when 'default_workspace'
      default_workspace_dropdown_field_params
    when 'custom_multi_select_dropdown'
      multi_select_dropdown_field_params
    end
  end

  def default_field_params(action_id)
    { block_id: @field.name, action_id: action_id, label: @field.user_label, required: true }
  end

  def default_text_field_params
    default_field_params('plain_text_input-action')
  end

  def checkbox_field_params
    default_field_params('checkboxes-action')
  end

  def requester_field_params
    default_text_field_params.merge(initial_value: @params[:email_id])
  end

  def description_field_params
    { block_id: @field.name, action_id: 'plain_text_input-action', label: @field.user_label, required: required_field?, initial_value: @params["conversation_summary"], is_conversation: @params[:is_conversation] }
  end

  def required_field?
    User.current.customer? ? @field.required_in_portal : @field.required
  end

  def custom_paragraph_params
    default_text_field_params
  end

  def text_field_params
    default_text_field_params
  end

  def subject_field_params
    { block_id: @field.name, action_id: 'plain_text_input-action', label: @field.user_label, required: required_field?, initial_value: @params["subject"] }
  end

  def number_params
    { block_id: { "block_id": @field.name, "vl": field_type_validations(@field) }.to_json, action_id: 'plain_text_input-action', label: @field.user_label, validations: true, required: true }
  end

  def dropdown_field_params
    @params.merge({ block_id: @field.name, label: @field.user_label, choice_data: @field.api_choices(apply_user_scope: true),
                    select_type: 'static_select', required: true }).merge(section_fields: section_field_params).merge(dropdown_select_params)
  end

  def dropdown_select_params
    (@field.field_options && @field.field_options['section_present']) ? { field_type: 'section_select_field-action', action_id: "FS_SERVICE_BOT_TICKET_NESTED_FIELD_CHANGED_IN_#{@params[:scope]}", dynamic_dispatch: true } : { field_type: 'static_select-action', action_id: 'static_select-action', dynamic_dispatch: false }
  end

  def default_choice_params
    dropdown_field_params.merge(initial_option: initial_option)
  end

  def initial_option
    @ticket ? ticket_initial_option : default_initial_option
  end

  def ticket_initial_option
    @field.api_choices(apply_user_scope: true).find { |choice| choice[:id] == choice_id }
  end

  def choice_id
    @field.is_default_field? ? @ticket.send(@field.field_name) : @ticket.custom_field_value(@field.name)
  end

  def default_initial_option
    @field.api_choices(apply_user_scope: true).first
  end

  def date_field_params
    { block_id: { date: "#{@field.name}_date", time: "#{@field.name}_time" }, action_id: { date: 'datepicker-action', time: 'static_select-action' }, label: @field.user_label, time_options: TIME_ARRAY, required: true, time: @field.date_only? }
  end

  def department_field_params
    default_field_params('static_select-action')
  end

  def nested_field_params
    @params.merge({ field: nested_field, action_id: "FS_SERVICE_BOT_TICKET_NESTED_FIELD_CHANGED_IN_#{@params[:scope]}", required: required_field? })
  end

  def nested_field
    { name: @field.name, label: @field.user_label, nested_field_choices: @field.api_nested_choice_values, nested_fields: @field.nested_ticket_fields }
  end

  def section_field_params
    ServiceBot::Slack::TicketType::IncidentSectionFieldsParams.new(params: @params, field: @field).call
  end

  def default_workspace_dropdown_field_params
    action_id = (@params[:action_id] == "create_ticket_servicebot") ? "FS_SERVICE_BOT_SHORTCUT_TICKET_WORKSPACE_FIELD_CHANGED_IN_#{@params[:scope]}" : "FS_SERVICE_BOT_TICKET_WORKSPACE_FIELD_CHANGED_IN_#{@params[:scope]}"
    dropdown_field_params.merge(action_id: action_id, required: workspace_required?, dispatch_action: true, choice_data: workspace_choices)
  end

  def workspace_required?
    WorkspaceStrategies::Helpers::ServiceBot.fetch('workspace_id_mandatory?')
  end

  def multi_select_dropdown_field_params
    { block_id: @field.name, label: @field.user_label, choice_data: @field.api_choices(apply_user_scope: true), select_type: 'multi_static_select', required: true, field_type: 'multi_static_select-action' }
  end

  def workspace_choices
    WorkspaceBlueprint.render_as_hash(Workspace.get_workspaces([], false, WorkspaceStrategies::Helpers::ServiceBot.fetch('show_only_active?')), view: :choices)
  end
end
