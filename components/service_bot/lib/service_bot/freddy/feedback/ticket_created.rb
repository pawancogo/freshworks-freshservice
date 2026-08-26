# frozen_string_literal: true

class ServiceBot::Freddy::Feedback::TicketCreated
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
      event_type: 'requester_created_ticket',
      event_data: {
        ticket_id: @params[:ticket_id].to_s
      },
      is_helpful: helpful?
    )
  end

  def helpful?
    @params[:is_helpful].to_bool rescue @params[:is_helpful]
  end
end
