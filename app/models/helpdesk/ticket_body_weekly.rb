class Helpdesk::TicketBodyWeekly < Helpdesk::Mysql::DynamicTable
  def self.find_ticket_body(table_name, ticket_id, account_id)
    self.table_name = table_name
    find_by(ticket_id: ticket_id, account_id: account_id)
  end
end
