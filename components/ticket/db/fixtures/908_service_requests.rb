account = Account.current

def self.service_request_items
	[
		{ :subject => "Request for Andrea : Logitech Wireless Mouse", :item_name => "Logitech Wireless Mouse", :qty => 3 },
		{ :subject => "Request for Andrea : Dell Monitor", :item_name => "Dell Monitor", :qty => 1 }
	]
end

user = account.all_users.find_by_email("andrea@freshservice.com")
if user
Helpdesk::Ticket.seed_many(:account_id, :subject, 
	service_request_items.map do |v|
		{
			:account_id => account.id,
			:subject => v[:subject],
			:status => ::Ticket::TicketField::TicketStatus::OPEN,
			:source => TicketConstants::SOURCE_KEYS_BY_TOKEN[:portal],
			:priority => TicketConstants::PRIORITY_KEYS_BY_TOKEN[:medium],
			:ticket_type => "Service Request",
			:requester_id => user.id
		}
	end
)

Catalog::RequestedItem.seed_many(:account_id, :service_request_id,
	service_request_items.map do |v|
		{
			:service_request_id => account.tickets.find_by(subject: v[:subject]).id,
			:account_id => account.id,
			:item_id => Catalog::Item.find_by(name: v[:item_name]).id,
			:is_parent => true,
			:quantity => v[:qty],
			:stage => Catalog::RequestedItem::LOANER_REQUESTED_ITEM_STAGE_KEYS_BY_TOKEN[:requested],
			:requested_item_value_attributes => {}
		}
	end
)
end
