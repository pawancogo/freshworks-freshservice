class Cmdb::Expense < ApplicationRecord

	self.table_name = "cmdb_expenses"
	
	belongs_to_account

	belongs_to :config_item, ->(x) {		
 		x.item_type == Cmdb::Expense::ITEM_TYPES[:cmdb_config_item] ? self : self.where("1 = 2")		
 	}, class_name: "Cmdb::ConfigItem", foreign_key: :item_id

	EXPENSE_TYPE = [
		[ :purchase,	"purchase_cost",	1],
		[ :maintenance,	"maintenance_cost",	2],
		[ :support,		"support_cost",		3],
		[ :disposal,	"disposal_cost",	4],
		[ :others,		"other_cost",		5]
	]

	ITEM_TYPES = {
		cmdb_config_item: 1,
		cmdb_application: 2
	}

	EXPENSE_TYPE_OPTIONS_BY_TOKEN = Hash[*EXPENSE_TYPE.map { |i| [i[0], i[2]] }.flatten]

	before_save :has_purchase_cost?, :cost_validation, if: :config_item_expense?
	# pushing config item payload to central to capture expense change in reports
	after_commit :push_to_central_config_item, if: :config_item_expense?

	validates_inclusion_of :expense_type, in: EXPENSE_TYPE_OPTIONS_BY_TOKEN.values, if: :config_item_expense?

	scope :purchase_cost, -> { where(expense_type: EXPENSE_TYPE_OPTIONS_BY_TOKEN[:purchase]) }

	class << self
		def expense_options
			EXPENSE_TYPE.map { |i| [I18n.t(i[1]), i[2]] }
		end

		def ui_form_options
			expense_options[1..4]
		end

		def expense_key_options
			Hash[*EXPENSE_TYPE.map { |i| [i[2], I18n.t(i[1])] }.flatten]
		end

		def purchase_expense
			find_by(expense_type: EXPENSE_TYPE_OPTIONS_BY_TOKEN[:purchase])
		end
	end

	def is_purchase_cost?
		self.expense_type == EXPENSE_TYPE_OPTIONS_BY_TOKEN[:purchase]
	end

	def cost_validation
		if is_purchase_cost? && config_item.salvage
			if config_item.salvage > cost
				errors.add(:base, "#{I18n.t("cmdb.depreciation.cost_greater_than_salvage")} - #{config_item.salvage}")
				throw(:abort)
			end
		end
	end

	def has_purchase_cost?
		if new_record? && is_purchase_cost?
			conditions = " expense_type = ? "
		elsif is_purchase_cost?
			conditions = " expense_type = ? AND id <> #{self.id}"
		end
		if conditions && config_item.cmdb_expenses.where([conditions, EXPENSE_TYPE_OPTIONS_BY_TOKEN[:purchase]]).first
 			errors.add(:base, I18n.t("cmdb.depreciation.purchase_cost_exists"))
 			throw(:abort)
 		end
	end

	def config_item_id= val
		super(val)
		self.item_id = val
	end

	private

	def config_item_expense?
		item_type == ITEM_TYPES[:cmdb_config_item]
	end

	def push_to_central_config_item
		config_item.send(:push_to_central_v2)
	end
end
