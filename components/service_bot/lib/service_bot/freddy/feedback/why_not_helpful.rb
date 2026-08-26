# frozen_string_literal: true

class ServiceBot::Freddy::Feedback::WhyNotHelpful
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
      event_type: 'raise_ticket_reason',
      event_data: event_data,
      event_source: @params[:event_source],
      is_helpful: false
    )
  end

  def event_data
    { @params[:feedback] => true }
  end
end
