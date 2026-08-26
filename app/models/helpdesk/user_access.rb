class Helpdesk::UserAccess < ApplicationRecord
	self.table_name =  "user_accesses"

	belongs_to_account
	belongs_to :access
	belongs_to :user
end