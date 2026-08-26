# frozen_string_literal: true

class ServiceBot::Freddy::Feedback::ClickPlaceRequest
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
      feedback_type: 'service_item_suggest',
      event_type: 'click_place_request',
      is_helpful: @params[:is_helpful],
      service_item_id_at_source: item_id.to_s
    )
  end

  def item_id
    @account.catalog_items.find_by(display_id: @params[:item_display_id]).id
  end
end
