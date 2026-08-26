# frozen_string_literal: true
class ServiceBot::FreddyCallbackHandlers::Msteams::SmalltalkIntent
  include ServiceBot::Message::Scope
  def initialize(params:)
    @params = params
  end

  HANDLER = {
    DM: ServiceBot::FreddyCallbackHandlers::Msteams::SmalltalkIntent::Dm,
    GROUP: ServiceBot::FreddyCallbackHandlers::Msteams::SmalltalkIntent::Group
  }.with_indifferent_access

  def call
    HANDLER[scope].new(params: @params).call
  end
end




