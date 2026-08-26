# frozen_string_literal: true

class ServiceBot::Services::FreddyTrace::ClickRaiseTicket
  def initialize(params:)
    @params = params
  end

  def call
    ServiceBot::Freddy::Feedback.new(trace_id: @params[:trace_id],
                                     property: :click_raise_ticket,
                                     params: payload).call
  end

  def payload
    { is_helpful: @params[:is_helpful], event_source: ServiceBot::EVENT_SOURCE[:ms_teams], conversation_id: @params[:conversation_id] }
  end
end
