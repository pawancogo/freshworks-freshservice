module Asset::ConfigItemValidation

  include Cmdb::CmdbConstants
  include Asset::CiAttributeFetcher
  include Asset::CiLevelAttributeFetcher
  include Asset::Error

  ERROR_MSG = {"invalid_location" => ['cmdb.import.location', 'cmdb.import.errors.invalid_location'],
               "invalid_managed_by" => ['cmdb.import.agent', 'cmdb.import.errors.invalid_managed_by'],
               "invalid_used_by" => ['cmdb.import.user', 'cmdb.import.errors.invalid_used_by'],
               "no_add_user_priv" => ['cmdb.import.user', 'cmdb.import.errors.no_add_user_priv'],
               "no_add_agent_priv" => ['cmdb.import.agent', 'cmdb.import.errors.no_add_agent_priv'],
               "user_is_not_an_agent" => ['cmdb.import.agent', 'cmdb.import.errors.user_is_not_an_agent'],
               "ci_type_mismatch" => ['cmdb.import.ci_type', 'cmdb.import.errors.ci_type_mismatch'],
               "asset_type_mismatch" => ['cmdb.import.ci_type_assets', 'cmdb.import.errors.asset_type_mismatch'],
               "ci_type_product_mismatch" => ['cmdb.items.product', 'cmdb.import.errors.ci_type_product_mismatch'],
               "asset_type_product_mismatch" => ['cmdb.items.product', 'cmdb.import.errors.asset_type_product_mismatch'],
               "name_is_blank" => ['name', 'cmdb.import.errors.name_is_blank'],
               "ci_type_is_disabled" => ['cmdb.import.ci_type', 'cmdb.import.errors.ci_type_is_disabled'],
               "serial_number_not_unique" => ['cmdb.import.serial_number', 'cmdb.import.errors.serial_number_not_unique'],
               "more_than_one_record_for_serial_number" => ['cmdb.import.serial_number', 'cmdb.import.errors.more_than_one_record_for_s_no'],
               "more_than_one_record_for_asset_tag" => ['cmdb.import.asset_tag', 'cmdb.import.errors.more_than_one_record_for_asset_tag'],
               "more_than_one_record_for_name" => ['name', 'cmdb.import.errors.more_than_one_record_for_name'],
               "invalid_group" => ['cmdb.import.group', 'cmdb.import.errors.invalid_group'],
               "agent_group_mismatch" => ['cmdb.import.agent', 'cmdb.import.errors.agent_group_mismatch'],
               "access_denied" => ['cmdb.import.errors.access_denied'],
               "invalid_ci_type" => ['export_data.fields.products.ci_type', 'cmdb.import.errors.invalid_ci_type'],
               'name_less_than_2' => ['name', 'itil.vendors.import.errors.name_less_than_2 '],
               'date_time_format_invalid' => ['cmdb.import.errors.date_time_format_invalid'],
               'invalid_workspace' => ['cmdb.items.new.workspace', 'cmdb.import.errors.invalid_workspace'],
               'workspace_group_mismatch' => ['cmdb.import.group', 'cmdb.import.errors.workspace_group_mismatch'],
               'agent_workspace_mismatch' => ['cmdb.import.agent', 'cmdb.import.errors.agent_workspace_mismatch']
               # "invalid_salvage" => ["Salvage","Invalid Salvage"],
               # "invalid_depreciation" => ["Depreciation","Invalid Depreciation"],
               # "cost_greater_salvage" => ["Cost","Cost should be greater than Salvage"],
               # "cost_sal_dep_required" => ["Cost", "Cost, Salvage and Depreciation are required, if depreciation/salvage is provided"]   
             }

	def initialize_variables
	  @field_map, @nested_field_choices = {}, {}
  	@validate_fields , @computer_cis, @serial_number = {}, {}, {}
 	 	@dept_vs_user,@vendor_vs_products, @vendors_list, @products_list = {}, nil, {}, nil
    @impact_constants = Cmdb::ConfigItem::BUSINESS_IMPACT_OPTIONS_BY_KEY
    @usage_type_constants = Cmdb::ConfigItem::USAGE_TYPE_OPTIONS_BY_KEY
    dept_vs_user if @format.nil?
    fetch_field_map
	end

  def fetch_import_object(account, ci_type, params, user=nil)
    ci_type_hash = account.ci_types.where("ref_id in (?)",[CI_TYPES[:hardware],CI_TYPES[:software],CI_TYPES[:consumable]]).each_with_object({}) do |ci_type,ci_type_hash|
      ci_type_hash[ci_type.id] = ci_type.ref_id
    end
    if ci_type_hash.include?(ci_type.root_id)
      if ci_type_hash[ci_type.root_id] == CI_TYPES[:hardware]
        Asset::HardwareItemsImport.new( account, ci_type, params, user)
      elsif ci_type_hash[ci_type.root_id] == CI_TYPES[:software]
        Asset::SoftwareItemsImport.new( account, ci_type, params, user)
      else
        Asset::ConsumableItemsImport.new( account, ci_type, params, user)
      end
    else
      Asset::ItemsImport.new( account, ci_type, params, user)
    end
  end

	def load_item_attributes(ci = nil,level_attributes = {})
    @item_args = { :ci_type_id => @data_hash[:ci_type_id]}
    @item_args[:author] = @import_user unless ci
    skip_fetching_prod_vendor = @format.present? && ([@validate_fields["default_product"], @validate_fields["default_vendor"]] & @data_hash[:level_field_attributes].keys).blank?
    @field_map.each { |k,v| 
      next if skip_fetching_prod_vendor && [@validate_fields["default_product"], @validate_fields["default_vendor"]].include?(k)
      level_attributes[k] = parse_field_values(@data_hash[:level_field_attributes][k],v,level_attributes, @ci_type, ci) #if @data_hash[:level_field_attributes].key?(k)
    }
  	@item_args[:level_field_attributes] = level_attributes
    set_default_field_data(@data_hash, ci)
    validate_item_attributes(ci,@data_hash[:level_field_attributes])
    @item_args
	end

  def validate_custom_fields(field)
    @data_hash[:level_field_attributes].keys.include?(field.name)
  end

  def validate_expiry_date(validate_fields, ci, fields, months_to_add, acquisition_field, expiry_field)
    if validate_fields.include?(months_to_add)
      warranty = validate_fields[months_to_add]
      acq_field = validate_fields[acquisition_field]
      exp_field = validate_fields[expiry_field]
      warranty_value = @item_args[:level_field_attributes][warranty]
      if(fields[acq_field].blank? && fields[exp_field].blank?)
        @item_args[:level_field_attributes].merge!({acq_field => nil, exp_field => nil })
      else
        acq_value = get_formatted_date( @item_args[:level_field_attributes][acq_field] || '', acquisition_field)
        exp_value = get_formatted_date( @item_args[:level_field_attributes][exp_field] || '', expiry_field)
        acq_value = exp_value if (acq_value.present? && exp_value.present? && acq_value > exp_value)
        @item_args[:level_field_attributes].merge!({acq_field => acq_value, exp_field => exp_value })
      end
    end
  end

  def get_error_message(error, item)
    error_message = ERROR_MSG[error.message]
    if error_message.present?
      if error_message.size == 2
        [I18n.t(error_message[0]), I18n.t(error_message[1])]
      elsif error.is_a?(DateFormatError)
        error_message_for_date_time_fileds(error)
      else
        ['-', I18n.t(error_message[0])]
      end
    elsif error.message.include?('Validation failed: Email')
      error_info = error.message.partition('Validation failed: Email ') # partition field name and original error message
      [ I18n.t("ci_type_fields.#{error_info[0].delete(':')}"), error_info[2].capitalize]
    else
      ['-', item&.errors&.full_messages&.join(', ')]
    end
  end

  def error_message_for_date_time_fileds(error) # return field name (translated filed name in case of default ci type field) and translated error message
    [ I18n.t("ci_type_fields.#{error.field}", default: error.field.titleize ), I18n.t(ERROR_MSG[error.message][0], date_format: error.date_format) ]
  end

  private 

  def parse_dept(ci_hash, ci)
    ci_hash.include?(:department_id) ? get_department_id( ci_hash[:department_id].try(:strip) ) : (ci ? ci.department_id : nil)
  end

  def parse_user(ci_hash, ci)
    begin
      ci_hash.include?(:user_id) ? get_user( ci_hash[:user_id].try(:strip) ) : (ci ? ci.user_id : nil)
    rescue => e
      raise Asset::Error::ImportError.new(ERROR_MSG[e.message] ? e.message : 'default_used_by:' + e.message) # prepend field name to error message
    end
  end

  def parse_agent(entry, is_agent)
    begin
      get_user(entry, is_agent)
    rescue => e
      raise Asset::Error::ImportError.new(ERROR_MSG[e.message] ? e.message : 'default_managed_by:' + e.message) # prepend field name to error message
    end
  end

  def validate_nested_choices(field_obj,entry,level_attributes,ci)
    if field_obj.is_a? Cmdb::CiTypeField
      val = @nested_field_choices[field_obj.name]
      l1_arr = val.keys
      l1_arr_downcase = l1_arr.map(&:downcase)
      result = l1_arr_downcase.include?(entry) ? l1_arr[l1_arr_downcase.index(entry)] : nil
    else
      field_name = field_obj.ci_type_field.name
      val = @nested_field_choices[field_name]
      l1_choices = val[level_attributes[field_name]]
      return nil unless l1_choices
      if field_obj.level == 2
        l2_arr = l1_choices.keys
        l2_arr_downcase = l2_arr.map(&:downcase)
        result = l2_arr_downcase.include?(entry) ? l2_arr[l2_arr_downcase.index(entry)] : nil
      else
        l2_name = field_obj.ci_type_field.nested_fields.first.name
        l3_arr = l1_choices[level_attributes[l2_name]] || []
        l3_arr_downcase = l3_arr.map(&:downcase)
        result = l3_arr_downcase.include?(entry) ? l3_arr[l3_arr_downcase.index(entry)] : nil
      end
    end
    result
  end

  def set_default_field_data(ci_hash, ci)
    begin
      @item_args.merge!({ :name => ci_hash[:name].try(:strip) }) 
      @item_args.merge!({ :description => ci_hash[:description].try(:strip) }) if ci_hash.include?(:description)
      
      @item_args.merge!({ :impact  => get_impact(ci_hash[:impact].try(:strip), ci) }) if ci_hash.include?(:impact)      
      @item_args.merge!({ :usage_type => get_usage_type( ci_hash[:usage_type].try(:strip), ci) }) if ci_hash.include?(:usage_type)
      @item_args.merge!({ :department_id => parse_dept(ci_hash, ci) })
      @item_args.merge!({ :user_id => parse_user(ci_hash, ci) })
       @item_args.merge!({ :asset_tag => ci_hash[:asset_tag].try(:strip) }) if ci_hash.include?(:asset_tag)
       
      @item_args.merge!({ agent_id: parse_agent( ci_hash[:agent_id].try(:strip), true ) }) if ci_hash.include?(:agent_id)
      @item_args.merge!({ :assigned_on => get_assigned_on(ci_hash[:assigned_on].try(:strip), ci) })
      @item_args.merge!( { end_of_life: get_end_of_life(ci_hash[:end_of_life].try(:strip), ci) } ) if ci_hash.include?(:end_of_life)
      @item_args.merge!({ :location_id => get_location_id( ci_hash[:location_id].try(:strip) ) }) if ci_hash.include?(:location_id)
      @item_args.merge!({ :group_id => get_group_id(ci_hash[:group_id].try(:strip)) }) if ci_hash.include?(:group_id)
      @item_args.merge!({ workspace_id: get_workspace_id(ci_hash[:workspace_id]) }) if ci_hash.include?(:workspace_id)
      if @item_args[:agent_id] && @item_args[:group_id]
        mapping_result = @account.agent_groups.where(user_id: @item_args[:agent_id], group_id: @item_args[:group_id], observer: false).exists?
        raise Asset::Error::ImportError.new("agent_group_mismatch") unless mapping_result
      end
      esm_validations
      #salvage & depreciation are added/Updated Only Via mobile app for now
      if @format == "nmobile"
        @item_args.merge!({ :salvage => get_salvage(ci_hash[:salvage].try(:strip)) }) if ci_hash.include?(:salvage)      
        @item_args.merge!({ :depreciation_id => get_depreciation_id(ci_hash[:depreciation_id].try(:strip)) }) if ci_hash.include?(:depreciation_id)
      end

    rescue Asset::Error::DateFormatError => e # to capture date format error in asset import and show error message in import error report
      raise e
    rescue => err
      NewRelic::Agent.notice_error(err) unless err.kind_of?(Asset::Error::ImportError)
      raise err.message
    end
  end

  def esm_validations
    validate_workspace
    return unless Account.current.multi_workspace_mode?
    validate_workspace_group
    validate_workspace_agent
  end

  def validate_workspace
    return unless @item_args.key?(:workspace_id)
    raise Asset::Error::ImportError.new('invalid_workspace') if @item_args[:workspace_id].nil?
  end

  def validate_workspace_group
    workspace_id, group_id = @item_args[:workspace_id], @item_args[:group_id]
    raise Asset::Error::ImportError.new('workspace_group_mismatch') if workspace_id && group_id && !@account.groups.where(id: group_id, workspace_id: workspace_id).exists?
  end

  def validate_workspace_agent
    return if @item_args[:group_id].present? || @item_args[:agent_id].nil? || @item_args[:workspace_id].nil?
    workspace_id, agent_id = @item_args[:workspace_id], @item_args[:agent_id]
		is_valid = Account.current.workspace_privileges.where(user_id: agent_id, workspace_id: workspace_id).exists?
    raise Asset::Error::ImportError.new('agent_workspace_mismatch') unless is_valid
  end

  def parse_field_values(entry,field_obj,level_attributes, ci_type, ci)
    return nil unless field_obj
    is_ci_type_field = (field_obj.is_a? Cmdb::CiTypeField) ? true : false
    entry = entry.try(:strip) if field_obj.respond_to?(:field_type) && field_obj.field_type != 'custom_lookup'
    begin
      return check_and_parse_date(field_obj,entry,ci) if is_date?(is_ci_type_field, field_obj)
      return get_warranty(entry,field_obj,ci) if is_warranty?(is_ci_type_field, field_obj)
      return Cmdb::CmdbHelper::IN_STOCK if is_asset_state?(entry, is_ci_type_field, field_obj, ci)
      return ci.vendor_name(field_obj) if is_vendor?(field_obj, ci, entry, is_ci_type_field)
      return ci.send(field_obj.table_name.singularize).send(field_obj.column_name) if is_api_product?(field_obj, ci, entry, is_ci_type_field)
      return nil if !@data_hash[:level_field_attributes].include?(field_obj.name) || entry.nil?
      return (field_obj.required ? nil : "") if entry.blank?
      return validate_nested_choices(field_obj,entry.downcase,level_attributes,ci) if is_nested?(field_obj)
      return 0 if is_boolean_empty?(entry, is_ci_type_field, field_obj)
      case field_obj.field_type 
        when "default_product"
          return get_product(ci_type, entry)
        when "default_vendor"
          return entry #Only after successful creation of product we need to create vendor
        when "default_installed_machine"
          return @computer_cis.include?(entry.downcase) ? @computer_cis[entry.downcase][:id] : nil
        when "default_domain"
          return get_domain(entry)
        when "default_asset_state" # accepting state_id as a value to identify the asset state to support non-English asset state values in asset create & edit only via mobile app for now
          state = Sharding.run_on_replica do
              @format == 'nmobile' ? (@account.ci_asset_states.find_by(name: entry) || @account.ci_asset_states.find_by(state_id: entry.to_i)) : @account.ci_asset_states.find_by(name: entry)
          end # To-do: Need to remove finding asset state by name for nmobile after mobile side changes are rolled out
          return state ? state.state_id : (ci ? nil : Cmdb::CmdbHelper::IN_STOCK)
        when "default_aws_region"
          return Itil::AwsConstants::REGION_NAMES_BY_ID.key(entry)
        when "default_aws_account"
          return @aws_accounts[entry]
        when "default_health", "custom_lookup"
          return entry
      end
      case field_obj.col_type
        when "dropdown"
          get_choice(field_obj,entry.downcase) if field_obj.field_type != "nested_field"
        when "checkbox"
          (["yes","true","1"].include?(entry.to_s.downcase)) ? 1 : 0
        when "bigint","integer"
          entry.match(/[^0-9.]/) ? nil : entry.to_i
        when "number"
          entry.match(/[^0-9.]/) || entry.to_f.to_s.match(/\d{9}\.|\.\d{3}/) ? nil : entry.to_f
        else
          entry
      end
    rescue Asset::Error::DateFormatError => e # to capture date format error in asset import and show error message in import error report
      raise e
    rescue e
      NewRelic::Agent.notice_error(e) unless e.kind_of?(Asset::Error::ImportError)
      nil
    end
  end

  def is_date?(is_ci_type_field, field_obj)
    is_ci_type_field && field_obj.col_type == "date"
  end

  def is_warranty?(is_ci_type_field, field_obj)
    is_ci_type_field && ["default_warranty","default_license_validity"].include?(field_obj.field_type)
  end

  def is_boolean_empty?(entry, is_ci_type_field, field_obj)
    entry.blank? && is_ci_type_field && field_obj.col_type == "checkbox"
  end

  def is_asset_state?(entry, is_ci_type_field, field_obj, ci)
    entry.blank? && is_ci_type_field && field_obj.field_type == "default_asset_state" && ci.blank?
  end

  def is_vendor?(field_obj, ci, entry, is_ci_type_field)
    entry.blank? && ci && is_ci_type_field && field_obj.field_type == "default_vendor" && !@data_hash[:level_field_attributes].include?(field_obj.name)
  end

  def is_api_product?(field_obj, ci, entry, is_ci_type_field)
    @format && entry.blank? && ci && is_ci_type_field && field_obj.field_type == "default_product"
  end

  def is_nested?(field_obj)
    field_obj.is_a?(Cmdb::NestedField) || field_obj.field_type == "nested_field"
  end
end
