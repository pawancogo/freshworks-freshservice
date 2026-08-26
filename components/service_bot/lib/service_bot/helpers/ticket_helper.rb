# frozen_string_literal: true

module ServiceBot::Helpers
  module TicketHelper
    include ServiceBot::Helpers::Ticket::ResponseHelper
    REQUESTER_LIST_SIZE = 6
    AGENT_TICKET_LIST_SIZE = 10

    TICKET_COMMON_I18N_KEYS = [:view_more, :view_all_tickets].freeze
    TICKETS_I18N_KEYS = (TICKET_COMMON_I18N_KEYS + [:status, :assigned_to, :requested_on, :reply, :add_a_comment, :submit, :more_details]).freeze
    AGENT_TICKETS_I18_KEYS = TICKET_COMMON_I18N_KEYS

    REQ_FILTER_TICKET_I18N_KEYS = [:echo_my_open_tickets, :echo_my_resolved_tickets, :open_pending, :resolved].freeze
    AGENT_FILTER_TICKET_I18N_KEYS = [:priority, :status, :submit].freeze

    def ticket_list_data(scope:, status:)
      tickets = User.current.tickets.exclude_archived_ws.visible.includes(:responder, :ticket_status)
                  .non_onboarding.send(scope).order(id: :desc).limit(REQUESTER_LIST_SIZE)
      @message = I18n.t('answer_bot.no_ticket_to_list') and return if tickets.blank?
      @response_hash[:query_info] = status
      @response_hash[:values] = ::Ticket::TicketBlueprint.render_as_hash(tickets, view: :channel_list, root: :tickets, meta: {tickets_count: tickets.length})
      @response_hash[:translations] = translations(TICKETS_I18N_KEYS)
      @response_hash[:template] = :ticket_list
      @message = I18n.t('answer_bot.tickets_show_message', user_name: User.current.first_name(strip: true), query_info: status)
    end

    def assigned_ticket_list(scope:, status:)
      tickets = Account.current.tickets.exclude_archived_ws.select([:id, :display_id, :subject, :ticket_type]).assigned_to(User.current).visible
                  .send(scope).order(id: :desc).limit(AGENT_TICKET_LIST_SIZE)
      @message = I18n.t('answer_bot.no_ticket_to_list') and return if tickets.blank?
      @response_hash[:query_info] = status
      @response_hash[:values] = ::Ticket::TicketBlueprint.render_as_hash(tickets, view: :channel_agent_list, root: :tickets, meta: {tickets_count: tickets.length})
      @response_hash[:translations] = translations(AGENT_TICKETS_I18_KEYS)
      @response_hash[:template] = :agent_ticket_list
      @message = I18n.t('answer_bot.agent_tickets_show_message')
    end

    def build_ticket_response(ticket, err_msg = nil)
      @response_hash[:template] = :ticket_card
      i18n_keys, view = ticket.service_request? ? [SR_I18N_KEYS, :channel_service_request_card] : [TICKET_I18N_KEYS, :channel_card]
      @response_hash[:translations] = translations(i18n_keys)
      meta = {error: err_msg, agent: User.current.agent?, show_reply: User.current.customer? || User.current.privilege?(:reply_ticket)}
      @response_hash[:values] = ::Ticket::TicketBlueprint.render_as_hash(ticket, view: view, root: :ticket, meta: meta)
    end
  end
end
