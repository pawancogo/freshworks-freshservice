# frozen_string_literal: true
class ServiceBot::FreddyCallbackHandlers::Slack::Unknown::Group::NoServiceItems
  include ServiceBot::FreddyCallbackHandlers::Slack::Common
  include ServiceBot::Message::Slack::StreamingMessageHandler
  include ServiceBot::Message::Slack::AutoTicketCreationMethods

  def initialize(params:)
    @params = params
  end

  def call
    conv_summary_from_freddy
    generate_resolution_note
    post_cant_find_anything_in_channel
    post_feedback_controls_in_channel
  end

  private

  def post_cant_find_anything_in_channel
    if Account.current.slack_group_streaming?
      post_or_update_message(cant_find_anything_payload)
    else
      ServiceBot::Actions::PostMessage.new(payload: cant_find_anything_payload).call
    end
  end

  def post_feedback_controls_in_channel
    SidekiqWorker.enqueue(ServiceBot::ExperienceHandler::PostAsyncMessageWorker, params: feedback_controls_payload)
  end

  def cant_find_anything_payload
    (va_auto_incident_creation_enabled? && auto_ticket.present?) ? auto_incident_payload : simple_message_payload
  end

  def simple_message_payload
    ServiceBot::Actions::MessagePayloadFactory.new(
      context: Account.current.slack_group_streaming? ? channel_context : @params[:channel_context],
      template: :simple_message,
      template_params: { message: message }
    ).channel_payload
  end

  def auto_incident_payload
    ServiceBot::Actions::MessagePayloadFactory.new(
      context: Account.current.slack_group_streaming? ? channel_context : @params[:channel_context],
      template: :auto_incident_creation_feedback,
      template_params: template_common_values('GROUP').merge(
        message: I18n.t('answer_bot.slack.ticket_already_created_unknown'),
        ext_channel_id: @params[:channel_context][:ext_channel_id]
      )
    ).channel_payload
  end

  def feedback_controls_payload
    ServiceBot::Actions::MessagePayloadFactory.new(
      context: @params[:channel_context],
      template: :cant_find_anything_template,
      template_params: template_common_values('GROUP', feedback_property: 'catalog_items').merge(feedback_controls: feedback_controls, message: feedback_message)
    ).channel_ephemeral_payload
  end

  def feedback_controls
    chatgpt_enabled? ? { agent_live_handover: Account.current.mee_agent_live_handover?, hide_raise_a_ticket: auto_ticket.present? } : { search_solution_articles: @params[:channel_context][:intent_preferences][:solution_articles_enabled], search_on_portal: true }
  end

  def message
    chatgpt_enabled? ? Account.current.mee_agent_live_handover? ? I18n.t('answer_bot.templates.raise_ticket_or_live_agent') : I18n.t('answer_bot.templates.si_intent_unknown_message') : I18n.t('answer_bot.templates.no_relevant_results')
  end

  def generate_resolution_note
    ServiceBot::ExperienceHandler::Slack::GenerateResolutionNote.new(@params).call
  end
end
