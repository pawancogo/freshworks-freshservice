# frozen_string_literal: true

class ServiceBot::ExperienceHandler::Slack::ServiceRequest::PlaceServiceRequest
  include ServiceBot::ExperienceHandler::Slack::ServiceRequest::ModalParamsHelper
  include ServiceBot::ExperienceHandler::Slack::ServiceRequest::ModalObjectsHelper
  include ServiceBot::ExperienceHandler::Slack::ServiceRequest::PlaceRequestError

  def initialize(params:)
    @params = params
  end

  def call
    return item_not_found_view if item.blank?
    send_freddy_feedback
    response
  end

  private

  def send_freddy_feedback
    ServiceBot::Freddy::Feedback.new(trace_id: trace_id,
                                     property: "click_place_request:#{service_display_id}",
                                     params: freddy_feedback_payload).call
  end

  def freddy_feedback_payload
    { is_helpful: true,
      event_source: ServiceBot::EVENT_SOURCE[:slack],
      item_display_id: service_display_id,
      conversation_id: meta_data_context['conversation_id']
    }
  end

  def response
    {
      'user_id_type': 'PROFILE_UNIQUE_ID',
      'user_id': user_email,
      'type': 'VIEW_UPDATE',
      'view': place_service_request
    }
  end

  def callback_id
    "FS_SERVICE_BOT_REQUESTED_ITEM_MODAL_OPEN_IN_#{slack_scope}_CONTINUE"
  end

  def place_service_request
    SlackBlockKitBuilder.new(params: template_params, template: template_name).render
  end

  def template_name
    complex_form? ? 'place_service_request_portal' : 'place_service_request'
  end

  def template_params
    {
      item: item,
      callback_id: callback_id,
      private_metadata: private_metadata,
      item_url: item_url,
      currency_symbol: Account.current.currency_symbol,
      show_cost_detail: show_cost_detail?,
      show_delivery_detail: show_delivery_detail?
    }
  end

  def item_url
    Rails.application.routes.url_helpers.support_catalog_item_url(item.display_id, host: Account.current.host, protocol: 'https', trace_id: trace_id)
  end

  def show_cost_detail?
    item.cost_visibility? || (User.current.helpdesk_agent? && item.cost.present?)
  end

  def show_delivery_detail?
    item.delivery_time_visibility? || (User.current.helpdesk_agent? && item.delivery_time.present?)
  end

  def trace_id
    meta_data_context['trace_id']
  end
end
