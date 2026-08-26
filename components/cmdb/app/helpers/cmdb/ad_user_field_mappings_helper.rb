module Cmdb::AdUserFieldMappingsHelper

	def ad_user_attributes
		Cmdb::Constants::AD_USER_ATTRIBUTES
	end

	def requester_fields
		Account.current.contact_form.contact_fields
	end

end
