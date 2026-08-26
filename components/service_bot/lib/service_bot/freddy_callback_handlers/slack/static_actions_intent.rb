# frozen_string_literal: true

class ServiceBot::FreddyCallbackHandlers::Slack::StaticActionsIntent
  include ServiceBot::Message::Scope
  def initialize(params:)
    @params = params
  end

  HANDLER = {
    DM: ServiceBot::FreddyCallbackHandlers::Slack::StaticActions::Dm,
    GROUP: ServiceBot::FreddyCallbackHandlers::Slack::StaticActions::Group
  }.with_indifferent_access

  def call
    HANDLER[scope].new(params: @params).call
  end
end
