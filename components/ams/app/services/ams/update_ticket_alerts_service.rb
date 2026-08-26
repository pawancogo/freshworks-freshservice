# frozen_string_literal: true

module Ams
  # Service to update ticket alerts in AMS based on ticket lifecycle events.
  # This is called, for example, when a ticket is resolved/closed (to resolve alerts),
  # destroyed, originated from alerts, or is no longer a qualifying incident (to unlink alerts).
  class UpdateTicketAlertsService < ::ApplicationService
    attr_reader :ticket

    # Initialize the service with a Ticket object
    def initialize(ticket)
      @ticket = ticket
    end

    # Entry point of the service, resolves/unlinks alerts based on ticket lifecycle events.
    def call
      return unless update_alerts?

      if resolve_alerts?
        resolve_alerts
      elsif unlink_alerts?
        unlink_alerts
      end
    end

    private

    # Enqueue job to close associated alerts in AMS.
    def resolve_alerts
      Ams::UpdateTicketAlertsWorker.enqueue(ticket.display_id, :close_alerts)
    end

    # Enqueue job to unlink the ticket from alerts in AMS.
    def unlink_alerts
      Ams::UpdateTicketAlertsWorker.enqueue(ticket.display_id, :unlink_ticket)
    end

    # Should we resolve alerts? True if ticket status is resolved/closed AND status changed.
    def resolve_alerts?
      resolved_or_closed? && ticket.saved_change_to_status?
    end

    # Should we unlink alerts? True if ticket destroyed, or previously sourced from alerts, or is not (major) incident anymore.
    def unlink_alerts?
      ticket.destroyed?
    end

    # Checks if the ticket is actually resolved or closed and has a resolved_at timestamp.
    def resolved_or_closed?
      [::Ticket::TicketField::TicketStatus::RESOLVED, ::Ticket::TicketField::TicketStatus::CLOSED].include?(ticket.status) &&
        ticket.ticket_states.resolved_at
    end

    # Returns true if AMS alert config is present for current account and the ticket source is :alerts.
    def update_alerts?
      ams_config.present? && (Account.current.itom_dis_alert_inc? || ticket.source.eql?(TicketConstants::SOURCE_KEYS_BY_TOKEN[:alerts]))
    end

    # Fetches AMS configuration either from ticket migration context or account config.
    def ams_config
      ticket.via_ws_migration_tool? ? ticket.ws_migration_cache.try(:[], :ams_config) : ::Ams.account_config
    end
  end
end
