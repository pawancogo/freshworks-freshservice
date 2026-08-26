class Pom::PurchaseOrderItem < ApplicationRecord
	include ::UtilityConcerns::CentralService
	include Itil::SaveModelChanges
	include Workspace::NonArchivedScope
  self.table_name = "purchase_order_items"
	xss_sanitize only: [:name,:description], :plain_sanitizer => [:name,:description]
	belongs_to :order, class_name: 'Pom::PurchaseOrder', :foreign_key => :purchase_order_id
	has_one :product, class_name: 'Itil::Product', foreign_key: :id, primary_key: 'item_id'
	has_one :software, class_name: 'Cmdb::Application', foreign_key: :id, primary_key: 'item_id'
	belongs_to_account
	ITEM_TYPE = { product: 1, software: 2, other: 3, hardware_model: 11, part_model: 12, software_component: 13}.freeze
	FRESHSERVICE_ITEM_TYPES = [
		ITEM_TYPE[:product],
		ITEM_TYPE[:software],
		ITEM_TYPE[:other]
	].freeze

	DEVICE42_ITEM_TYPES = [
		ITEM_TYPE[:hardware_model],
		ITEM_TYPE[:part_model],
		ITEM_TYPE[:software_component],
		ITEM_TYPE[:other]
	].freeze

	central_publishable central_target: :purchase_order_item, blueprint: Pom::PoItemBlueprint

	def indexed_attributes
		[:name, :description]
	end

	def search_attributes_updated?
		(indexed_attributes & model_changes.keys).any?
	end

	def calculate_total_cost_per_item
		tax_percentage = tax || 0
		self.total = cost * ordered * (1 + tax_percentage/100.00)
	end

	def item_received?
		ordered == received
	end

	def add_received_quantity(newly_received_quantity)
		self.received = (received || 0) + newly_received_quantity
		save!
	end
end
