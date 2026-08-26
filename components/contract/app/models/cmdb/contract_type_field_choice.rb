class Cmdb::ContractTypeFieldChoice < ApplicationRecord

	self.table_name = :cmdb_contract_type_field_choices
	self.primary_key = :id

	belongs_to_account

	xss_sanitize only: [:value], plain_sanitizer: [:value]

	stores_custom_field_choice  :custom_field_class => 'Cmdb::ContractTypeField', 
                                :custom_field_id => :contract_type_field_id
end
