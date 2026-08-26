# frozen_string_literal: true
class ServiceBot::ExperienceHandler::Msteams::Conversations::AddTicketReply
  include ServiceBot::ExperienceHandler::Msteams::PayloadHelper
  include ServiceBot::ExperienceHandler::Msteams::TicketFinder

  def initialize(params:)
    @params = params
  end

  def call
    save_ticket_reply
    open_recent_conversation_form
  end

  private

  def save_ticket_reply
    reply_note.execute if reply_note.valid?
  end

  def reply_note
    @_reply_note ||= ServiceBot::Services::TicketReply.new(params: note_params, ticket: ticket, channel_type: @params[:channel_type])
  end

  def open_recent_conversation_form
    error_message = reply_note.errors.full_messages.first
    ServiceBot::ExperienceHandler::Msteams::Conversations::OpenConversationForm.new(params: @params, errors: error_message).call
  end

  def note_params
    {
      note_body_attributes: {
        body_html: payload['note_text']
      }
    }
  end
end
