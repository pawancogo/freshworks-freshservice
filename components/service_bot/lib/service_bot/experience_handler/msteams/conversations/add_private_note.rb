# frozen_string_literal: true
class ServiceBot::ExperienceHandler::Msteams::Conversations::AddPrivateNote
  include ServiceBot::ExperienceHandler::Msteams::PayloadHelper
  include ServiceBot::ExperienceHandler::Msteams::TicketFinder

  def initialize(params:)
    @params = params
  end

  def call
    add_private_note
    open_recent_conversation_form
  end

  private

  def add_private_note
    private_note.execute if private_note.valid?
  end

  def private_note
    @_private_note ||= ServiceBot::Services::TicketPrivateNote.new(params: note_params, ticket: ticket, channel_type: @params[:channel_type])
  end

  def open_recent_conversation_form
    error_message = private_note.errors.full_messages.first
    ServiceBot::ExperienceHandler::Msteams::Conversations::OpenConversationForm.new(params: @params, errors: error_message).call
  end

  def note_params
    {
      note_body_attributes: {
        body_html:  payload['note_text']
      }
    }
  end
end
