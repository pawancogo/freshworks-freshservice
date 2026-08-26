class Catalog::AdditionalItem < ApplicationRecord

	include ::InstanceManagementConcerns::SandboxConcern
	self.table_name = "catalog_additional_items"

	belongs_to_account

	belongs_to :item, class_name: "Catalog::Item"

	belongs_to :additional, :class_name => "Catalog::Item", :foreign_key => :additional_item_id

	attr_accessor :save_item


	after_destroy :update_item

	handle_sandbox_operation

	def position=(value)
		value = 1 if value.to_i < 1
		super(value)
	end

	private
	
	#should not be called when additional items of same item is destroyed as we have control over that items package & create child. 
	#Will be called when the item added as additional is destroyed.
	def update_item
		return unless save_item
		parent_item = item
		has_additional = parent_item.item_mappings.detect { |item| !item.marked_for_destruction? }
		return if has_additional
		parent_item.update_columns(package: false, create_child: false)
		parent_item.send_to_esv2_and_central
	end
end
