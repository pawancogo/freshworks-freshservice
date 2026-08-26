# frozen_string_literal: true

class ServiceBot::ExperienceHandler::Slack::TicketReply::AddReply
  include ServiceBot::ExperienceHandler::Slack::TicketFinder
  def initialize(params:)
    @account = Account.current
    @params = params
  end

  def call
    save_ticket_reply
    open_recent_conversation_form
  end

  private

  def save_ticket_reply
    add_reply.execute if add_reply.valid?
  end

  def add_reply
    @_add_reply ||= ServiceBot::Services::TicketReply.new(params: note_params, ticket: ticket, channel_type: @params[:channel_type])
  end

  def note_params
    {
      note_body_attributes: {
        body_html: note_body
        }
    }
  end

  def note_body
    textbox_value('reply')
  end

  def open_recent_conversation_form
    error_message = add_reply.errors.full_messages.first
    ServiceBot::ExperienceHandler::Slack::TicketReply::OpenModal.new(params: @params, errors: error_message).call
  end
end
