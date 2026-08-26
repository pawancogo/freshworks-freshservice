module FormFieldTestHelper

  def create_custom_field(type, opts = {})
    defaults = {
    		id: SecureRandom.hex(18),
        label: opts[:label_value] || 'custom'.concat((opts[:label] || type).to_s),
    		placeholder: "",
    		account_id: Account.current.id,
    		form_id: form.id,
    		default: false,
        required: false,
        field_options: {}
    }
    case type
    when :string
    	options = {
          type: field_class::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_text],
    			name: "cf_custom_string",
    			column_name: "cf_str01"
    	}
    when :text
    	options = {
          type: field_class::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_paragraph],
    			name: "cf_custom_text",
    			column_name: "cf_text01"
    	}
    when :dropdown
    	options = {
          type: field_class::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_dropdown],
    			name: "cf_dropdown",
    			column_name: "cf_number01"
    	}  
    when :bigint
        options = {
                type: field_class::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_big_number],
                name: "cf_custom_bigint",
                column_name: "cf_bigint01"
        }
    when :date
    	options = {
          type: field_class::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_date],
    			name: "cf_custom_date",
    			column_name: "cf_date01"
    	}
    when :decimal
    	options = {
          type: field_class::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_decimal],
    			name: "cf_custom_decimal",
    			column_name: "cf_decimal01"
    	}
    when :boolean
    	options = {
          type: field_class::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_checkbox],
    			name: "cf_custom_boolean",
    			column_name: "cf_boolean01"
    	}
    end
    options[:column_name] = convert_to_gf_col_name(options[:column_name]) if field_class_type_task?
    defaults.merge!(options.merge!(opts))
    vff = field_class.new(defaults)
    form.fields.push(vff)
    form.save!
  end

  def delete_custom_fields
    form.fields.delete_if { |field| field.custom }
    form.save!
  end

  def field_class
    Helpdesk::TimeSheetFormField
  end

  def get_a_custom_field(opts = {})
    {
      field_class_name => [
        construct_field_opts(opts)
      ].to_json
    }
  end

  def construct_field_opts(opts = {})
    {
      default: false,
      position: opts[:position] || 1,
      deleted: opts[:deleted] || false,
      required: opts[:required] || false,
      label: opts[:label] || Faker::Name.name,
      placeholder: opts[:placeholder] || 'Enter value for your custom field for unit test',
      type: opts[:type] || 1010,
      choices: opts[:choices] || [],
      fields: [],
      field_options: opts[:field_options] || {},
      custom: true
    }
  end

  def construct_field_limits(mod)
    arr = []
    timesheet_field_config = FormService::CustomFieldConfig::MODULE_CONFIG[mod]
    [:custom_db_columns, :custom_blob_db_columns].each do |col_type|
      timesheet_field_config[col_type].each do |field_type, _field_configs|
        next if (field_type == :varchar_255 || field_type == :text) && col_type == :custom_db_columns
        if field_type == :varchar_255 || field_type == :text
          field_limit = FormService::CustomFieldConfig::MODULE_CONFIG[mod][col_type][field_type].first[:column_limits]
        else
          field_limit = FormService::CustomFieldConfig::MODULE_CONFIG[mod][col_type][field_type][:column_limits]
        end
        arr << { type: type_to_field_mapping[field_type], field_limit: field_limit }
      end
    end
    arr
  end

  def type_to_field_mapping
    {
      varchar_255: field_class::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_paragraph],
      text: field_class::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_text],
      integer_11: field_class::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_dropdown],
      bigint: field_class::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_number],
      tiny_int_1: field_class::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_checkbox],
      decimal: field_class::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_decimal],
      date: field_class::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_date]
    }
  end

  def form
    raise StandardError.new("form method not defined in #{self.class.name}")
  end

  def field_class
    raise StandardError.new("field_class method not defined in #{self.class.name}")
  end

  def field_class_type_task?
    field_class.eql?(Itil::ItTaskFormField)
  end

  def convert_to_gf_col_name(col_name)
    col_name = 'g' + col_name[1..col_name.size] if col_name.is_a?(String)
    col_name
  end

  def field_id_by_name(field_name)
    form.find_field_by(:name, field_name)&.id
  end

  def delete_field_by_name(field_name)
    field_id = field_id_by_name(field_name)
    form.delete_field(field_id) if field_id
  end
end
