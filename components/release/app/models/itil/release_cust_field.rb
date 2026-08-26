class Itil::ReleaseCustField < ApplicationRecord
	
	self.table_name = "itil_release_cust_fields"
	self.primary_key = :id

	belongs_to_account


	belongs_to :release

	include Itil::CustomField

  def module_type
    'release'
  end

	protected

		def scoper(workspace = account)
			@fields ||= workspace.release_fields_from_cache
		end
end
