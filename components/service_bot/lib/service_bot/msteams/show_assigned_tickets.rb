# frozen_string_literal: true
class ServiceBot::Msteams::ShowAssignedTickets
  include ServiceBot::Helpers::AccountDomainHelper
  include ServiceBot::ExperienceHandler::Msteams::PayloadHelper
  AGENT_TICKET_LIST_SIZE = 10
  def initialize(params:, scope:, status:)
    @params = params
    @scope = scope
    @status = status
  end

  def call
    (valid_access? && tickets.present?) ? success_view : error_view
  end

  private

  def success_view
    ServiceBot::Actions::PostMessage.new(payload: payload).call
  end

  def payload
    ServiceBot::Actions::MessagePayloadFactory.new(template: :msteams_agent_ticket_list, template_params: template_params, context: dm_context).teams_dm_payload
  end

  def template_params
    ::Ticket::TicketBlueprint.render_as_hash(tickets, view: :channel_agent_list, root: :tickets, meta: { tickets_count: tickets.length, account_domain: account_domain, message:  I18n.t('answer_bot.agent_tickets_show_message'), action_id: "FS_SERVICE_BOT_MSTEAMS_FETCH_TICKET_IN_DM", event_type: payload_value['event_type'] })
  end

  def valid_access?
    User.current.agent? && User.current.privilege?(:manage_tickets)
  end

  def tickets
    Account.current.tickets.exclude_archived_ws.select([:id, :display_id, :subject, :ticket_type, :workspace_id]).assigned_to(User.current).visible.safe_send(@scope).order(id: :desc).limit(AGENT_TICKET_LIST_SIZE)
  end

  def error_view
    ServiceBot::Actions::PostMessage.new(payload: error_payload).call
  end

  def error_payload
    ServiceBot::Actions::MessagePayloadFactory.new(
      context: dm_context,
      template: :text_message,
      template_params:  { message: error_message }
    ).teams_dm_payload
  end

  def error_message
    valid_access? ? I18n.t('answer_bot.no_ticket_to_list') : I18n.t('answer_bot.do_not_have_privilege')
  end

  def dm_context
    { user_email: ServiceBot.email_from_params(@params) || User.current.email, channel_type: 'ms_teams' }
  end
end
