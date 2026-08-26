# frozen_string_literal: true

class Ticket::TicketSlaUpdate < BaseWorker
  sidekiq_options queue: :scripts, retry: 3

  def perform(args)
    ticket_status = Helpdesk::TicketStatus.find(args[:ticket_status_id])
    if args[:deleted_changed]
      ticket_status.update_tickets_sla
    elsif args[:stop_sla_timer_changed]
      ticket_status.update_tickets_dueby
    end
  end
end
