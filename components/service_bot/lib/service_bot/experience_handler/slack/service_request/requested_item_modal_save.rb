# frozen_string_literal: true

class ServiceBot::ExperienceHandler::Slack::ServiceRequest::RequestedItemModalSave
  include ServiceBot::ExperienceHandler::Slack::ServiceRequest::ModalParamsHelper
  include ServiceBot::ExperienceHandler::Slack::ServiceRequest::ModalObjectsHelper
  include ServiceBot::ExperienceHandler::Slack::ServiceRequest::PlaceRequestError

  def initialize(params:)
    @params = params
  end

  def call
    return item_not_found_view if item.blank?
    if place_service_request?
      close_auto_created_ticket
      send_confirmation_message
      add_emoji_to_thread
      success_view
    else
      error_view
    end
  end

  private

  def add_emoji_to_thread
    ServiceBot::ExperienceHandler::Slack::SlackEmojiHelper.new(params: @params, emoji_name: 'admission_tickets').call
  end

  def place_order
    @_place_order ||= ServiceBot::Services::SrPlaceOrder.new(
      item: item,
      payload: service_request_form_params,
      channel: :slack,
      freddy_feedback: { trace_id: meta_data_context['trace_id'], conversation_id: meta_data_context['conversation_id'] }
    )
  end

  def place_service_request?
    place_order.valid? && place_order.execute
  end

  def service_request
    @_service_request ||= place_order.service_request
  end

  def service_ticket
    @_service_ticket ||= ::Ticket::TicketBlueprint.render_as_hash(service_request, view: :service_bot_ticket)
  end

  def send_confirmation_message
    SidekiqWorker.enqueue(requested_async_worker, params: @params.merge(ticket_params))
  end

  def requested_async_worker
    ServiceBot::ExperienceHandler::Slack::PlaceServiceRequestWorker
  end

  def ticket_url
    Rails.application.routes.url_helpers.support_ticket_url(id: ticket_display_id, host: Account.current.host, protocol: 'https', trace_id: meta_data_context['freddy_trace_id'])
  end

  def ticket_display_id
    service_request.display_id
  end

  def ticket_params
    { ticket_url: ticket_url, ticket_id: ticket_display_id, user_email: user_email, item_name: item.name }
  end

  def success_view
    {
      'type': 'VIEW_UPDATE',
      'view': requested_item_success
    }
  end

  def error_view
    {
      'type': 'VIEW_UPDATE',
      'view': requested_item_failure
    }
  end

  def callback_id
    "FS_SERVICE_BOT_REQUESTED_ITEM_MODAL_#{ticket_status}_IN_#{slack_scope}_SUBMIT"
  end

  def ticket_status
    place_order.all_errors.present? ? 'ERROR' : 'SUCCESS'
  end

  def requested_item_success
    SlackBlockKitBuilder.new(params: template_params_success, template: 'requested_item_create_success').render
  end

  def requested_item_failure
    SlackBlockKitBuilder.new(params: template_params_failure, template: 'requested_item_create_errors').render
  end

  def template_params_default
    {
      callback_id: callback_id,
      private_metadata: private_metadata
    }
  end

  def template_params_failure
    template_params_default.merge(errors: validation_errors, item_name: item.name)
  end

  def template_params_success
    template_params_default.merge(service_request: service_ticket, ticket_url: ticket_url, item_name: item.name)
  end

  def validation_errors
    render_errors(handle_error_keys(place_order.all_errors), {})
  end

  def close_auto_created_ticket
    return unless Account.current.mee_slack_auto_ticket_creation?
    return if slack_auto_ticket.blank?
    ServiceBot::Services::SaveResolutionNotes.new(slack_auto_ticket).call
    slack_auto_ticket.update(status: Ticket::TicketField::TicketStatus::CLOSED)
  end

  def slack_auto_ticket
    @_slack_auto_ticket ||= begin
      slack_auto_ticket_thread = ServicebotThread.auto_ticket.find_by(thread_id: meta_data_context['parent_thread_id'] || meta_data_context['group_thread_id'], scope: :group_scope)
      slack_auto_ticket_thread&.threadable
    end
  end
end
