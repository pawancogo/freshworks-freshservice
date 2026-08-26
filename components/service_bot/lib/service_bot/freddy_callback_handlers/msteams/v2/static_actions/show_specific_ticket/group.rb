# frozen_string_literal: true
# rubocop:disable Style/ClassAndModuleChildren, Cop/CopDisableFinder
class ServiceBot::FreddyCallbackHandlers::Msteams::V2::StaticActions::ShowSpecificTicket::Group
  include ServiceBot::FreddyCallbackHandlers::Msteams::V2::StaticActions::ShowSpecificTicket::Helper
  include ServiceBot::Msteams::Notifications::TicketNotificationHelper
  include ArchivalConcern

  def initialize(params:)
    @params = params
  end

  def call
    (valid_access? && ticket.present?) ? post_static_actions_response_to_channels : post_ticket_not_found
  end

  private

  def post_static_actions_response_to_channels
    ServiceBot::Actions::PostMessage.new(payload: payload).call
  end

  def payload
    ServiceBot::Actions::MessagePayloadFactory.new(
      context: @params[:channel_context],
      template: :ticket_card,
      template_params: template_params
    ).teams_channel_payload
  end

  def template_params
    ::Ticket::TicketBlueprint.render_as_hash(ticket, view: ticket.service_request? ? :channel_service_request_card : :channel_card, root: :ticket, meta: meta)
                             .merge(buttons: buttons_list)
  end

  def buttons_list
    ServiceBot::Msteams::ButtonsHelper.new(params: { ticket: ticket }).construct_buttons_list([:group_update_ticket, :group_conversation_reply])
  end

  def post_ticket_not_found
    ServiceBot::Actions::PostMessage.new(payload: ticket_not_found_payload.teams_channel_payload).call
  end
end
