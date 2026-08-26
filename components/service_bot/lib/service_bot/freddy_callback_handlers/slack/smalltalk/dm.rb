# frozen_string_literal: true

class ServiceBot::FreddyCallbackHandlers::Slack::Smalltalk::Dm
  include ServiceBot::Message::Slack::StreamingMessageHandler
  def initialize(params:)
    @params = params
  end

  def call
    if Account.current.mee_slack_streaming?
      post_or_update_message(smalltalk_payload)
    else
      post_smalltalk
    end
  end

  private

  def post_smalltalk
    ServiceBot::Actions::PostMessage.new(payload: smalltalk_payload).call
  end

  def smalltalk_payload
    ServiceBot::Actions::MessagePayloadFactory.new(
      context:  Account.current.mee_slack_streaming? ? channel_context : @params[:channel_context],
      template: :simple_message,
      template_params: { message: message }
    ).dm_payload
  end

  def message
    @params[:responses].first[:message_text]
  end
end
