module FormService::ControllerMethods
  include LookupFields::FieldConstructionMethods
  def retrieve_parsed_params(field_params, class_name)
    form_params = {}
    form_params[:fields] = field_params.delete_if { |field| field["id".freeze].nil? && field["action".freeze] == "delete".freeze }
    form_params[:fields].each.with_index(1) do |field_param, field_position|
      if class_name == ServiceFormField && field_param.dig('field_options', 'isSection')&.to_bool == true
        field_param['fields'].each.with_index(1) do |sub_section_field, sub_section_field_position|
          parse_field_param(sub_section_field, sub_section_field_position, class_name)
        end
      end
      parse_field_param(field_param, field_position, class_name)
    end
    form_params
  end

  def parse_field_param(field_param, field_position, class_name)
    decorate_lookup_field(field_param)
    field_param['fields'].each { |fields| decorate_lookup_field(fields) } if field_param['fields'].present?
    field_param.deep_symbolize_keys!
    if field_param[:type] == ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_static_rich_text]
      value = CGI.unescapeHTML(field_param[:label])
      field_param[:label] = CGI.escapeHTML(Sanitize.clean(value, Sanitize::CustomConfig::CONTENT_FIELD_WHITELIST)).html_safe
      field_param[:field_options][:content_name] = RailsFullSanitizer.sanitize(field_param[:field_options][:content_name])
    else
      field_param[:label] = RailsFullSanitizer.sanitize(field_param[:label])
    end
    field_param[:placeholder] = RailsFullSanitizer.sanitize(field_param[:placeholder]) if field_param[:placeholder].present?
    field_param[:placeholder] = "#{field_param[:placeholder]} " if Account.current.v2_prod? && class_name.eql?('Itil::ItTaskField') && field_param[:default]
    field_param[:hint] =  RailsFullSanitizer.sanitize(field_param[:hint]) if field_param[:hint].present?
    customize_param_hook(field_param)
    if field_param[:position].blank? || field_param[:position] != field_position
      field_param[:position] = field_position
      field_param[:action] ||= "update".freeze
    end
    customize_name_hook field_param
    customize_param field_param
    # Handling the deleted fields.
    return unless field_param[:action] == "delete".freeze
    field_param[:deleted] = true
    field_param[:field_class] = "delete-#{field_param[:id]}"
    # Handle date fields.
    # field_param[:field_type] = "custom_date_time".freeze if field_param[:field_type] == "custom_date".freeze
    # field_param[:type] = class_name::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[field_param[:field_type].to_sym]
  end

  def fields_as_json(fields = nil)
    fields = active_fields(@form.fields) if(fields.blank? && @form.present?)
    fields&.map { |field| field_as_json(field) } || []
  end

  def field_as_json(field)
    field.field_options['conditions'] = deserialize_conditions(field) if field.type == 501 || field.type == 502
    if(field.has_section?)
      field.fields.each do |section_field|
        field_as_json(section_field)
      end
    end
    field.as_json
  end

  def get_fields_count(custom_fields, klass)
    field_types = get_field_types_map(klass)
    field_data_group = custom_fields.group_by { |field| field.field_type }.symbolize_keys
    hsh = {}
    field_data_group.each do |key, value|
      if key.eql?(:custom_text) || key.eql?(:custom_url)
        total_length = field_data_group[:custom_text].length + field_data_group[:custom_url].length
        hsh[:custom_text] = hsh[:custom_url] = field_types[key].to_i - total_length
      elsif key.eql?(:custom_big_number)
        hsh[:custom_number] = field_types[:custom_number].to_i - field_data_group[key].length
      else
        hsh[key] = field_types[key].to_i - value.length
      end
    end
    hsh.reverse_merge!(field_types)
  end

  # Builds a map of field_type => column_limits
  # Can be overridden to support CUSTOM_FIELD_DB_COLUMN_TYPE_OVERRIDES
  def get_field_types_map(klass)
    klass::FS_CUSTOM_LEGACY_FIELD_TYPES.each_with_object({}) do |arr, hsh|
      field_type = arr[0]
      db_column_type = get_field_db_column_type(field_type, arr[1], klass)
      # rubocop:disable Cop/CopDisableFinder, Naming/VariableNumber
      hsh[field_type] = (db_column_type.eql?(:varchar_255) || db_column_type.eql?(:text)) ? klass::CUSTOM_BLOB_DB_COLUMNS[db_column_type][0][:column_limits] : klass::CUSTOM_DB_COLUMNS[db_column_type][:column_limits]
      # rubocop:enable Cop/CopDisableFinder, Naming/VariableNumber
    end
  end

  # Returns the db_column_type for a given field_type
  # Can be overridden to check CUSTOM_FIELD_DB_COLUMN_TYPE_OVERRIDES first
  def get_field_db_column_type(field_type, default_db_column_type, klass)
    default_db_column_type
  end

  def deserialize_conditions(custom_field)
    conditions = custom_field.field_options.dig('conditions')
    conditions = conditions.instance_of?(String) ? JSON.parse(conditions) : []
    if conditions.is_a?(Hash)
      conditions.each do |_k, user_conditions|
        sanitize_cond_names(user_conditions)
      end
    else
      sanitize_cond_names(conditions)
    end
  end

  def sanitize_cond_names(conditions)
    conditions.each do |condition|
      Sharding.run_on_replica do
        case condition['name']
        when 'department_id'
          department = account.departments.find_by(id: condition['value'])
          condition['display_name'] = department&.name
        end
      end
    end
  end
  def customize_param_hook(field_param)
  end

  def customize_name_hook(field_param)
    field_param[:name] = nil if field_param[:id].nil?
  end

  def customize_param(field_param)
    # override if necessary
  end

  def account
    @current_account ||= Account.current
  end
end
