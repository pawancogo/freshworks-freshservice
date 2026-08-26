module Cmdb
	module Constants
		AD_USER_ADDRESS_ATTRIBUTES = [
			"streetAddress",
			"postOfficeBox",
			"l",
			"st",
			"postalCode",
			"co"
		]

		AD_USER_ATTRIBUTES = [
			"givenName",
			"sn",
			"initials",
			"description",
			"physicalDeliveryOfficeName",
			"telephoneNumber",
			"otherTelephone",
			"mail",
			"wWWHomePage",
			"url",
			"title",
			"department",
			"company",
			"manager",
			"homePhone",
			"otherHomePhone",
			"pager",
			"otherPager",
			"mobile",
			"otherMobile",
			"facsimileTelephoneNumber",
			"otherFacsimileTelephoneNumber",
			"ipPhone",
			"otherIpPhone",
			"employeeID",
			"postalAddress",
			"vipUser"
		] + AD_USER_ADDRESS_ATTRIBUTES + ["Address (#{AD_USER_ADDRESS_ATTRIBUTES.join("+")})"]
		
	end
end