class Integrations::YammerFeed < ApplicationRecord
	self.table_name = "yammer_feeds"
	belongs_to_account
	belongs_to :ticket, :class_name => 'Helpdesk::Ticket'
	scope :get_post_id, lambda {|action,ticketId,type| 
    where(parent: action, local_integratable_id: ticketId, local_integratable_type: type)
  }
end
