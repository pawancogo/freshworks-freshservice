# frozen_string_literal: true
# rubocop:disable Style/ClassAndModuleChildren, Cop/CopDisableFinder
class ServiceBot::FreddyCallbackHandlers::Msteams::UnknownIntent::V2UnknownIntentHandler::Group
  include ServiceBot::Message::Scope
  UNKNOWN_INTENT_HANDLER = {
    service_items: ServiceBot::FreddyCallbackHandlers::Msteams::UnknownIntent::V2UnknownIntentHandler::Group::NoServiceItems,
    solution_articles: ServiceBot::FreddyCallbackHandlers::Msteams::UnknownIntent::V2UnknownIntentHandler::Group::NoSolutionArticles,
    hybrid: ServiceBot::FreddyCallbackHandlers::Msteams::UnknownIntent::V2UnknownIntentHandler::Group::NoHybridResults
  }.with_indifferent_access
  UNKNOWN_INTENT_HANDLER.default = ServiceBot::FreddyCallbackHandlers::Msteams::UnknownIntent::V2UnknownIntentHandler::Group::Default

  def initialize(params:)
    @params = params
  end

  def call
    UNKNOWN_INTENT_HANDLER[intent_type].new(params: @params, scope: scope).call
  end

  private

  def intent_type
    intent.eql?('unknown') ? nlu_intent : intent
  end

  def nlu_intent
    @params[:responses].first[:nlu_intent]
  end

  def intent
    @params[:responses].first[:intent_type]
  end
end
