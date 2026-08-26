# frozen_string_literal: true
class ServiceBot::ExperienceHandler::Msteams::Conversations::AddReplyOrNote
  include ServiceBot::ExperienceHandler::Msteams::PayloadHelper
  APPROVAL_ACTIONS_HANDLER = {
    add_ticket_reply: ServiceBot::ExperienceHandler::Msteams::Conversations::AddTicketReply,
    add_private_note: ServiceBot::ExperienceHandler::Msteams::Conversations::AddPrivateNote
  }.with_indifferent_access

  def initialize(params:)
    @params = params
  end

  def call
    set_default_locale if default_locale?
    APPROVAL_ACTIONS_HANDLER[action_type].new(params: @params).call
  end

  private

  def action_type
    payload['is_private_note'].present? ? :add_private_note : :add_ticket_reply
  end

  def default_locale?
    payload['default_locale']
  end

  def set_default_locale
    I18n.locale = I18n.default_locale
  end
end
