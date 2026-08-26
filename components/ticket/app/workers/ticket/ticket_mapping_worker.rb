# frozen_string_literal: true

class Ticket::TicketMappingWorker < BaseWorker
  sidekiq_options queue: :relatedtickets
  include ::Ticket::TicketField::TicketStatus

  TICKET_STATUS_OFFSET = 2

  def perform(args)
    begin
      if args[:acc_id].present? && args[:predecessor_ticket_id].present?
        current_account = Account.fetch_by_id(args[:acc_id])
        predecessor_ticket_id = args[:predecessor_ticket_id]
        predecessor_ticket = current_account.tickets.find(predecessor_ticket_id)
        update_successor_ticket(predecessor_ticket, current_account)
      end
    rescue => e
      Rails.logger.error(e.message)
      Rails.logger.error("Error in updating successor ticket status for predecessor ticket - #{predecessor_ticket_id}")
    end

  end

  def update_successor_ticket(predecessor_ticket, current_account)
    return if predecessor_ticket.nil? || (predecessor_ticket.status != RESOLVED && predecessor_ticket.status != CLOSED)
    successor_tickets = predecessor_ticket.predecessor_tickets_mappings
    return if successor_tickets.blank?
    successor_tickets.each do |ticket|
      successor_ticket = current_account.tickets.find_by(id: ticket.successor_ticket_id)
      if !successor_ticket.nil? && successor_ticket.status != RESOLVED && successor_ticket.status != CLOSED && status_change_check(successor_ticket)
        param = { status: OPEN }
        successor_ticket.update_ticket_attributes(param)
        Rails.logger.info("Status updated of ticket id #{successor_ticket.id} to #{successor_ticket.status}")
      end
    end
  end

  def status_change_check(successor_ticket)
    (successor_ticket.hours_since_custom_status - successor_ticket.created_at).to_i <= TICKET_STATUS_OFFSET
  end
end
