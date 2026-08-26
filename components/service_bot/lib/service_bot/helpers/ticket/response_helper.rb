# frozen_string_literal: true

module ServiceBot::Helpers::Ticket::ResponseHelper
  TICKET_I18N_KEYS = [:status, :priority, :due_by, :reply, :submit, :add_a_comment, :add_private_note, :more_details, :private_note_comment].freeze
  SR_I18N_KEYS = (TICKET_I18N_KEYS + [:total_cost, :requested_item, :qty, :price]).freeze

  def build_json_ticket_response(ticket)
    meta = { agent: User.current.agent?, show_reply: User.current.customer? || User.current.privilege?(:reply_ticket), hide_actions: hide_actions? }
    i18n_keys, view, message_key = ticket.service_request? ? [SR_I18N_KEYS, :channel_service_request_card, :sr_created] : [TICKET_I18N_KEYS, :channel_card, :ticket_created]
    @response.values = ::Ticket::TicketBlueprint.render_as_hash(ticket, view: view, root: :ticket, meta: meta)
    @response.translations = translations(i18n_keys)
    @response.message = I18n.t("answer_bot.#{message_key}")
    @response.template = :ticket_card
  end

  def hide_actions?
    @params[:task_type].in?(['composeExtension'])
  end

  def build_restricted_ticket_response(ticket)
    @response.values = ::Ticket::TicketBlueprint.render_as_hash(ticket, view: :channel_card, root: :ticket)
    @response.message = ticket.service_request? ? I18n.t('answer_bot.sr_created_with_denied_message') : I18n.t('answer_bot.ticket_created_with_denied_message')
    @response.template = :restricted_ticket_card
  end

  def build_conversational_ticket_message(ticket)
    @response.message = I18n.t("answer_bot.templates.ticket_confirmation_message", ticket_url: ticket.support_url, query_text: ticket.subject.truncate(25))
    @response.template = :simple_message_text
  end
end
