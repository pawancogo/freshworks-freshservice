# frozen_string_literal: true

class ServiceBot::FreddyCallbackHandlers::Slack::MessageReceived
  include ServiceBot::FreddyCallbackHandlers::AttachmentSummaryHandler
  include ServiceBot::Message::Scope
  INTENT_HANDLER = {
    solution_articles: ServiceBot::FreddyCallbackHandlers::Slack::SolutionArticlesIntent,
    service_items: ServiceBot::FreddyCallbackHandlers::Slack::ServiceItemsIntent,
    static_actions: ServiceBot::FreddyCallbackHandlers::Slack::StaticActionsIntent,
    unknown: ServiceBot::FreddyCallbackHandlers::Slack::UnknownIntent,
    smalltalk: ServiceBot::FreddyCallbackHandlers::Slack::SmalltalkIntent,
    hybrid: ServiceBot::FreddyCallbackHandlers::Slack::HybridIntent,
    loading: ServiceBot::FreddyCallbackHandlers::Slack::LoadingIntent,
    service_request_multiturn: ServiceBot::FreddyCallbackHandlers::Slack::ServiceRequestMultiturn,
    create_service_request: ServiceBot::FreddyCallbackHandlers::Slack::CreateServiceRequestIntent,
    create_service_request_edited: ServiceBot::FreddyCallbackHandlers::Slack::CreateServiceRequestIntent,
    create_service_request_partial_form: ServiceBot::FreddyCallbackHandlers::Slack::SrPartialFormFill,
    create_service_request_complex_form: ServiceBot::FreddyCallbackHandlers::Slack::SrPartialFormFill,
    review_service_request: ServiceBot::FreddyCallbackHandlers::Slack::SrReview,
    solution_articles_multiturn: ServiceBot::FreddyCallbackHandlers::Slack::SolutionArticlesMultiturn
  }.with_indifferent_access
  INTENT_HANDLER.default = ServiceBot::FreddyCallbackHandlers::Slack::UnknownIntent

  def initialize(params:)
    @params = params
  end

  def call
    track_metrics
    handle_attachment_processing_status if Account.current.mee_multi_modal_support?
    auto_ticket_actions
    INTENT_HANDLER[intent_type].new(params: @params).call
  end

  private

  def intent_type
    freddy_response[:intent_type]
  end

  def freddy_response
    @params[:responses][0]
  end

  def intent_options
    intent_type.eql?('static_actions') ? { intent_action: intent_action } : {}
  end

  def intent_action
    freddy_response.dig(:intent_meta, :action)
  end

  def track_metrics
    VirtualAgent::Metrics.new(type: intent_type, params: @params).call
  end

  def auto_ticket_actions
    return unless Account.current.mee_slack_auto_ticket_creation? && group_scope?
    ServiceBot::Services::AutoTicketReplyCreator.new(params: @params).call
    ServiceBot::Services::GroupThreadTicketCreator.new(params: @params).call
  end
end
