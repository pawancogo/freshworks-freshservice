# frozen_string_literal: true

class ServiceBot::Freddy::Feedback
  FEEDBACK_HANDLERS = {
    solutions_read_more_clicked: ServiceBot::Freddy::Feedback::SolutionReadMoreClicked,
    click_raise_ticket: ServiceBot::Freddy::Feedback::ClickRaiseTicket,
    ticket_created: ServiceBot::Freddy::Feedback::TicketCreated,
    browse_service_catalog_clicked: ServiceBot::Freddy::Feedback::BrowseServiceCatalogClicked,
    service_request_created: ServiceBot::Freddy::Feedback::ServiceRequestCreated,
    click_place_request: ServiceBot::Freddy::Feedback::ClickPlaceRequest,
    solution_suggestions_feedback: ServiceBot::Freddy::Feedback::SolutionSuggestionsFeedback,
    search_item_on_portal: ServiceBot::Freddy::Feedback::SearchItemOnPortal,
    search_article_on_portal: ServiceBot::Freddy::Feedback::SearchArticleOnPortal,
    search_on_portal: ServiceBot::Freddy::Feedback::SearchOnPortal,
    search_item_to_freddy: ServiceBot::Freddy::Feedback::SearchServiceItemsFreddyUiAction,
    search_article_to_freddy: ServiceBot::Freddy::Feedback::SearchSolutionArticlesFreddyUiAction,
    why_not_helpful: ServiceBot::Freddy::Feedback::WhyNotHelpful,
    form_filling_validation_failure: ServiceBot::Freddy::Feedback::ValidationFailure,
    place_request_partial_form: ServiceBot::Freddy::Feedback::PlaceRequestPartialForm,
    agent_live_help_clicked: ServiceBot::Freddy::Feedback::ClickAgentLiveHelp
  }.with_indifferent_access

  def initialize(trace_id:, property:, params:)
    @trace_id = trace_id
    @property = property
    @params = params
  end

  def call
    valid = freddy_trace.valid?(@property)
    return unless valid
    send_feedback_to_freddy
    freddy_trace.feedback_sent!(@property)
  end

  private

  def send_feedback_to_freddy
    handler.new(params: @params, trace_id: @trace_id).call
  end

  def handler
    FEEDBACK_HANDLERS[@property.to_s.split(':')[0]]
  end

  def freddy_trace
    @_freddy_trace ||= ServiceBot::Freddy::Trace.new(trace_id: @trace_id)
  end
end
