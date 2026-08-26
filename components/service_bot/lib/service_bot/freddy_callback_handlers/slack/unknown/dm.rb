# frozen_string_literal: true

class ServiceBot::FreddyCallbackHandlers::Slack::Unknown::Dm
  include ServiceBot::FreddyCallbackHandlers::Unknown::CommonMethods
  include ServiceBot::FreddyCallbackHandlers::Unknown::AgentHandoverHandler
  UNKNOWN_INTENT_HANDLER = {
    service_items: ServiceBot::FreddyCallbackHandlers::Slack::Unknown::Dm::NoServiceItems,
    solution_articles: ServiceBot::FreddyCallbackHandlers::Slack::Unknown::Dm::NoSolutionArticles,
    hybrid: ServiceBot::FreddyCallbackHandlers::Slack::Unknown::Dm::NoHybridResults
  }.with_indifferent_access
  UNKNOWN_INTENT_HANDLER.default = ServiceBot::FreddyCallbackHandlers::Slack::Unknown::Dm::Default

  def initialize(params:)
    @params = params
  end

  def call
    return if status.in?(%w[NO_CONVERSATION_FOUND DEACTIVATED_CONVERSATION])
    return if handle_agent_handover('dm', @params)

    if Account.current.virtual_agent_with_esm?
      UNKNOWN_INTENT_HANDLER[intent_type].new(params: @params).call
    else
      post_lower_plan_error
    end
  end

  private

  def post_lower_plan_error
    ServiceBot::Actions::PostMessage.new(payload: lower_plan_error_payload).call
  end

  def lower_plan_error_payload
    ServiceBot::Actions::MessagePayloadFactory.new(
      context: @params[:channel_context],
      template: :lower_plan_error
    ).dm_payload
  end

  def intent_type
    intent.eql?('unknown') ? nlu_intent : intent
  end

  def nlu_intent
    @params[:responses].first[:nlu_intent]
  end

  def intent
    @params[:responses].first[:intent_type]
  end

  def status
    @params[:responses].first.dig(:intent_meta, :status)
  end
end
