# frozen_string_literal: true
module Ams
  class IncidentAssetAssociationWorker < BaseWorker
    sidekiq_options queue: :ams_asset_sync

    def perform(args)
      ticket = fetch_ticket(args[:ticket_id])
      return if ticket.blank?
      TicketAssetAssociationService.call(ticket: ticket, params: (args[:assets] || {}).symbolize_keys) # ticket.save happens as part of this.
    end

    private

    def fetch_ticket(ticket_id)
      Account.current.tickets.find_by(id: ticket_id)
    end
  end
end
