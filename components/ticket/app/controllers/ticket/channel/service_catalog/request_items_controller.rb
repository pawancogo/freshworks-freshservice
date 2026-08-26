# frozen_string_literal: true

class Ticket::Channel::ServiceCatalog::RequestItemsController < ::Ticket::RequestItemsController
  include ServiceBotConcern
  include ServiceBot::Channels::ConfirmationMessage
  after_action -> { confirm_message(@service_request.id) }, only: [:create], if: :service_request_created?

  private

  def render_service_request_json
    @response_data = channel_response(payload: service_request_hash)
    render '/response', status: :ok
  end

  def service_request_hash
    ::Ticket::TicketBlueprint.render_as_hash(@service_request, view: :service_bot_ticket, root: :service_request)
  end

  def load_catalog_object
    @item ||= current_account.catalog_items.active.visible.find_by_param(params[:id])
  end

  def service_request_created?
    @service_request.errors.blank?
  end
end
