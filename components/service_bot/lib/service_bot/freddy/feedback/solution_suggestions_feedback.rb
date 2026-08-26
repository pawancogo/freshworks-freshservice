# frozen_string_literal: true

class ServiceBot::Freddy::Feedback::SolutionSuggestionsFeedback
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
      event_type: 'user_direct_feedback',
      event_source: @params[:event_source],
      is_helpful: @params[:is_helpful]
    )
  end
end
