class Asset::AssetTypeFieldValidation < ApiValidation

	validate :validate_fields_name
	validate :validate_fields_values

	def initialize(request_params)
		super(request_params)
	end

	def validate_fields_name
		@default_fields.each {|field| validate_field_name field }
	end

	def validate_fields_values
		@default_fields.each do |field|
			validate_for_uniqueness field unless field["is_unique"].nil?
			validate_for_required field unless field["required"].nil?
			validate_for_tag_prefix field unless field["prefix"].nil?
			validate_for_tag_auto_generate field unless field["auto_generate"].nil?
		end
	end

	private

		def validate_for_boolean field_hsh,field_name
				unless field_hsh[field_name].boolean?
					self.errors.add(field_hsh[:name].to_sym, :invalid_value_for_boolean, name: field_name)
				end
			end

			def validate_string_length field_hsh,field_name,allowed_length
				field_value = field_hsh[field_name]
				if field_value.is_a?(String)
					current_length = field_value.size
					if current_length > allowed_length
						self.errors.add(field_name.to_sym, :too_long, current_count: current_length, element_type: "characters", max_count: allowed_length)
					end
				else
					self.errors.add(field_name.to_sym, :datatype_mismatch, expected_data_type: "String")
				end
			end

			def validate_field_name field
	    return if  Cmdb::CmdbConstants::CI_DEFAULT_FIELDS.key?(field['name'])
				errors.add(:name, :invalid_default_field_name, name: field["name"])
			end

			def validate_for_uniqueness field
				validate_for_boolean(field,"is_unique")
				if field["is_unique"] && !Cmdb::CmdbConstants::ALLOWED_UNIQUE_FIELDS.include?(field["name"])
					self.errors.add(:is_unique, :unique_property_change, name: field["name"])
				end
			end

			def validate_for_required field
				validate_for_boolean(field,"required")
				if !field["required"] && Cmdb::CmdbConstants::DEFAULT_MANDATORY_FIELDS.include?(field["name"])
					self.errors.add(:required, :required_property_change, name: field["name"])
				end
			end

			def validate_for_tag_prefix field
				validate_string_length(field, "prefix", Cmdb::CmdbConstants::ASSET_TAG_PREFIX_MAX_LENGTH)
				if field["prefix"] && field["name"] != "asset_tag"
					self.errors.add(:prefix, :property_not_allowed_for_field, name: field["name"])
				end
			end

			def validate_for_tag_auto_generate field
				validate_for_boolean(field, "auto_generate")
				if !field["auto_generate"].nil? && field["name"] != "asset_tag"
					self.errors.add(:auto_generate, :property_not_allowed_for_field, name: field["name"])
				end
			end

end
