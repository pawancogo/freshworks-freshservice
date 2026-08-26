class Asset::HardwareItemsImport < Asset::ItemsImport

	def validate(item = nil)
		serial_number_field = @validate_fields["default_serial_number"]
		serial_number_value = (@data_hash[:level_field_attributes][serial_number_field]) if serial_number_field
		if @new_import 
			item = super if @match_by_tag_or_name
			value = (@serial_number[serial_number_value.downcase.strip]) if serial_number_value
			if value
				(raise "serial_number_not_unique" and return) if @match_by_tag_or_name && (item.blank? || value.first != item.id)
				(raise "more_than_one_record_for_serial_number" and return) if value.size > 1
				item = @account.config_items.find_by(id: value.first) unless @match_by_tag_or_name
			end
		else
			if serial_number_value
				ci_id = @serial_number[serial_number_value.downcase.strip]
				item = @account.config_items.find_by(id: ci_id.first) if ci_id
			end
			item ||= @account.config_items.where(roots_ref_id: CI_TYPES[:hardware], user_id: @user_id).find_by(name: @data_hash[:name].try(:strip)) unless @data_hash[:user_id].blank?
		end
		item
	end

	def validate_item_attributes(ci, fields)
		set_product_vendor_attributes
		set_dept_user_attributes
		#salvage & depreciation are added/Updated Only Via mobile app for now
		set_cost_attributes if @format == "nmobile"
		validate_expiry_date(@validate_fields,ci, fields, "default_warranty", "default_acquisition_date", "default_warranty_expiry_date")
  end
	
end
