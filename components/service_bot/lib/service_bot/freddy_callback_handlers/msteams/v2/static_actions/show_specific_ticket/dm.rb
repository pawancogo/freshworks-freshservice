# frozen_string_literal: true
# rubocop:disable Style/ClassAndModuleChildren, Cop/CopDisableFinder
class ServiceBot::FreddyCallbackHandlers::Msteams::V2::StaticActions::ShowSpecificTicket::Dm
  include ServiceBot::FreddyCallbackHandlers::Msteams::V2::StaticActions::ShowSpecificTicket::Helper
  include ServiceBot::Message::PayloadTypeResolver
  include ArchivalConcern

  def initialize(params:)
    @params = params
  end

  def call
    (valid_access? && ticket.present?) ? post_static_actions_response_to_dm : post_ticket_not_found
  end

  private

  def post_static_actions_response_to_dm
    ServiceBot::Msteams::Notifications::TicketUpdateNotification.new({ params: @params, ticket: ticket, user_email: ServiceBot.email_from_params(@params)}).call
  end

  def post_ticket_not_found
    ServiceBot::Actions::PostMessage.new(payload: payload).call
  end

  def payload
    if Account.current.mee_msteams_streaming?
      dm_or_streaming_payload(template: :text_message, template_params: { message: I18n.t('answer_bot.ticket_not_found') })
    else
      ticket_not_found_payload.teams_dm_payload
    end
  end
end
