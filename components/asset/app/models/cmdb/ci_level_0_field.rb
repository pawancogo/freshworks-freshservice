class Cmdb::CiLevel_0Field < ApplicationRecord

	include Itil::SaveModelChanges
	include Cmdb::CmdbHelper
	include Cmdb::CmdbConstants
	include Cmdb::Client::SerialNumberHandler

	self.table_name = "cmdb_ci_level_0_fields"
	self.primary_key = :id
	attr_accessor :update_alias_name # Boolean Virtual attribute to track changes in model programmatically and not from UI Form

	belongs_to_account
	belongs_to :config_item,:class_name => "Cmdb::ConfigItem"
	has_many :cmdb_expenses, -> { where(item_type: Cmdb::Expense::ITEM_TYPES[:cmdb_config_item]) }, :class_name => "Cmdb::Expense", primary_key: :config_item_id, foreign_key: :item_id

	before_validation :set_type_and_roots_ref_id
	before_validation :handle_serial_number, :if => :hardware?
	before_save :synch_alias_name, :set_expiry_notified
	before_save :sanitize_vendor_and_domain_values, :check_warranty, if: :hardware?

	after_commit :generate_created_activities, on: :create
	after_commit :generate_updated_activities, on: :update
	after_destroy :generate_destroyed_activities

	after_commit :create_purchase_cost, on: :create, :if => :hardware?
	after_commit :update_cost, on: :update, :if => :hardware?
	after_commit :delete_expenses, on: :destroy, :if => :hardware?

	after_commit :remove_contract_association, :on => :update , :if => :check_installed_machine?

	class << self

		def serial_number_table_column
			"cmdb_ci_level_0_fields.#{serial_number_field.to_s}"
		end

		def serial_number_field
			:string_ci_02
		end

		def expiry_date_field
			:datetime_ci_02
		end

		def installed_machine_field
			:bigint_ci_03
		end
		alias_method :domain_field, :installed_machine_field

		def asset_state_field
			:integer_ci_01
		end
		alias_method :quantity_field, :asset_state_field
		alias_method :health_field, :asset_state_field

		def hw_cost_field
			:decimal_ci_01
		end

		def acq_date_field
			:datetime_ci_01
		end

		def product_field
			:bigint_ci_01
		end

		def vendor_field
			:bigint_ci_02
		end

		def consumable_state_field
			'string_ci_01'
		end

		def audit_date_field
			:datetime_ci_03
		end

		def warranty_field
			:integer_ci_02
		end

    def cloud_provider_field
      'string_ci_03'
    end
	end

  # hardware: { "default_product" => :bigint_ci_01, "default_vendor" => :bigint_ci_02, "default_domain" => :bigint_ci_03, "default_asset_state" => :integer_ci_01 }
  # services: { "default_health" => :integer_ci_01 }
  # software/ consumable: { "default_product" => :bigint_ci_01, "default_vendor" => :bigint_ci_02 }
  def associative_fields
    ci_type = Cmdb::CmdbConstants::CI_TYPES.key(roots_ref_id)
    case ci_type
      when :hardware
        [:bigint_ci_01, :bigint_ci_02, :bigint_ci_03, :integer_ci_01]
      when :software, :consumable
        [:bigint_ci_01, :bigint_ci_02]
      when :services
        [:integer_ci_01]
      else
        []
    end
  end

  %W(hardware software consumable services).each do |ci_type|
     define_method("#{ci_type}?") do
        roots_ref_id == CI_TYPES[ci_type.to_sym]
     end
  end

	def check_installed_machine?
		self.model_changes.key?(Cmdb::CiLevel_0Field.installed_machine_field) && self.software?
	end

	def asset_state_changed?
		hardware? && self.model_changes.key?(Cmdb::CiLevel_0Field.asset_state_field)
	end

	def remove_contract_association
		change = self.previous_changes[Cmdb::CiLevel_0Field.installed_machine_field.to_s]
		if change[0] && change[1].nil?
			ci = account.config_items.find(change.first)
			ci.contract_items.
			joins("INNER JOIN cmdb_contracts on cmdb_contracts.id = cmdb_contract_items.contract_id AND cmdb_contracts.account_id = cmdb_contract_items.account_id").
			where(["cmdb_contracts.contract_type = ? AND cmdb_contracts.product_id = ?",Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:software],self.send(Cmdb::CiLevel_0Field.product_field)]).
			destroy_all
		end
	end

	private


		def set_type_and_roots_ref_id
			self.ci_type_id = config_item.ci_type_id
			self.roots_ref_id = config_item.roots_ref_id
		end

		def set_expiry_notified
			if((model_changes.key?(Cmdb::CiLevel_0Field.expiry_date_field) && model_changes[Cmdb::CiLevel_0Field.expiry_date_field][1].present?) && (self.config_item.expiry_notified == true))
				date_comparision = (model_changes[Cmdb::CiLevel_0Field.expiry_date_field][0].present? ? (model_changes[Cmdb::CiLevel_0Field.expiry_date_field][0] < model_changes[Cmdb::CiLevel_0Field.expiry_date_field][1]) : true)
				if(date_comparision && model_changes[Cmdb::CiLevel_0Field.expiry_date_field][1] > DateTime.parse(Time.zone.now.to_s))
					self.config_item.update_columns(expiry_notified: false)
				end
			end
		end

		def create_purchase_cost
			updated_cost = self.send(Cmdb::CiLevel_0Field.hw_cost_field)
			if updated_cost
				self.cmdb_expenses.create({:cost => updated_cost.to_f, :expense_date => self.send(Cmdb::CiLevel_0Field.acq_date_field), 
					:expense_type => Cmdb::Expense::EXPENSE_TYPE_OPTIONS_BY_TOKEN[:purchase]})
			end
		end

		def update_cost
			purchase_cost = self.cmdb_expenses.purchase_cost.first
			updated_cost = self.send(Cmdb::CiLevel_0Field.hw_cost_field)
			if purchase_cost
				if updated_cost && purchase_cost.cost.to_f != updated_cost.to_f
					purchase_cost.update({:cost => updated_cost.to_f})
				elsif !updated_cost
					purchase_cost.destroy
				end
			elsif updated_cost
				self.cmdb_expenses.create({:cost => updated_cost.to_f, :expense_date => self.send(Cmdb::CiLevel_0Field.acq_date_field), 
					:expense_type => Cmdb::Expense::EXPENSE_TYPE_OPTIONS_BY_TOKEN[:purchase]})
			end
		end

		def delete_expenses
			self.cmdb_expenses.delete_all
		end

		def synch_alias_name
			unless model_changes[Cmdb::CiLevel_0Field.installed_machine_field][1].blank?
				changed_installed_machine = account.config_items.find_by(id: model_changes[Cmdb::CiLevel_0Field.installed_machine_field][1])
				assign_alias_name form_alias_name(self.config_item.prefix, "#{account_id}_#{changed_installed_machine.display_id}")
			else
				assign_alias_name form_alias_name(self.config_item.prefix, account.id)
			end if self.update_alias_name && self.check_installed_machine?
		end

		def sanitize_vendor_and_domain_values
			# ensuring whether the vendor field is numeric and greater than 0. for https://jira.freshworks.com/browse/FS-6489
			self[Cmdb::CiLevel_0Field.vendor_field] = nil unless self[Cmdb::CiLevel_0Field.vendor_field].to_i.positive?
			self[Cmdb::CiLevel_0Field.domain_field] = nil unless self[Cmdb::CiLevel_0Field.domain_field].to_i.positive?
		end

		def check_warranty
			return unless model_changes.key?(Cmdb::CiLevel_0Field.warranty_field)
				warranty_field = Cmdb::CiLevel_0Field.warranty_field
					self[warranty_field] = nil unless !(changes[warranty_field.to_s].last == 0 && changes[warranty_field.to_s].first.blank?)
		end

		def assign_alias_name name
			self.config_item.update_columns(alias_name: name)
			self.config_item.update_es_index
		end

		def generate_created_activities
			activities_service_object.create_activity(:initial, Cmdb::CiLevel_0Field.installed_machine_field) if self.check_installed_machine?
		end

		def generate_updated_activities
			activities_service_object.create_activity(:updated, Cmdb::CiLevel_0Field.installed_machine_field) if self.check_installed_machine?
			activities_service_object.create_activity(:updated, Cmdb::CiLevel_0Field.asset_state_field) if self.asset_state_changed?
		end

		def generate_destroyed_activities
			activities_service_object.create_activity(:destroyed, Cmdb::CiLevel_0Field.installed_machine_field) if self.software?
		end

		def activities_service_object
			Asset::CiLevelFieldsActivitiesService.new(self, account)
		end

		def handle_serial_number
			self[Cmdb::CiLevel_0Field.serial_number_field] = filter_serial_number(self[Cmdb::CiLevel_0Field.serial_number_field]) if send("#{Cmdb::CiLevel_0Field.serial_number_field.to_s}_changed?")
		end

end
