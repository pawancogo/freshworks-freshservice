# frozen_string_literal: true
class ServiceBot::ExperienceHandler::Slack::TicketReply::AddReplyOrNote
  include ServiceBot::ExperienceHandler::Slack::ModalStateHelper
  APPROVAL_ACTIONS_HANDLER = {
    add_ticket_reply: ServiceBot::ExperienceHandler::Slack::TicketReply::AddReply,
    add_private_note: ServiceBot::ExperienceHandler::Slack::TicketPrivateNote::AddPrivateNote
  }.with_indifferent_access

  def initialize(params:)
    @params = params
  end

  def call
    APPROVAL_ACTIONS_HANDLER[action_type].new(params: @params).call
  end

  private

  def action_type
    check_reply_note_type ? :add_private_note : :add_ticket_reply
  end

  private

  def check_reply_note_type
    (state['chkbox_private_note'].present? && state['chkbox_private_note'].values.first['selectedOptions'].present?) || state['private_note'].present?
  end
end
