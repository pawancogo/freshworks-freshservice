class ArticleTicket < ApplicationRecord

	SUPPORTED_TYPES = {ml: 2}

	scope :mapping_type, lambda {|mapping_type| 
		where(mapping_type: mapping_type)
	}

	belongs_to :article, class_name: 'Solution::Article'

	belongs_to :ticket, class_name: 'Helpdesk::Ticket'
  
	belongs_to_account
	    	 
	validates_presence_of :article_id, :ticket_id, :account_id

end
