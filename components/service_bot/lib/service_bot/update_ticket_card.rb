# frozen_string_literal: true
class ServiceBot::UpdateTicketCard
  include ServiceBot::Helpers::TranslationsHelper

  TICKET_I18N_KEYS = [:status, :priority, :due_by, :reply, :submit, :add_a_comment, :add_private_note, :more_details, :private_note_comment].freeze
  SR_I18N_KEYS = (TICKET_I18N_KEYS + [:total_cost, :requested_item, :qty, :price]).freeze

  def initialize(ticket:, reply_to_id:)
    @ticket = ticket
    @reply_to_id = reply_to_id
  end

  def call
    update_ticket_card
  end

  private

  def update_ticket_card
    ServiceBot::Actions::V1::PostMessage.new(payload: ticket_card_payload).call
  end

  def ticket_card_payload
    ServiceBot::Message::PayloadFactory.new(template: :ticket_card, values: template_values, reply_to_id: @reply_to_id).call
  end

  def template_values
    i18n_keys, view = @ticket.service_request? ? [SR_I18N_KEYS, :channel_service_request_card] : [TICKET_I18N_KEYS, :channel_card]
    ::Ticket::TicketBlueprint.render_as_hash(@ticket, view: view, root: :ticket)
                             .merge(translations: translations(i18n_keys))
                             .merge(meta: meta)
  end

  def meta
    {
      agent: User.current.agent?,
      show_reply: User.current.customer? || User.current.privilege?(:reply_ticket)
    }
  end
end
