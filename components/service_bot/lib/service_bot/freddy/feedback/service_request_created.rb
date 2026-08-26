# frozen_string_literal: true

class ServiceBot::Freddy::Feedback::ServiceRequestCreated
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
      feedback_type: @params[:feedback_type].presence || 'advice',
      event_type: 'requester_created_service_request',
      event_data: {
        ticket_id: @params[:ticket_id].to_s,
        ticket_service_item_id_at_source: @params[:item_id].to_s
      },
      is_helpful:  nil,
      service_item_id_at_source: @params[:item_id].to_s
    )
  end
end
