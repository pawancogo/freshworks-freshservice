class Cmdb::ContractTypeFieldData < ApplicationRecord

	self.table_name = :cmdb_contract_type_field_data
	self.primary_key = :id

  	belongs_to_account
	  belongs_to :contract_renewal, class_name: 'Cmdb::ContractRenewal'

  	stores_custom_field_data :parent_id => :contract_renewal_id, :parent_class => 'Cmdb::ContractRenewal', 
                              :form_id => :contract_type_id, :form_class => 'Cmdb::ContractType',
                              :custom_form_cache_method => :contract_type_from_current_account

    def contract_type_from_current_account
    	custom_form
  	end

end
