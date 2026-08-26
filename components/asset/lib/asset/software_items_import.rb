class Asset::SoftwareItemsImport < Asset::ItemsImport

	def validate(item = nil)
		if @new_import
			super
		else
			installed_machine_field = @validate_fields["default_installed_machine"]
			if installed_machine_field
				installed_machine_value = @data_hash[:level_field_attributes][installed_machine_field]
				if installed_machine_value
					display_id = @computer_cis[installed_machine_value.downcase.strip][:display_id] if !installed_machine_value.blank? && @computer_cis.include?(installed_machine_value.downcase.strip)
					item = @account.config_items.find_by(alias_name: "#{@data_hash[:name].try(:strip)}_#{@account.id}_#{display_id}")
				end
			end
			item
		end
	end

	def validate_item_attributes(ci, fields)
		set_product_vendor_attributes
		set_dept_user_attributes
		validate_expiry_date(@validate_fields,ci, fields, "default_license_validity", "default_installation_date", "default_license_expiry_date")
  	end

end
