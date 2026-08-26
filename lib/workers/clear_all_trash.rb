class Workers::ClearAllTrash < BaseWorker

  sidekiq_options queue: :purge_data

  def perform(args)
    newrelic_begin_rescue(args) {
      args.symbolize_keys!
      if args[:archived]
        condition = {display_id: args[:display_ids]}
        Account.current.archived_tickets.where(condition).find_each do |archived_ticket|
          Helpdesk::Archived::Ticket.load_archived_associations(archived_ticket.display_id, archived_ticket).destroy
        end
      else
        Account.current.tickets.joins("INNER JOIN helpdesk_schema_less_tickets
          ON helpdesk_tickets.id=helpdesk_schema_less_tickets.ticket_id
          AND helpdesk_tickets.account_id = helpdesk_schema_less_tickets.account_id")
        .where({"helpdesk_schema_less_tickets.#{Helpdesk::SchemaLessTicket.trashed_column}" => 1})
        .find_each do |item|
          item.destroy
        end
      end
    }
  end
end