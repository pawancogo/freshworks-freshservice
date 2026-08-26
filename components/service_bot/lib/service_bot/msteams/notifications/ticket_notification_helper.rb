# frozen_string_literal: true
module ServiceBot::Msteams::Notifications::TicketNotificationHelper
  include ServiceBot::Helpers::AccountDomainHelper

  def dm_context
    { user_email: @user_email || User.current.email, channel_type: 'ms_teams', channel_unique_id: @workspace_id, ext_conversation_id: @ext_conversation_id, ext_conversation_type: @ext_conversation_type }
  end

  def meta
    {
      message: @message,
      account_domain: portal_domain
    }
  end

  def buttons_list
    ServiceBot::Msteams::ButtonsHelper.new(params: { ticket: @ticket }).construct_buttons_list([:conversation_reply, :ticket_approval_status])
  end

  def portal_domain
    recipient_host = User.current&.portal_host
    "https://#{WorkspaceStrategies::Helpers::Ticket.fetch('portal_host', @ticket || ticket, recipient_host)}"
  end
end
