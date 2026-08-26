class Ticket::TicketBulkClosure < BaseWorker

  sidekiq_options queue: :ticket_bulk_closure

  def perform(args)
    return unless args[:ticket_ids].present?
    set_current_user(args)
    Account.current.tickets.where(id: args[:ticket_ids]).find_each(
        batch_size: 100) do |ticket|
      Helpdesk::Services::CloseTicket.new(ticket, args[:disable_notification], args[:action]).do
    end
  end

end
