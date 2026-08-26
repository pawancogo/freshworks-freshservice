class Itil::ChangeCustField < ApplicationRecord
  
	self.table_name = "itil_change_cust_fields"
	self.primary_key = :id

	belongs_to_account


	belongs_to :change

	include Itil::CustomField

	private

  def scoper(workspace = account)
    @fields ||= workspace.change_fields_from_cache
  end

  def module_type
    'change'
  end
end
