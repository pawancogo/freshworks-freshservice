class Asset::ItemsImport

	include Asset::ConfigItemValidation
	include Cmdb::CmdbConstants
  include LookupFields::BoLookupHelper

	DEFAULT_FIELDS = { name: "0", impact: "1", department_id: "2", user_id: "3",
		agent_id: "4", assigned_on: "5", location_id: "6", description: "7",
		asset_tag: "8", usage_type: "9", group_id: "10", end_of_life: "11" }.deep_freeze

	LABEL_VS_COLUMN_NAMES = { "display_name" => :name, "impact" => :impact, "department" => :department_id,
			"used_by" => :user_id, "managed_by" => :agent_id, "assigned_on" => :assigned_on,
			"location" => :location_id, "description" => :description, "asset_tag" => :asset_tag,
      "usage_type" => :usage_type, "group" => :group_id, 'end_of_life' => :end_of_life }.deep_freeze

	def initialize(account, ci_type, args, user)
		@account, @ci_type = account, ci_type
		@data_hash = args[:cmdb_config_item]
		@format = args[:format]
		@import_user = user
		@new_import = args[:items].key? "match_by_field" if args.key? :items
		@match_by_field = args[:items]["match_by_field"] if @new_import
		@match_by_tag_or_name = ["asset_tag", "name"].include? @match_by_field
		if @format.nil?
			@manage_user = @import_user.privilege?(:manage_agents)
			@manage_contact = @import_user.privilege?(:manage_contacts)
			@level_field_mapping = args[:items]["ci_type_fields"]
		end
		@date_format = Cmdb::ConfigItem::DATE_FORMAT_FOR_RESQUE[args[:date_format].to_i] if args.key? :date_format
		@date_only_format = @date_format.split(' ')[0] if @date_format
		initialize_variables
	end

	def load_attributes(row, fields, ci_type_fields)
		@data_hash = {:ci_type_id => @ci_type.id, :level_field_attributes => {}}
		self.class.default_fields.each do |key, value|
			@data_hash[key] = row[fields[value].to_i] unless fields[value].blank?
		end
		if @data_hash[:name].blank? 
			raise @format.nil? ? "name_is_blank": "Name is blank"
		end
		if @ci_type.disabled 
			raise "ci_type_is_disabled"
		end
		@field_map.values.each { |field|
			# Cmdb::NestedField & Cmdb::CiTypeField will be considered in @field_map. Explicitly skipping the CiTypeField's default_health.
			next if (field.is_a?(Cmdb::CiTypeField) && field.health_field?) || ci_type_fields[field.name].blank?
			value = row[ci_type_fields[field.name].to_i]
			value = CGI.escapeHTML(value) if field.try(:field_type).eql?('custom_dropdown') && value.present?
			value = ((field.respond_to?(:field_type) && field.field_type == 'custom_lookup') ? fetch_lookup_fields(field, value) : value)
			@data_hash[:level_field_attributes][field.name] = value
		}
		@user_id = parse_user( @data_hash, nil ) if @data_hash[:user_id].present?
		item = validate
		item
	end

	def fetch_field_map
    @custom_lookup_array = []
    Sharding.run_on_replica do
	    @ci_type.path_field_objs.each do |field|
	      @field_map[field.name] = field
	      @validate_fields[field.field_type] = field.name 
				case field.field_type
					when "default_product","default_vendor" then
						load_product_vendor(field) if @format.nil?
					when "default_serial_number" then
						@serial_number = load_serial_number_for_cis if @format.nil? && !@level_field_mapping[field.name].blank?
					when "custom_lookup" then
            @custom_lookup_array << field.name
					when "default_installed_machine" then
						@computer_cis = load_computer_items if !@format.nil? || (@format.nil? && !@level_field_mapping[field.name].blank?)
					when "nested_field" then
						load_nested_fields(field)
					when "default_instance_id","default_instance_name","default_volume_id" then
						@aws_instances = load_aws_instances
					when "default_aws_account" then
						@aws_accounts =@account.aws_accounts.each_with_object({}) {|obj,data| data[obj.name]=obj.id}
						@is_ebs = @ci_type.is_ebs?
				end			
			end
			@match_by_field_map = get_match_by_field_map if @match_by_tag_or_name
		end
	end

  def fetch_lookup_fields(field, value)
    field.bo_lookup? ? fetch_bo_id(field.data_source, value) : LookupFields::ViewHandler.get_datasource_data(field.data_source, value)
  end

  def fetch_bo_id(datasource_id, value)
    condition = [{name: 'bo_display_id'}]
    bo_id = datasource_id.split('_').last
    lego_entity_id = Account.current.business_objects.find_by(id: bo_id).lego_entity_id
    fs_identity_fields = Lego::LegoEntity.find(lego_entity_id).form_options.stringify_keys['fs_identity_fields']
    business_object = custom_object({'bo_id' => bo_id}, condition, {}).find { |obj| obj[fs_identity_fields] == value }
    business_object['bo_display_id'] if business_object
  end

	def update_serial_number_hash(item, item_args, new_ci)
		ci_serial_number = item_args[:level_field_attributes][@validate_fields["default_serial_number"]]
		if (!!ci_serial_number && !new_ci && (@serial_number.key([item.id]) != ci_serial_number.downcase))
			@serial_number.delete(@serial_number.key([item.id]))
		end
		@serial_number[ci_serial_number.downcase] = [item.id] unless ci_serial_number.blank?		
	end

	def update_match_by_field_map(item, item_args, new_ci)
		if @match_by_tag_or_name
			value = item_args[@match_by_field.to_sym]
			sanitized_value = RailsFullSanitizer.sanitize(value.downcase).strip unless value.blank?
			if sanitized_value.present?
				if (!new_ci && @match_by_field_map.key([item.id]) != sanitized_value)
					@match_by_field_map.delete(@match_by_field_map.key([item.id]))
				end
				@match_by_field_map[sanitized_value] = [item.id]
			end
		end
	end

	def update_aws_instance_hash(item, item_args, new_ci)
		ins_value = item_args[:level_field_attributes][@validate_fields[@unique_aws_field.field_type]]
		if !!ins_value && !new_ci && @aws_instances.key(item.id) != ins_value.downcase
			@aws_instances.delete(@aws_instances.key(item.id))
		end
		@aws_instances[ins_value.downcase] = item.id unless ins_value.blank?
	end

	def validate_item_attributes(ci, fields)
    set_dept_user_attributes
	end

	def validate(item = nil)
		if @new_import
			if @match_by_field_map.present?
				value = @match_by_field_map[RailsFullSanitizer.sanitize(@data_hash[@match_by_field.to_sym].try(:downcase)).try(:strip)]
				if value.present?
					( raise "more_than_one_record_for_#{@match_by_field}" and return) if value.size > 1
					@account.config_items.find(value.first)
				end
			end
		else
			@account.config_items.where(["name = ? and ci_type_id = #{@ci_type.id}", @data_hash[:name].try(:strip)]).first()
		end
	end

	def self.label_vs_column_names
		label_names = LABEL_VS_COLUMN_NAMES.dup
		label_names.merge!({'workspace' => :workspace_id}) if Account.current.multi_workspace_mode?
		label_names
	end

	def self.default_fields
		default_fields = DEFAULT_FIELDS.dup
		position = default_fields.keys.count
		if Account.current.multi_workspace_mode?
			default_fields.merge!({workspace_id: position.to_s})
			position += 1
		end
		default_fields
	end
end
