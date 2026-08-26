# frozen_string_literal: true

class ServiceBot::FreddyCallbackHandlers::Slack::SmalltalkIntent
  include ServiceBot::Message::Scope
  def initialize(params:)
    @params = params
  end

  HANDLER = {
    DM: ServiceBot::FreddyCallbackHandlers::Slack::Smalltalk::Dm,
    GROUP: ServiceBot::FreddyCallbackHandlers::Slack::Smalltalk::Group
  }.with_indifferent_access

  def call
    HANDLER[scope].new(params: @params).call
  end
end
