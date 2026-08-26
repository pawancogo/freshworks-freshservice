# frozen_string_literal: true
module EmployeeOnboarding::TicketMappingHelper
  include ::Ticket::TicketField::TicketStatus

  def find_ticket(id)
    Helpdesk::Ticket.find(id)
  end

  def enqueue_successor_ticket_update(ticket, account_id)
    return if !account.features_included?(:employee_onboarding) || ticket.nil? || account_id.nil?
    successor_tickets = ticket.predecessor_tickets_mappings
    account = Account.fetch_by_id(account_id)
    return if successor_tickets.blank? || !([RESOLVED, CLOSED].include?(ticket[:status]))
    SidekiqWorker.enqueue(Ticket::TicketMappingWorker, { predecessor_ticket_id: ticket[:id], acc_id: account.id })
  end
end
