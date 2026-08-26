# frozen_string_literal: true
# rubocop:disable Style/ClassAndModuleChildren, Cop/CopDisableFinder
class ServiceBot::ExperienceHandler::Msteams::TicketConfirmation::Dm
  include ServiceBot::ExperienceHandler::Msteams::TicketConfirmation::MessageHelper

  def initialize(params:)
    @account = Account.current
    @params = params
  end

  def call
    conversational_support_enabled? ? post_ticket_creation_message_in_dm : post_ticket_notification
  end

  def post_ticket_notification
    send_ticket_created_notification
    ask_feedback
  end

  def post_ticket_creation_message_in_dm
    ServiceBot::Actions::PostMessage.new(payload: ticket_creation_message.teams_dm_payload).call
  end
end
