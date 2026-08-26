# frozen_string_literal: true
class ServiceBot::ExperienceHandler::Slack::RaiseTicket::CreateTicketAction
  include ServiceBot::ExperienceHandler::Helper::IncidentSummaryStore
  include ServiceBot::ExperienceHandler::Slack::ModalStateHelper
  include ServiceBot::WorkspaceHelper
  def initialize(params:)
    @params = params
    @account = Account.current
    @user = User.current
    @channel_type = 'SLACK'
    set_current_workspace
  end

  def call
    if create_incident
      send_ticket_created_confirmation_message
      add_emoji_to_thread
      success_view
    else
      error_view
    end
  end

  private

  def create_incident
    create_incident_service.valid? && create_incident_service.execute
  end

  def errors
    format_active_model_errors(create_incident_service.all_errors)
  end

  private

  def format_active_model_errors(errors)
    return {} if errors.blank?
    Rails.logger.error("Error while ticket creation msg: #{errors.inspect}")
    errors.to_hash.transform_values { |messages| Array(messages).join(', ') }
  end

  def create_incident_service
    @_create_incident_service ||= ServiceBot::Services::RaiseIncident.new(
      payload: payload,
      channel: :slack,
      freddy_feedback: freddy_feedback)
  end

  def payload
    base_payload = transformed_params.merge(description: description_html)
    base_payload[:attachments] = fs_attachments.values if Account.current.mee_multi_modal_support?
    base_payload
  end

  def transformed_params
    @_transformed_params ||= begin
      state.each_with_object({}) do |(block_id, _value), output|
        output[parsed_block_id(block_id)] = user_input_value(block_id)
      end.with_indifferent_access
    end
  end

  def freddy_feedback
    { trace_id: private_metadata['trace_id'], is_helpful: private_metadata['is_helpful'], conversation_id: private_metadata['conversation_id'] }
  end

  def user_input_value(block_id)
    field_type = field_type(block_id)
    case field_type
    when 'plain_text_input-action'
      textbox_value(block_id)
    when 'static_select-action'
      block_id.eql?('ticket_type') ? ticket_type_value(block_id) : selected_option(block_id)
    when 'checkboxes-action'
      checkbox_value(block_id)
    when 'datepicker-action'
      datepicker_value(block_id)
    when 'section_select_field-action'
      section_choice_value(block_id)
    when 'multi_static_select-action'
      multi_dropdown_select_value(block_id)
    end
  end

  def parsed_block_id(block_id)
    JSON.parse(block_id)['block_id'] rescue block_id
  end

  def field_type(block_id)
    type = state[block_id].keys.first
    @test = JSON.parse(type)['field_type'] rescue type
  end

  def ticket
    create_incident_service.incident_ticket
  end

  def send_ticket_created_confirmation_message
    SidekiqWorker.enqueue(ticket_confirmation_async_worker, params: @params.merge(ticket_params))
  end

  def ticket_confirmation_async_worker
    ServiceBot::ExperienceHandler::Slack::TicketConfirmationMessageWorker
  end

  def ticket_params
    { ticket_url: ticket_url, ticket_id: display_id, user_email: User.current.email }
  end

  def success_view
    {
      "type": 'VIEW_UPDATE',
      "view": SlackBlockKitBuilder.new(params: {ticket_url: ticket_url, human_display_id: ticket.human_display_id}, template: 'ticket_create_modal').render
    }
  end

  def ticket_url
    ticket.support_url
  end

  def display_id
    ticket.display_id
  end

  def description_html
    base_description = "#{transformed_params[:description]}#{rendered_conversation_history}"
    private_metadata['is_conversation'] ? "#{base_description}#{channel_link}" : base_description
  end

  def channel_link
    ServiceBot::Slack::ChannelLink.new(params: @params).call
  end

  def error_view
    {
      "type": 'VIEW_UPDATE',
      "view": SlackBlockKitBuilder.new(params: { errors: errors }, template: 'ticket_create_error_modal').render
    }
  end

  def section_choice_value(block_id)
    selected_option = selected_option(block_id)
    JSON.parse(selected_option).is_a?(Hash) ? JSON.parse(selected_option)['value'] : selected_option
  end

  def multi_dropdown_select_value(block_id)
    selected_options(block_id).each_with_object([]) { |selected_option, selected_choices| selected_choices << selected_option['value'] }
  end

  def selected_options(block_id)
    state[block_id].values.first.dig('selectedOptions')
  end

  def add_emoji_to_thread
    ServiceBot::ExperienceHandler::Slack::SlackEmojiHelper.new(params: @params, emoji_name: 'admission_tickets').call
  end

  def conversation_id
    private_metadata['conversation_id']
  end

  def channel_unique_id
    private_metadata['channel_unique_id']
  end
end
