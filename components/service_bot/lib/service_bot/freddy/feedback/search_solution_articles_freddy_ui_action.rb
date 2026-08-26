# frozen_string_literal: true

class ServiceBot::Freddy::Feedback::SearchSolutionArticlesFreddyUiAction
  include ServiceBot::Freddy::Feedback::DefaultPayload
  def initialize(params:, trace_id:)
    @params = params
    @account = Account.current
    @trace_id = trace_id
  end

  def call
    SidekiqWorker.enqueue(ServiceBot::FreddyFeedbackWorker, feedback_data: payload)
  end

  private

  def payload
    default_payload.merge(
      feedback_type: 'advice',
      event_type: event_type,
      is_helpful: false
    )
  end

  def event_type
    @params.dig('message', 'content', 'payLoad', 'excluded_ids') ? "more_solution_articles" : "search_solution_article"
  end
end
