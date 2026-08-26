# frozen_string_literal: true

class Cmdb::VendorsImport
	include Asset::ConfigItemValidation
	include Cmdb::CmdbConstants

	DEFAULT_FIELDS = { 	name: "0", primary_contact: "1", phone: "2", mobile: "3",
						email: "4", address: "5", country: "6", city: "7", zip: "8"}.deep_freeze

	USER_FIELDS = [:primary_contact, :phone, :mobile, :email]

	ADDRESS_FIELDS = %w[address country state city zip]

	LABEL_VS_COLUMN_NAMES = { "name" => :name, "primary_contact" => :primary_contact, "phone" => :phone,
							  "email" => :email, "mobile" => :mobile, "address" => :address, "country" => :country,
							  "city" => :city, "zip" => :zip}.deep_freeze

	def initialize(account, args, user)
		@account = account
		@import_user = user
	end
end
