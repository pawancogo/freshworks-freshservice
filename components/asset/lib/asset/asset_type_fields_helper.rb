#frozen_string_literal: true
module Asset::AssetTypeFieldsHelper

	def default_fields_scoper
		Account.current.ci_type_fields.where(ci_type_id: [nil, 0]) # TO-DO: remove nil after ci_type_id migration from nil to 0
	end

	def default_fields(asset_type = nil)
		ci_default_fields = Cmdb::CmdbConstants.default_asset_fields
		fields_hash = ci_default_fields.each_with_object({}) do |(key, value), hsh|
			hsh[key] = {
				label:  value[:label],
				required: value[:required] || false,
				is_unique: false,
				is_preset_field: true,
				category: value[:category],
				field_type: value[:field_type],
				col_type: value[:col_type],
				field_choices: value[:field_choices],
				field_options: value[:field_options]
			}
		end
		default_fields_scoper.each do |field|
			fields_hash[field.name] = {
							label: field.label,
							required: field.required,
							is_unique: field.is_unique,
							category: ci_default_fields[field.name][:category],
							field_type: field.field_type,
							col_type: field.col_type,
							is_preset_field: true,
							field_choices: ci_default_fields[field.name][:field_choices],
							field_options: field.field_options
						}
			if( (field.name.eql? 'asset_tag') && field.field_options.empty? )
				fields_hash[field.name][:field_options] = Cmdb::CmdbConstants::CI_DEFAULT_FIELDS["asset_tag"][:field_options]
			end
		end
		fields_hash.merge!(usage_type_field) if asset_type&.is_hardware?
        handle_choices_for_private_api(fields_hash, asset_type) if Current.private_api?
		fields_hash
	end

	def category_hash(header, list)
		view = :public_api
		if Current.private_api?
			view = :private_api_skeleton
		end
		{
			field_header: header,
			fields: Asset::AssetTypeFieldsBlueprint.render_as_hash(list, view: view)
		}
	end

  def handle_choices_for_private_api(fields_hash, asset_type)
    fields_hash['impact'][:field_choices] = impact_choices if fields_hash['impact']
    fields_hash['usage_type'][:field_choices] = usage_type_choices if fields_hash['usage_type']
    return if fields_hash['department'].blank?
    fields_hash['department'][:label] = (msp_enabled? ? I18n.t('user.department_msp') : I18n.t('user.department'))
    fields_hash['department'][:field_choices] = department_choices if asset_type&.is_cloud?
  end

	def default_fields_hash(asset_type = nil )
		fields_grouped = default_fields(asset_type).group_by { |_field_key, field_value| field_value[:category] }
		default_field_list = fields_grouped.each_with_object([]) do |(category, fields), array|
			default_sub_fields = []
			fields.each { |field|
				# name attribute is outside the hash ["asset_tag", {}]. moving it inside by the following process
				field[1][:name] = field[0]
				field[1] = replace_ci_type_with_asset_type(field[1]) if field[0] == "ci_type"
				default_sub_fields << field[1]
			}
			array << category_hash(category.capitalize, default_sub_fields)
		end
		default_field_list
	end

	def asset_fields_hash(asset_type)
		ci_type_fields = asset_type.get_path_fields
		hardware_id = Cmdb::CiType.find_from_cache(ref_id: Cmdb::CmdbConstants::CI_TYPES[:hardware]).id
		asset_type_fields = []
		ci_type_fields.each do |ci_type_field|
			cost_field = [] if asset_type.is_hardware?
			asset_field = []
			header = ci_type_field[:ci_type_name]
			ci_type_field[:ci_field].each do |field|
				if(ci_type_field[:id] == hardware_id) && (field[:field_type] == "default_cost")
					cost_field.push(field)
				else
					asset_field.push(field)
				end
			end
			asset_type_fields << category_hash(header, asset_field)
			asset_type_fields << (cost_hash(cost_field) if cost_field.present?)
		end
		asset_type_fields
	end

	def cost_hash(field)
		cost_sub_fields = []
		header = field[0][:label]
		cost_sub_fields.push(field[0])
		cost_sub_fields.concat(cost_objects)
		category_hash(header, cost_sub_fields)
	end

	def cost_objects
		list = Cmdb::CmdbConstants::COST_FIELDS.map do |value|
			{ 
				name: value[:name],
				label: value[:label],
				field_type: "default_#{value[:name]}",
				col_type: value[:col_type],
				required: false,
				is_preset_field: true,
				is_unique: false
			}
		end
		list.find { |hsh| hsh[:name] == 'depreciation_type' }[:field_choices] = Account.current.cmdb_depreciations.map { |dep| { id: dep.id, value: dep.name } } if private_api?
		list
	end

	def usage_type_field
		{
			"usage_type" => {
				label:  Cmdb::CmdbConstants::USAGE_TYPE_FIELD[:label],
				required: false,
				is_unique: false,
				is_preset_field: true,
				category: Cmdb::CmdbConstants::USAGE_TYPE_FIELD[:category],
				field_type: Cmdb::CmdbConstants::USAGE_TYPE_FIELD[:field_type],
				col_type: Cmdb::CmdbConstants::USAGE_TYPE_FIELD[:col_type],
				field_choices: Cmdb::CmdbConstants::USAGE_TYPE_FIELD[:field_choices]
			}
		}
	end

	def replace_ci_type_with_asset_type(field)
		field[:name] = "asset_type"
		field[:label] = "Asset Type"
		field[:field_type] = "default_asset_type"
		field
	end

  %w(usage_type impact).each do |field_type|
    define_method "#{field_type}_choices" do
      arr = []
      choices = field_type.eql?('impact') ? Cmdb::CmdbHelper::BUSINESS_IMPACT_OPTIONS_HASH : Cmdb::CmdbHelper::USAGE_TYPE_OPTIONS_HASH
      choices.each do |choice|
        choice[:label] = I18n.t("ci_type_fields.#{field_type}.#{choice[:value]}", default: choice[:label])
        arr.append(choice)
      end
      arr
    end
  end

  def department_choices
    dept_choices = []
    return dept_choices if department_search_enabled?
    Account.current.departments.select('id, name').find_each do |department|
      dept_choices << {id: department.id, name: department.name}
    end
    dept_choices
  end
end
