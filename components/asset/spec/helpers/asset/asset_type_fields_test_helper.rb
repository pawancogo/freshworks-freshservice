#frozen_string_literal: true
module Asset::AssetTypeFieldsTestHelper

	include Asset::AssetTypeFieldsHelper

	def asset_and_default_type_fields_pattern(asset_type)
		type_field_list = construct_default_fields_pattern(asset_type)
		type_field_list.concat(construct_asset_type_fields_pattern(asset_type))
		type_field_list.push(construct_cost_fields_pattern) if asset_type.is_hardware?
		{
			asset_type_fields: type_field_list
		}.deep_stringify_keys
	end

	def construct_default_fields_pattern(asset_type)
		default_field_list = []
		fields = default_fields(asset_type).group_by { |_field_key, field_value| field_value[:category] }
		fields.each { |category, fields|
				default_sub_fields = []
				# While grouping based on the category - instead of being this way -> {:name=>{}} -- it becomes this way -> {[:name,{}]} -- Therefore we convert it to hash and then manipulate it
				fields.to_h.each { |field_key, field_value|
					# The key value is included as one of the attributes into the field_value object - say {:label=>{}} becomes => {:label=>{:name: 'label'}}
					field_value[:name] = field_key
					field_value = replace_ci_type_with_asset_type(field_value) if field_key == "ci_type"
					default_sub_fields << field_value
				}
			default_field_list << 	{
										field_header: category.capitalize,
										fields: construct_field_object_pattern(default_sub_fields)
									}
		}
		return default_field_list
	end

	def construct_asset_type_fields_pattern(asset_type)
		ci_type_fields = asset_type.get_path_fields
		field_list = []
		ci_type_fields.each{ |v|
			header = v[:ci_type_name]
			field_list << {
				field_header: header,
				fields: construct_field_object_pattern(v[:ci_field].reject {|item| item[:field_type] == "default_cost"})
			}
		}
		return field_list
	end

	def construct_cost_fields_pattern
		{
			field_header: "Cost",
			fields: [
                {
                    id: 3,
                    created_at: %r{^\d\d\d\d[- \/.](0[1-9]|1[012])[- \/.](0[1-9]|[12][0-9]|3[01])T\d\d:\d\d:\d\dZ$},
                    updated_at: %r{^\d\d\d\d[- \/.](0[1-9]|1[012])[- \/.](0[1-9]|[12][0-9]|3[01])T\d\d:\d\d:\d\dZ$},
                    asset_type_id: 3,
                    name: "cost_3",
                    label: "Cost",
                    field_type: "number",
                    data_type: "decimal",
                    default_field: true,
                    required: false,
                    is_unique: false
                },
                {
                    id: nil,
                    created_at: nil,
                    updated_at: nil,
                    asset_type_id: nil,
                    name: "depreciation_id",
                    label: "Depreciation Type",
                    field_type: "dropdown",
                    data_type: "integer",
                    default_field: true,
                    **(Current.private_api? ? { choices: Account.current.cmdb_depreciations.map { |dep| { id: dep.id, value: dep.name } } } : {}),
                    required: false,
                    is_unique: false
                },
                {
                    id: nil,
                    created_at: nil,
                    updated_at: nil,
                    asset_type_id: nil,
                    name: "salvage",
                    label: "Salvage",
                    field_type: "number",
                    data_type: "decimal",
                    default_field: true,
                    required: false,
                    is_unique: false
                }
            ]
		}
	end

  def impacts_endpoint_response
    {
      'label': 'Impact',
      'required': false,
      'is_unique': false,
      'is_preset_field': true,
      'category': 'general',
      'field_type': 'default_impact',
      'col_type': 'dropdown',
      'field_choices': [
      {
      'label': 'Low',
      'value': 'low'
      },
      {
      'label': 'Medium',
      'value': 'medium'
      },
      {
      'label': 'High',
      'value': 'high'
      }
      ],
      'field_options': nil,
      'id': nil,
      'name': 'impact',
      'asset_type_id': nil,
      'created_at': nil,
      'updated_at': nil
    }
  end

	def construct_field_object_pattern(fields)
		fields_list = fields.map do |field|
			{
				id: field[:id],
				created_at: field[:created_at],
				updated_at: field[:updated_at],
				asset_type_id: field[:ci_type_id],
				name: (Cmdb::CmdbConstants::DEFAULT_ASSOCIATED_DROPDOWN_FIELD_NAME_MAPPING[field[:name].to_sym] || field[:name]),
				label: field[:label],
				field_type: (field.is_a?(Hash) ? field[:col_type] : (field.nested_field? ? field.field_type : field.dom_type)),
				data_type: get_data_type(field),
				required: field[:required],
				is_unique: field[:is_unique],
				default_field: is_default_field(field[:field_type]),
				**(get_choices(field).present? ? {choices: get_choices(field)} : {})
			}
		end
	end

  def get_choices(field)
    if field.is_a?(Hash)
      return Cmdb::CmdbHelper::BUSINESS_IMPACT_OPTIONS if field[:field_type] == 'default_impact'
      return Cmdb::CmdbHelper::USAGE_TYPE_OPTIONS if field[:field_type] == 'default_usage_type'
      nil
    else
      Current.private_api? ? field.field_choices_hash : field.field_choices
    end
  end

	def get_data_type(field)
		if Cmdb::CmdbConstants::DEFAULT_ASSOCIATED_DROPDOWN_FIELD_NAME_MAPPING.keys.include?(field[:name].to_sym)
			Cmdb::CmdbConstants::COLTYPE_VS_DATATYPE[:bigint]
		else 
			field[:field_type] == "default_asset_state" ? Cmdb::CmdbConstants::COLTYPE_VS_DATATYPE[:dropdown] : Cmdb::CmdbConstants::COLTYPE_VS_DATATYPE[field[:col_type].to_sym]
		end
	end

	def is_default_field(field_type)
		return field_type.start_with?("default_".freeze)
	end

  def type_field_name(field_type)
    @account.ci_type_fields.find_by(field_type: field_type).name
  end

  def msp_enabled?
    @account.msp_enabled?
  end
end
