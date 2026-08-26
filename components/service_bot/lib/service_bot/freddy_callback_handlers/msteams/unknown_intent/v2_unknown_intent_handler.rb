# frozen_string_literal: true
# rubocop:disable Style/ClassAndModuleChildren, Cop/CopDisableFinder
class ServiceBot::FreddyCallbackHandlers::Msteams::UnknownIntent::V2UnknownIntentHandler
  include ServiceBot::Message::Scope

  HANDLER = {
    DM: ServiceBot::FreddyCallbackHandlers::Msteams::UnknownIntent::V2UnknownIntentHandler::Dm,
    GROUP: ServiceBot::FreddyCallbackHandlers::Msteams::UnknownIntent::V2UnknownIntentHandler::Group
  }.with_indifferent_access

  def initialize(params:)
    @params = params
  end

  def call
    HANDLER[scope].new(params: @params).call
  end
end
