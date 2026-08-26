# frozen_string_literal: true

class ServiceBot::FreddyCallbackHandlers::Slack::Smalltalk::Group
  include ServiceBot::Message::Slack::AutoTicketCreationMethods
  include ServiceBot::Message::Slack::StreamingMessageHandler
  def initialize(params:)
    @params = params
  end

  def call
    post_smalltalk if post_smalltalk?
    sync_response_to_ticket(bot: true, reply: message)
  end

  private

  def post_smalltalk
    if Account.current.slack_group_streaming?
      post_or_update_message(smalltalk_payload)
    else
      ServiceBot::Actions::PostMessage.new(payload: smalltalk_payload).call
    end
  end

  def smalltalk_payload
    ServiceBot::Actions::MessagePayloadFactory.new(
      context:  Account.current.slack_group_streaming? ? channel_context : @params[:channel_context],
      template: :simple_message,
      template_params: { message: channel_message }
    ).channel_payload
  end

  def message
    @params[:responses].first[:message_text]
  end

  def channel_message
    "#{message}\n #{ I18n.t('integrations.slack_template.type_your_query')}"
  end

  # drop other events like 'message_received' to avoid spamming slack channels
  def post_smalltalk?
    return true if Account.current.mee_slack_group_streaming? || va_auto_incident_creation_enabled?
    'app_mention'.eql?(@params[:channel_context][:event_type])
  end
end
