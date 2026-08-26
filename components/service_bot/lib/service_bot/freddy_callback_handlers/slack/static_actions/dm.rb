# frozen_string_literal: true

class ServiceBot::FreddyCallbackHandlers::Slack::StaticActions::Dm
  include ServiceBot::FreddyCallbackHandlers::Slack::StaticActions::Payload
  def initialize(params:)
    @params = params
  end

  def call
    post_message
  end

  private

  def message_payload
    message.dm_payload
  end
end
