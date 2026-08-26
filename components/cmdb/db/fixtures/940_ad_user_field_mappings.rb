account = Account.current

def self.ad_user_field_map
	{"first_name"			=> "givenName",
	 "last_name"			=> "sn",
	 "job_title"			=> "title",
	 "email"				=> "mail",
	 "phone"				=> "telephoneNumber",
	 "mobile"				=> "mobile",
	 "department"			=> "department",
	 "address"				=> "postalAddress",
	 "reporting_manager"	=> "manager"
	}
end
Cmdb::AdUserFieldMapping.seed(:account_id,:name, true) do |s|
  s.account_id  = account.id
  s.name = I18n.t('ad_user_field_mapping.default_mapping.name')
  s.description = I18n.t('ad_user_field_mapping.default_mapping.description')
  s.is_default = true
  s.fields_map = ad_user_field_map
end


