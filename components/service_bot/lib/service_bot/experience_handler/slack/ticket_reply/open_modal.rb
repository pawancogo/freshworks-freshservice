# frozen_string_literal: true

class ServiceBot::ExperienceHandler::Slack::TicketReply::OpenModal
  include ServiceBot::ExperienceHandler::Slack::TicketFinder
  include ServiceBot::Actions::ButtonAccessHelper
  def initialize(params:, errors: nil)
    @account = Account.current
    @params = params
    @error_message = errors
  end

  def call
    if conversation_access?
      open_conversations_form
    else
      error_view
    end
  end

  private

  def open_conversations_form
    {
      "type": 'VIEW_UPDATE',
      "view": SlackBlockKitBuilder.new(
        template: :open_reply_modal,
        params: {
          "reply_access": user_can_reply?,
          "private_note_access": private_note_access?,
          "ticket_id":  ticket_display_id,
          "conversations": conversations,
          "error_message": @error_message
        }
      ).render
    }
  end

  def error_view
    {
      "type": 'VIEW_UPDATE',
      "view": SlackBlockKitBuilder.new(
        template: :ticket_reply_no_access
      ).render
    }
  end

  def conversation_access?
    user_can_reply? || private_note_access?
  end

  def user_can_reply?
    (User.current.agent? && User.current.privilege?(:reply_ticket)) || (User.current.customer? && User.current.customer_ticket_reply_permission?(ticket: ticket))
  end

  def conversations
    ServiceBot::ExperienceHandler::Slack::RecentConversations.new(notes: notes).recent_conversations
  end

  def notes
    ticket.conversation_with_sources_included(source: %w[note email]).reverse
  end

  def private_note_access?
    User.current.agent? && ticket.accessible_in_helpdesk?(User.current)
  end
end
