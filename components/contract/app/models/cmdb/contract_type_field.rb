class Cmdb::ContractTypeField < ApplicationRecord
	include ::UtilityConcerns::CentralService
	self.table_name = :cmdb_contract_type_fields
	self.primary_key = :id

	belongs_to_account

	validates_uniqueness_of :name, :scope => [:account_id, :contract_type_id]

  xss_sanitize only: [:name, :label], plain_sanitizer: [:name, :label]

	central_publishable central_target: :contract_type_field, blueprint: Contract::ContractTypeFieldBlueprint

	CUSTOM_FIELDS_SUPPORTED = [ :custom_text, :custom_paragraph, :custom_checkbox, :custom_number,
                              :custom_dropdown, :custom_phone_number, :custom_url, :custom_date ]

    DEFAULT_FIELD_PROPS = {}

    DB_COLUMNS = {
	    :text         => { :column_name => "cf_text",     :column_limits => 10 }, 
	    :varchar_255  => { :column_name => "cf_str",      :column_limits => 50 }, 
	    :integer_11   => { :column_name => "cf_int",      :column_limits => 10 }, 
	    :date_time    => { :column_name => "cf_date",     :column_limits => 10 }, 
	    :tiny_int_1   => { :column_name => "cf_boolean",  :column_limits => 10 }
	}

	inherits_custom_field :form_id => :contract_type_id, :custom_form_method => :default_contract_type,
						  :form_class => 'Cmdb::ContractType', :field_data_class => 'Cmdb::ContractTypeFieldData', 
						  :field_choices_class => 'Cmdb::ContractTypeFieldChoice',
						  :scope => [:account_id, :contract_type_id]

	def default_contract_type
    	custom_form
  	end

  def type_id
    Account.current.cmdb_contract_types_from_cache.find { |type| type.id == contract_type_id }&.contract_type_id
	end

	def default_field_type
		(Contract::ContractConstants::DEFAULT_FIELDS_HASH + Contract::ContractConstants::SOFTWARE_DEFAULT_FIELDS_HASH).select { |field| field[:label] == label }.first[:field_type]
	end

	def default_data_type
		(Contract::ContractConstants::DEFAULT_FIELDS_HASH + Contract::ContractConstants::SOFTWARE_DEFAULT_FIELDS_HASH).select { |field| field[:label] == label }.first[:data_type]
	end

	def default_field?
		!(name&.starts_with? 'cf_')
	end

  def data_type_value
		default_field? ? default_data_type : Cmdb::CmdbConstants::COLTYPE_VS_DATATYPE[CustomFields::Constants::CUSTOM_FIELD_PROPS[field_type][:dom_type]]
  end

  def field_type_value
		default_field? ? default_field_type : Contract::ContractConstants::CONTRACT_TYPE_FIELDS_DOM_DATA[field_type][:dom_type]
  end

	def self.load_default_fields(contract_type)
		field_object = []
		default = Contract::ContractConstants::DEFAULT_FIELDS_HASH.deep_dup.each do |field|
				if field[:name] == "approver_id"
					field[:required] = false unless contract_type.approval_required
				end
				field[:created_at] = Account.current.created_at
				field[:updated_at] = Account.current.created_at
				fie = Cmdb::ContractTypeField.new(label: field[:label], created_at: field[:created_at], updated_at: field[:updated_at], required: field[:required], visible_in_renewal: field[:visible_in_renewal])
				# Doing this to avoid mass-assign warning
				fie.name = field[:name]
				field_object << fie
		end
		if contract_type.contract_type_id == Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:software]
			field_object = []
			(default + (Contract::ContractConstants::SOFTWARE_DEFAULT_FIELDS_HASH.deep_dup)).each do |field|
				if field[:name] == "cost"
					field[:required] = false
				end
				if field[:name] == "start_date"
					field[:required] = false
				end
				if field[:name] == "end_date"
					field[:required] = false
				end
				field[:created_at] = Account.current.created_at
				field[:updated_at] = Account.current.created_at
				fie = Cmdb::ContractTypeField.new(label: field[:label], created_at: field[:created_at], updated_at: field[:updated_at], required: field[:required], visible_in_renewal: field[:visible_in_renewal])
				# Doing this to avoid mass-assign warning
				fie.name = field[:name]
				field_object << fie
			end
		end
		field_object
	end
end
