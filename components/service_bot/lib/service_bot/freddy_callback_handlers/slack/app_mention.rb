# frozen_string_literal: true

class ServiceBot::FreddyCallbackHandlers::Slack::AppMention
  include ServiceBot::FreddyCallbackHandlers::AttachmentSummaryHandler
  INTENT_HANDLER = {
    solution_articles: ServiceBot::FreddyCallbackHandlers::Slack::SolutionArticlesIntent,
    service_items: ServiceBot::FreddyCallbackHandlers::Slack::ServiceItemsIntent,
    static_actions: ServiceBot::FreddyCallbackHandlers::Slack::StaticActionsIntent,
    hybrid: ServiceBot::FreddyCallbackHandlers::Slack::HybridIntent,
    smalltalk: ServiceBot::FreddyCallbackHandlers::Slack::SmalltalkIntent,
    loading: ServiceBot::FreddyCallbackHandlers::Slack::LoadingIntent,
    service_request_multiturn: ServiceBot::FreddyCallbackHandlers::Slack::ServiceRequestMultiturn,
    create_service_request: ServiceBot::FreddyCallbackHandlers::Slack::CreateServiceRequestIntent,
    create_service_request_edited: ServiceBot::FreddyCallbackHandlers::Slack::CreateServiceRequestIntent,
    create_service_request_partial_form: ServiceBot::FreddyCallbackHandlers::Slack::SrPartialFormFill,
    create_service_request_complex_form: ServiceBot::FreddyCallbackHandlers::Slack::SrPartialFormFill,
    review_service_request: ServiceBot::FreddyCallbackHandlers::Slack::SrReview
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

  def freddy_response
    @params[:responses][0]
  end

  def intent_type
    @_intent_type ||= freddy_response[:intent_type]
  end

  def track_metrics
    VirtualAgent::Metrics.new(type: intent_type, params: @params).call
  end

  def auto_ticket_actions
    return unless Account.current.mee_slack_auto_ticket_creation?
    ServiceBot::Services::GroupThreadTicketCreator.new(params: @params).call
    ServiceBot::Services::AutoTicketReplyCreator.new(params: @params).call
  end
end
