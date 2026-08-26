# frozen_string_literal: true
class ServiceBot::FreddyCallbackHandlers::Slack::StaticActions::Group::RaiseTicket
  include ServiceBot::Message::Slack::StreamingMessageHandler
  def initialize(params:)
    @params = params
  end

  def call
    post_ticket_creation_message_in_channel
    post_raise_a_ticket
  end

  private

  def post_ticket_creation_message_in_channel
    if Account.current.slack_group_streaming?
      post_or_update_message(message_payload)
    else
      ServiceBot::Actions::PostMessage.new(payload: message_payload).call
    end
  end

  def message_payload
    ServiceBot::Actions::MessagePayloadFactory.new(
      context: Account.current.slack_group_streaming? ? channel_context : @params[:channel_context],
      template: :simple_message,
      template_params: { message: @params[:message] || I18n.t('answer_bot.report_incident_default') }
    ).channel_payload
  end

  def post_raise_a_ticket
    SidekiqWorker.enqueue(ServiceBot::ExperienceHandler::PostAsyncMessageWorker, params: raise_a_ticket_payload)
  end

  def raise_a_ticket_payload
    ServiceBot::Actions::MessagePayloadFactory.new(
      context: @params[:channel_context],
      template: :raise_a_ticket,
      template_params: template_params
    ).channel_ephemeral_payload
  end

  def template_params
    {
      action_id: :FS_SERVICE_BOT_RAISE_A_TICKET_IN_GROUP,
      parent_thread_id: parent_thread_id,
      group_id: @params[:channel_context][:group_id],
      channel_unique_id: @params[:channel_context][:channel_unique_id],
      trace_id: trace_id,
      query_text: (@params.dig(:query_text).presence || @params.dig(:channel_context, :markdown_text)).to_s[0..500],
      conversation_id: @params[:conversation_id] || @params.dig(:channel_context, :conversation_id)
    }
  end

  def parent_thread_id
    @params[:channel_context][:channel_thread_id] || @params[:channel_context][:channel_message_id]
  end

  def trace_id
    @params.dig(:message_id).presence || @params.dig(:channel_context, :fs_request_id)
  end
end
