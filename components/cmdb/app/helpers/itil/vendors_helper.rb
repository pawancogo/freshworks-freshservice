module Itil::VendorsHelper
	include Contract::ContractHelperMethods
	include FormService::UiHelperMethods

	ASSOC_VENDOR = [:inventory, :contracts]

	ADDRESS_FIELDS = [
			"address", "country", "state", "city", "zip"
	].freeze

	ADDRESS_ATTRIBUTE = "address_attributes".freeze

	def vendor_blueprint_fields
		vendor_form = current_account.vendor_form
		vendor_fields = vendor_form.active_fields
		Cmdb::VendorFieldBlueprint.render_as_hash(vendor_fields, view: :private_api)
	end

	def get_warranty product_vendor
	    return "--" if product_vendor.warranty == 0 || product_vendor.warranty.blank?
		text = []
		text << (pluralize(product_vendor.warranty/12, "Yr")) if product_vendor.warranty/12 != 0
		text << (pluralize(product_vendor.warranty%12, "Month")) if product_vendor.warranty%12 != 0
		text.blank? ? "--" : text.join(', ')
	end

	def get_address(address)
		addr = [address.address1, address.address2, address.city, address.state, address.country].reject{ |c| c.blank? }
		return addr.blank? ? " --" : addr.join(', ')
	end

	def field_values(field_name, dom_type)
		item = @item.class.name.eql?("Cmdb::ConfigItem") ? @vendor : @item 
  		if field_name.eql?("address")
  			item&.safe_send(:address1)
  		elsif dom_type.eql?("date")
			date = item&.safe_send(field_name)
			Time.parse(date.to_s).strftime(Account.current.date_type(:short_day_separated)) if date
  		else
  			item&.safe_send(field_name)	
  		end 
  	end 

	private

	# user, address_attributes and custom_fields will have an additional attribute
	def get_sub_module field
		return ADDRESS_ATTRIBUTE if is_address_field field
		return CUSTOM_FIELD if custom_field?(field)
	end

	# if exists in list of defined address fields.
	def is_address_field field
		ADDRESS_FIELDS.include? field[:name]
	end

	def vendor_data
		fields = Cmdb::VendorFieldBlueprint.render_as_hash(current_account.vendor_form.active_fields, view: :private_api)
		fields.reject!{|field| field[:name].eql?("name")}
		@vendor_data = {}
		fields.each do |field|
			if field[:dom_type].eql?("dropdown_blank")
				choice_val = @item.safe_send(field[:name]).to_s
				value = field[:choices_hash][choice_val]
			elsif field[:dom_type].eql?("url")
				val = field_values(field[:name], field[:dom_type])
				href_val = is_valid_url?(val) ? val : "javascript:void(0);"
				value = "<a href= #{href_val} target='_blank' rel='noreferrer'>#{val}</a>".html_safe if val.present?
			else
				value = field_values(field[:name], field[:dom_type])
			end
			@vendor_data[field[:label]] = value.present? ? value : '-'
		end
	end
end
