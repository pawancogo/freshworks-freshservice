module Import::EmployeeOnboarding::ImportMethods
	include Support::EmployeeOnboarding::ImportHelper
  include LookupFields::HandlerMethods
  include Support::EmployeeOnboarding::RequestBuilderHelper
  include Import::DropdownValueNormalizer
	MANDATORY_FIELDS = FormService::EmpOnboardingConstants::REQUEST_DATA_FIELDS

  def build_csv_content
    @fields = ActiveSupport::JSON.decode(@fields)
    load_form_items(true)
    @items = ActiveSupport::JSON.decode(@items.to_json)

    CSVBridge.generate do |csv|
      field_labels = []

      @fields.each do |field|
        next if field['type'] == ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_static_rich_text] || field['type'] == ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_attachment]
        field_labels << construct_labels(field)
      end

      @items.each do |item|
        item_name = item["name"]
        field_labels << item_name
        item["fields"].each do |field|
          unless field['type'] == ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_static_rich_text]
            field_labels << construct_labels(field, item_name)

            # check for dynamic section and iterate fields
            if field['field_options']['isSection']
              field["fields"].each do |dyn_field|
	       next if dyn_field['type'] == ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_static_rich_text]
                field_labels << construct_labels(dyn_field, item_name)
              end
            end
          end
        end
      end
      csv << field_labels.flatten
    end
  end

  def construct_labels field, item_name=""
      field_labels =[]

      case field['type']
        # actual dropdown field with choices
        when ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_dropdown]
          field_labels << get_label(field, item_name)

          #dependent field
          if field['field_options'].key?("dependent")      
            level_1_field = field['fields'].first
            unless level_1_field.blank?
              field_labels << get_label(level_1_field, item_name)
            
              level_2_field = level_1_field['fields'].first
              field_labels << get_label(level_2_field, item_name) unless level_2_field.blank?
            end
          end
        else
          field_labels << get_label(field, item_name)
      end
      field_labels
  end

  def get_label field, item_name
    item_name.blank? ? field['label'] : "#{item_name}[#{field['label']}]"
    #label.concat("\n Choices: #{field['choices'].map{|c| c['value']}.uniq.join("/")}") # Not required for now
  end

	def set_failed_item(field, error_val, item_name = '', options = {})
    label = field.is_a?(String) ? field : get_label(field, item_name)
		@failed_items[label] = I18n.t(error_val, **options) if @failed_items[label].blank?
	end


	  def validate_fields
    # retrieve data from formserv
    @form_field_values = @params_hash[:employee_onboarding][:field_params]
    @fields = with_indifferent_access(@fields)
    validate_required_fields
    validate_actors
    construct_field_data # can we do this post item_validation as well?
  end

  # def initiator_data #get the field data input by user in each row
  #   construct_form_data(@form_field_data)
  # end

  def validate_items
    @item_fields = @params_hash[:employee_onboarding][:item_params]
    @item_data = {}

    # If kits enabled -> we require only items satisfying the conditionx
    fetch_kit_items(construct_form_data(@form_field_data))
    @items = with_indifferent_access(@items)

    # ERROR IF MANDATORY FIELDS ARE NOT PRESENT
    @items.each do |item_entry|
      item_id = item_entry['id'].to_s
      set_failed_item(item_entry['name'], 'activerecord.errors.messages.empty') if @mandatory_item_ids.include?(item_id.to_i) && @item_fields[item_id.to_sym].try(:downcase) != "yes"
      # proceed processing this record if item is present in CSV
      if @item_fields.key?(item_id.to_sym) && @item_fields[item_id.to_sym].try(:downcase) == "yes"
        @item_data[item_id] = []

        # store field info if item has fields
        item_entry['fields'].each do |field|
          field = field.as_json if field.is_a?(Catalog::ItemFormField) # kits enabled acc returns Field class
          value = @item_fields["#{item_id}.#{field['name']}".to_sym]
          value = value&.split(",")&.reject(&:blank?)&.map(&:strip) if field['type'] == ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_multi_lookup]
          if value.blank? && item_entry[:prefillData].present?
            value = validate_prefill_item_data(item_id, field, item_entry[:prefillData], item_entry['name'])
          else
            validate_item_data item_id, field, value, item_entry['name']
          end
          value = (@ms_value || []) if field['type'] == ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_multi_select_dropdown]
          value = validate_date_format(field, value, item_entry['name']) if field['type'] == ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_date_time] && value.present?
          #check for dynamic sections and iterate the fields in it one by one
          if field['field_options'].key?('isSection')
            @item_data[item_id] << field_data(field, value, item_id).merge({:options=> 'dynamic',:options_meta => []})
            # Use normalized comparison to handle HTML-encoded choice values
            level_1_field = find_matching_choice(field["choices"], value)
            if level_1_field.present? and level_1_field["dependent_ids"].present?
              level_1_field["dependent_ids"]["field"].each {|dpdt_field|
                level_2_field = field['fields'].find{|h| h["id"] == dpdt_field}
                if level_2_field.present? and level_2_field['name'].present?
                  value = @item_fields["#{item_id}.#{level_2_field['name']}".to_sym]
                  value = value&.split(",")&.reject(&:blank?)&.map(&:strip) if level_2_field['type'] == ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_multi_lookup]
                  if value.blank? && item_entry[:prefillData].present?
                    value = validate_prefill_item_data(item_id, level_2_field, item_entry[:prefillData], item_entry['name'])
                  else
                    validate_item_data item_id, level_2_field, value, item_entry['name']
                  end
                  value = (@ms_value || []) if level_2_field['type'] == ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_multi_select_dropdown]
                  value = validate_date_format(level_2_field, value, item_entry['name']) if level_2_field['type'] == ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_date_time] && value.present?
                  @item_data[item_id].last[:options_meta] << field_data(level_2_field, value, item_id)
                end
              }
            end
          else
            @item_data[item_id] << field_data(field, value, item_id)
          end
        end
      end
    end
  end

  # rubocop:disable Metrics/PerceivedComplexity
  def validate_prefill_item_data(item_id, field, prefill_data, item_name = "")
    prefill_field_hash = prefill_data.detect { |pf_field| pf_field[:name] == field['name'] }
    prefill_value = prefill_field_hash[:value] if prefill_field_hash.present?
    set_failed_item(field, 'activerecord.errors.messages.empty', item_name) and return if field['required'] && prefill_value.blank?
    if field['type'] == ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_checkbox]
      (prefill_value == 'selected') ? 'true' : 'false'
    elsif field['type'] == ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_text] || field['type'] == ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_paragraph]
      prefill_value
    else
      type_validations(field, prefill_value, item_id, item_name, true, prefill_field_hash)
    end
  end
  # rubocop:enable Metrics/PerceivedComplexity

  def validate_item_data(item_id, field, value, item_name = "")
    set_failed_item(field, 'activerecord.errors.messages.empty', item_name) if field['required'] && value.blank?
    type_validations(field, value, item_id, item_name)
  end

  def construct_field_data
    @form_field_data = []
    @actor_field_data = []
    @fields.each do |field|
      field_data = get_onb_field_data(field)
      @form_field_data << field_data
      @actor_field_data << field_data if field['name'].gsub('actor_', '').to_i != 0
    end

  end

  def type_validations(field, value, item_id = nil, item_name = "", prefill = false, prefill_field_hash = {})
    return unless value.present?
    case field['type'] 
    when ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_checkbox]
      validate_checkbox(field, value, item_name)
    when ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_dropdown] 
      validate_dropdowns(field, value, item_id, prefill, prefill_field_hash, item_name)
    when ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_number], ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_big_number]
      validate_number(field, value, prefill, item_name)
    when ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_decimal]
      validate_decimal(field, value, prefill, item_name)
    when ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_lookup_bigint], ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_multi_lookup]
      validate_lookup_field(field, value, prefill, item_name)
    when ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_multi_select_dropdown]
      validate_multiselect_dropdown(field, value, prefill, item_name)
    end
  end

  # rubocop:disable Metrics/PerceivedComplexity, Metrics/CyclomaticComplexity
  def field_data(field, value, item_id = nil)
    param = {id: field['id'], name: field['name'], label: field['label'], type: field['type']}
    param[:parentId] = item_id.to_i if item_id

      if field['field_options'].key?("dependent")
        param[:options] = "dependent"
        param[:options_meta] = []

        l1_field = field['fields'].first
        if l1_field
          param[:options_meta] << {id: l1_field['id'], name: l1_field['name'], label: l1_field['label'], type: l1_field['type'], value: @l1_val }
        end
        
        l2_field = l1_field['fields'].first
        if l2_field
          param[:options_meta] << {id: l2_field['id'], name: l2_field['name'], label: l2_field['label'], type: l2_field['type'], value: @l2_val }
        end
      end

      # split the date information for backend
      if field['type'] == ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_date_time]
        param[:skip_parse] = true
        param[:options] = "date_only" if field['field_options'].key?("date_only")
      end

      if lookup_fields.include?(field['type'])
        param[:field_options] =  field['field_options']
        data_source = field['field_options']['data_source']
        data_source = data_source.to_i unless bo_lookup_datasource?(data_source)
        param[:datasource] = data_source
        if FormService::EmpOnboardingConstants::LOOKUP_SOURCE_ATTRIBUTE_MAPPING.keys.include?(DATA_SOURCES_TOKEN_BY_KEY[data_source])
           value = transform_lookup_values(data_source, value)
        end
        value = ((value&.is_a?(String) && value&.include?(',')) ? value&.split(',')&.map(&:to_i) : value)
      end
      param[:value] = ((value&.is_a?(Array)) ? value : value.try(:to_s))
      param
  end
  # rubocop:enable Metrics/PerceivedComplexity, Metrics/CyclomaticComplexity

  def get_onb_field_data(field)
    field_value = get_field_value_and_validate(field)
    field_data_hash = transform_for_multiselect(field, field_data(field, field_value))
    if field.dig('field_options', 'isSection')&.to_bool
      field_data_hash.merge!({options: 'dynamic', options_meta: []})
      section_info = JSON.parse(field['field_options']['section_info'])
      section_field_map = field['fields'].index_by { |field| field['id'] }
      # Use normalized comparison to handle HTML-encoded section choice values
      selected_section = section_info.detect { |section| section_choice_matches?(section['sectionChoices'], field_value) }
      section_fields = section_field_map.values_at(*selected_section&.dig('sectionFields')).compact
      section_fields.each do |section_field|
        section_value = get_field_value_and_validate(section_field)
        section_field_data = field_data(section_field, section_value)
        field_data_hash[:options_meta] << transform_for_multiselect(section_field, section_field_data)
      end
    end
    field_data_hash
  end

  def validate_lookup_field(field, value, prefill, item_name = "")
    unless validate_value(field['field_options'], false, value, true, FormService::EmpOnboardingConstants::LOOKUP_SOURCE_ATTRIBUTE_MAPPING)
      if prefill
        value = nil
        set_failed_item(field, 'activerecord.errors.messages.empty', item_name) if field['required']
      else
        set_failed_item(field, "js_translations.employee_onboarding.lookup_validation_failed", item_name)
      end
    end
    value
  end

  def lookup_fields
    [ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_lookup_bigint], ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_multi_lookup]]
  end

  def sanitizable_field_types
    [ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_text], ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_dropdown], ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_paragraph]]
  end

  def escape_input_value(val)
    CGI.escapeHTML(val) rescue val
  end

  def validate_checkbox(field, value, item_name = "")
    set_failed_item(field, 'activerecord.errors.messages.incorrect_checkbox_value', item_name) if value.present? && %w(true false).exclude?(value.downcase)
    value
  end

  def validate_decimal(field, value, prefill = false, item_name = "")
    if value.match(/[^0-9.]/) || value.to_f.to_s.match(/\d{9}\.|\.\d{3}/)
      if prefill
        value = nil
        set_failed_item(field, 'activerecord.errors.messages.empty', item_name) if field['required']
      else
        set_failed_item(field, 'activerecord.errors.messages.incorrect_format', item_name)
      end
    end
    value
  end

  def validate_number(field, value, prefill = false, item_name = "")
    if value.match(/[^0-9.]/)
      if prefill
        value = nil
        set_failed_item(field, 'activerecord.errors.messages.empty', item_name) if field['required']
      else
        set_failed_item(field, 'activerecord.errors.messages.incorrect_format', item_name)
      end
    end
    value
  end

  def validate_date_format(field, value, item_name = "")
    begin
        sys_date_format = @current_account.date_type(:default_system_format)
        import_format = DATE_FORMAT_FOR_RESQUE[@date_format.to_i]
        date = DateTime.strptime(value, import_format).strftime(sys_date_format)
        date_only = field['field_options']["date_only"].to_s == "true"
        return date_only ? Time.parse("#{date} #{FsTimeFormat.time_format_mappings[:set_midnight]}").to_fs(:db) : Time.zone.parse("#{date} #{value.split[1]}").to_fs(:db)
    rescue Exception => e
      set_failed_item(field, 'activerecord.errors.messages.date_format_incorrect', item_name)
    end
  end

  def get_nested_field_val(item_id, field, field_choices, prefill = false, prefill_field_hash = {})
    if prefill
      if prefill_field_hash.present?
        dependent_fields = prefill_field_hash.dig(:nested_rules)
        dependent_field_hash = dependent_fields.detect { |pf_field| pf_field[:name] == field['name'] }
        field_val = dependent_field_hash[:value] if dependent_field_hash.present?
        # Use normalized comparison to handle HTML-encoded choice values
        field_val = nil unless dropdown_value_included?(field_choices, field_val)
      end
    else
      field_val = item_id ? @item_fields["#{item_id}.#{field['name']}".to_sym] : escape_input_value(@form_field_values[field['name'].to_sym])
    end
    field_val
  end

  # rubocop:disable Metrics/PerceivedComplexity, Metrics/CyclomaticComplexity
  def validate_dropdowns(field, value, item_id = nil, prefill = false, prefill_field_hash = {}, item_name = "")
    if value.present? && !dropdown_choice_matches?(field['choices'], value)
      value = nil
      set_failed_item(field, 'activerecord.errors.messages.empty', item_name) and return if prefill && field['required']
      set_failed_item(field, 'activerecord.errors.messages.dropdown_choices_incorrect', item_name) and return if !prefill
    end
    if field['field_options'].key?("dependent")
      @l1_val = @l2_val = nil
      dependent_choices = nested_choices field
        level_1_field = field['fields'].first
        return if level_1_field.blank?
        # Use normalized hash fetch to handle HTML-encoded choice keys (e.g., A&amp;B vs A&B)
        level_0_choices = normalized_hash_fetch(dependent_choices, value)
        @l1_val = get_nested_field_val(item_id, level_1_field, level_0_choices&.keys || [], prefill, prefill_field_hash)
        set_failed_item(level_1_field, 'activerecord.errors.messages.empty', item_name) if level_1_field['required'] && @l1_val.blank?
        set_failed_item(level_1_field, 'activerecord.errors.messages.incorrect_level1_choices', item_name) and return if !prefill && @l1_val.present? && !dropdown_value_included?(level_0_choices&.keys, @l1_val)
        level_2_field = level_1_field['fields'].first
        return if level_2_field.blank?
        level_1_choices = normalized_hash_fetch(level_0_choices, @l1_val) if @l1_val.present?
        @l2_val = get_nested_field_val(item_id, level_2_field, level_1_choices || [], prefill, prefill_field_hash) if @l1_val.present?
        set_failed_item(level_2_field, 'activerecord.errors.messages.empty', item_name) if level_2_field['required'] && @l2_val.blank?
        set_failed_item(level_2_field, 'activerecord.errors.messages.incorrect_level2_choices', item_name) if !prefill && @l2_val.present? && (@l1_val.blank? || !dropdown_value_included?(level_1_choices, @l2_val))
    elsif field.dig('field_options', 'isSection')&.to_bool
      section_info = JSON.parse(field['field_options']['section_info'])
      section_field_map = field['fields'].index_by { |field| field['id'] }
      section_info.each do |section|
        section_fields = section_field_map.values_at(*section['sectionFields']).compact
        # Use normalized comparison to handle HTML-encoded section choice values
        if section_choice_matches?(section['sectionChoices'], value)
          section_fields.each do |section_field|
            section_field_value = get_field_value_and_validate(section_field)
            set_failed_item(section_field, 'activerecord.errors.messages.empty') if @form_field_values.key?(section_field['name'].to_sym) && custom_required?(section_field) && section_field_value.blank?
          end
        else
          validate_invalid_section(section_fields, field, value)
        end
      end
    end
    value
  end
  # rubocop:enable Metrics/PerceivedComplexity, Metrics/CyclomaticComplexity

  # rubocop:disable Metrics/PerceivedComplexity, Metrics/CyclomaticComplexity
  def validate_multiselect_dropdown(field, value, prefill = false, item_name = "")
    @ms_value = []
    set_failed_item(field, 'activerecord.errors.messages.empty', item_name) if field['required'] && value.blank?
    return if value.blank?
    choices_id = field['choices'].map { |choice| choice['id'] }
    if prefill
      @ms_value = value
    else
      # Build normalized choices hash to handle HTML-encoded values (e.g., A&amp;B vs A&B)
      choices_hash = build_normalized_choices_hash(field['choices'])
      field_value = value&.split(",")&.reject(&:blank?)&.map(&:strip)
      field_value.each { |val| @ms_value << (choices_hash[val] || -1) }
    end
    is_invalid = !(@ms_value - choices_id).empty?
    @ms_value.delete(-1)
    if is_invalid
      @ms_value = []
      set_failed_item(field, 'activerecord.errors.messages.empty', item_name) and return if prefill && field['required']
      set_failed_item(field, 'activerecord.errors.messages.dropdown_choices_incorrect', item_name) and return if !prefill
    end
    @ms_value
  end
  # rubocop:enable Metrics/PerceivedComplexity, Metrics/CyclomaticComplexity
  def validate_required_fields
    custom_required_fields.each { |required_f| set_failed_item(required_f, 'activerecord.errors.messages.empty') if @form_field_values[required_f['name'].to_sym].blank? }
  end

  def custom_required_fields
    @fields.select do |field|
      # Skip custom_attachment fields if eob_attachment_field is enabled; Bulk CSV import doesn't support images, requiring public URLs, so,..
      custom_required?(field)
    end
  end

  def custom_required?(field)
    field['deleted'] == false && field['custom'] && field['required'] && (field['type'] != ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_attachment])
  end

  def validate_actors # validate active actors presence
    active_users = current_account.employee_onboarding_form.active_users
    active_users.each do |active_user|
      next if active_user[:id].eql?(FormService::EmpOnboardingConstants::INITIATOR)
      actor_field = @form_field_values["actor_#{active_user[:id]}".to_sym]
      set_failed_item(active_user[:name], 'activerecord.errors.messages.empty') if actor_field.blank?
    end
  end

  def nested_choices field
    level_2 = field['fields'].first
    level_3 = level_2['fields'].first

    field['choices'].inject({}) do |h,key|
      h[key['value']] =  choices_by_id(level_2,key['dependent_ids']['choice']).inject({}) do |sub_hash, sub_c|
        sub_hash[sub_c['value']] = choices_by_id(level_3,sub_c['dependent_ids']['choice']).collect { |i_c| i_c['value'] }
        sub_hash
      end
      h
    end
  end 

  def choices_by_id field, dep_ids
      field ? (field['choices'].select {|choice| dep_ids.include?(choice['id']) }) : []
  end

  def with_indifferent_access(array_of_hashes)
    array_of_hashes.each_with_object([]) { |elem, res| res << HashWithIndifferentAccess.new(elem) }
  end

  def validate_invalid_section(fields, parent_field, parent_value)
    fields.each do |field|
      next if @unmapped_fields.include?(field['name']&.to_sym)
      set_failed_item(field['name'], 'activerecord.errors.messages.section_field_absence_check_error', '', {field: parent_field['label'], value: parent_value}) if get_field_value(field).present?
    end
  end

  def get_field_value_and_validate(field)
    value = get_field_value(field)
    type_validations(field, value)
    if field['type'] == ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_date_time] && value.present?
      value = validate_date_format(field, value)
    end
    value
  end

  def get_field_value(field)
    value = sanitizable_field_types.include?(field['type']) ? escape_input_value(@form_field_values[field['name'].to_sym]) : @form_field_values[field['name'].to_sym]
    value = value&.split(',')&.reject(&:blank?)&.map(&:strip) if field&.dig('type').eql?(ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_multi_lookup]) && value&.include?(',')
    value = [] if field.dig('type').eql?(ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_attachment])
    value
  end

  def transform_for_multiselect(field, field_data)
    if field['type'] == ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_multi_select_dropdown]
      field_data[:value] = @ms_value if field_data[:value].present? && @ms_value.present?
    elsif field['type'] == ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_multi_lookup]
      field_data[:value] = field_data&.dig(:value) if field_data&.dig(:value).is_a?(Array)
    end
    field_data
  end
end
