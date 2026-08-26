class Catalog::RequestedItemAdditionalValue < ApplicationRecord

    include Itil::SaveModelChanges
    
	self.table_name = "catalog_requested_item_additional_values"
	self.primary_key = :id
	
	belongs_to_account

	belongs_to :requested_item, :class_name => "Catalog::RequestedItem", :foreign_key => :requested_item_id

	def self.delegatable_columns
		self.column_names.reject {|col_name| ["account_id", "id", "requested_item_id", "created_at", "updated_at"].include?(col_name)}
	end

end