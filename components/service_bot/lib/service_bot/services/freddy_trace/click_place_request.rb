# frozen_string_literal: true

class ServiceBot::Services::FreddyTrace::ClickPlaceRequest
  def initialize(params:)
    @params = params
  end

  def call
    ServiceBot::Freddy::Feedback.new(trace_id: @params[:trace_id],
                                     property: "click_place_request:#{@params[:display_id]}",
                                     params: payload).call
  end

  def payload
    { is_helpful: true, event_source: ServiceBot::EVENT_SOURCE[:ms_teams], item_display_id: @params[:display_id], conversation_id: @params[:conversation_id] }
  end
end
