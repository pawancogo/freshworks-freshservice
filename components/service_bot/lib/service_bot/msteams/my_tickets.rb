# frozen_string_literal: true
class ServiceBot::Msteams::MyTickets
  include ServiceBot::Helpers::AccountDomainHelper
  include ServiceBot::Message::PayloadTypeResolver
  REQUESTER_LIST_SIZE = 6

  def initialize(params:, scope: nil, status: nil)
    @params = params || {}
    @scope = scope
    @status = status
  end

  def call
    send_requested_tickets
  end

  private

  def send_requested_tickets
    ServiceBot::Actions::PostMessage.new(payload: payload).call
  end

  def payload
    if Account.current.mee_msteams_streaming?
      @params[:channel_context] ||= dm_context
      dm_or_streaming_payload(template: :agent_show_requested_tickets, template_params: template_params)
    else
      ServiceBot::Actions::MessagePayloadFactory.new(
        context: dm_context,
        template: :agent_show_requested_tickets,
        template_params: template_params
      ).teams_dm_payload
    end
  end

  def template_params
    {
      tickets: ::Ticket::TicketBlueprint.render_as_hash(tickets, view: :service_bot_agent_show_requested_tickets_view),
      meta: { tickets_count: tickets.length, account_domain: account_domain },
      message: message
    }
  end

  def tickets
    User.current.tickets.exclude_archived_ws.visible.includes(:responder, :ticket_status).non_onboarding.send(@scope).order(id: :desc).limit(REQUESTER_LIST_SIZE)
  end

  def message
    tickets.blank? ? I18n.t('answer_bot.no_ticket_to_list') : I18n.t('answer_bot.tickets_show_message',  user_name: User.current.first_name(strip: true), query_info: @status )
  end

  def dm_context
    { user_email: user_email, channel_type: 'ms_teams' }
  end

  def user_email
    ServiceBot.email_from_params(@params) || User.current.email
  end
end
