# frozen_string_literal: true
class CustomFieldValidator < ActiveModel::EachValidator
  include LookupFields::HandlerMethods
  include EmailParserUtil

  ATTRS = [:current_field, :parent, :is_required, :required_attribute, :closure_status, :custom_fields, :current_field_defined, :nested_fields, :category_fields, :attribute, :section_field_mapping, :default]
  attr_accessor(*ATTRS)
  NAME_MAPPING = { 'ticket_type' => 'type' }.freeze

  def validate(record)
    attributes.each do |attribute|
      Thread.current[:lookup_validation] = true
      values = record.read_attribute_for_validation(attribute)
      Thread.current[:lookup_validation] = nil
      next if record.errors[attribute].present? || (values.nil? && options[:allow_nil]) || (values.blank? && options[:allow_blank])
      reset_attr_accessors
      assign_options(attribute)

      # find if fields are required based on status
      @closure_status = proc_to_object(@required_based_on_status, record)

      # get all validatable custom fields
      @custom_fields = proc_to_object(@validatable_custom_fields, record)
      @multi_select = proc_to_object(@validatable_multi_select_fields, record)
      @lookup_fields = proc_to_object(@validatable_lookup_fields, record)

      @custom_fields = @custom_fields.concat(@multi_select).concat(@lookup_fields)
      @required_attribute = proc_to_object(@required_attribute, record)
      @section_field_mapping = proc_to_object(@section_field_mapping, record)
      @request_params = proc_to_object(@request_params, record)
      @module_record = record

      @validation_context = call_method(options[attribute][:validation_context], record)
      validate_si_fields_for_journeys(record) if record.respond_to?(:additional_data)

      @custom_fields.each do |custom_field|
        if custom_field.field_type == :custom_date
          @only_date = record.is_a?(ContactValidation) || record.is_a?(AgentValidation) || record.is_a?(DepartmentValidation) || record.is_a?(Contract::ContractValidation)
        end
        @current_field = custom_field
        field_name = custom_field.name # assign field name
        value = values.try(:[], custom_field.name) # assign value
        # || custom_field.section_field?)
        @parent =  (nested_child? custom_field)? get_parent(values) : {} # get parent if nested_field for computing required
        @is_required = (nested_child? custom_field)? false : required_field?(record, values) # find if the field is required
        @current_field_defined = key_exists?(values, field_name) # check if the field is defined for required validator
        next unless validate?(record, field_name, values) # check if it can be validated
        record.class.send(:attr_accessor, field_name)
        record.instance_variable_set("@#{field_name}", value) if @current_field_defined
        absence_validator_check(record, field_name, values)
        if(custom_field.is_a?(Itil::ChangeField) && custom_field&.multi_select_field? && !@attribute.eql?(:custom_field_via_mapping_with_category)) && record.errors[field_name].blank?
          validate_ms_choice_data_type(record, field_name)
        elsif ((custom_field.is_a?(Helpdesk::TicketField) || custom_field.is_a?(Itil::ChangeField) || custom_field.is_a?(Itil::ItTaskFormField)) && custom_field.all_lookup_field?) && record.errors[field_name].blank?
          handle_journey_task_ms_lookup(record, custom_field, field_name, value)
          safe_send("validate_#{custom_field.field_type}_choices", record, field_name)
          validate_bo_multi_select_lookup_limit(record, custom_field, value)
          validate_lookup_field(record, custom_field, value, values) if record.errors[field_name].blank?
        else
          validate_each(record, field_name, value) if record.errors[field_name].blank?
        end
      end
    end
  end

  def validate_each(record, attribute, _values)
    method = method_name
    if respond_to?(method, true)
      send(method, record, attribute)
    else
      warn :"Validation Method #{method} is not present for the #{current_field.field_type} - #{current_field.inspect}"
    end
  end

  private

  def journey_task?(record)
    record.respond_to?(:task_parent_mod) && record.task_parent_mod.eql?('journey_task')
  end

    # Validate the form fields for service items to be created as part of journeys
    def validate_si_fields_for_journeys(record)
      additional_data = record.additional_data
      service_items = additional_data[:service_items] if additional_data.is_a?(Hash)
      return if service_items.nil?

      unless service_items.is_a?(Hash)
        record.errors.add('service_items', 'Invalid input data')
        return
      end

      service_items.each do |field_key, field_hashes| # key => Task form field, value => service item hashes
        field_hashes.each do |item|
          # Fetch the catalog item to validate and validate
          catalog_item = Catalog::Item.find_by(display_id: item[:item_id]) # Fetch the catalog item to validate
          request_item_validator = Catalog::RequestItemsValidation.new(
            ActionController::Parameters.new(item.except(:item_id)), catalog_item, record.item.user, false, nil, { journey_validator: true }
          )
          request_item_validator.valid?
          # Validate the lookup values to accept only the valid values
          catalog_item.fields.each do |field|
            validate_lookup_field(record, field, item[:custom_fields][field.name], item) if field.lookup_field? || field.multi_lookup_field?
          end
          if request_item_validator.errors.any?
            exclude_si_mandatory_errors_with_br(request_item_validator, catalog_item) if RequestStore.store[:si_br_present]
            record.errors.add(field_key, request_item_validator.errors.full_messages.join(', ')) if request_item_validator.errors.any?
          end
        end
      end
    end

    # Mirrors Catalog::MandatoryItemFieldValidator — when active BRs exist for an item,
    # skip mandatory field validation since BRs may un-mandate those fields client-side.
    def exclude_si_mandatory_errors_with_br(validator, catalog_item)
      return unless catalog_item.business_rules.where(state: BusinessRules::Constants::STATE[:active]).exists?
      mandatory_error_types = %w[missing_field blank]
      validator.item_field_name_error.each do |_item_id, errors|
        errors.each do |error|
          next unless mandatory_error_types.include?(error[:error_value].to_s)

          validator.errors.delete(error[:error_key])
        end
      end
    end

    def handle_journey_task_ms_lookup(record, custom_field, field_name, value)
      return unless value.nil?
      return unless journey_task?(record)
      return unless custom_field.respond_to?(:multi_lookup_field?) && custom_field.multi_lookup_field?

      record.instance_variable_set("@#{field_name}", [])
    end

    # Required to validate custom lookup choices data type
    def validate_custom_lookup_choices(record, field_name)
       numericality_options = construct_options(force_allow_string: true, attributes: field_name, allow_nil: !@is_required, required: @is_required)
       CustomNumericalityValidator.new(numericality_options).validate(record)
    end

    alias_method :validate_custom_lookup_bigint_choices, :validate_custom_lookup_choices

    def validate_custom_attachment(record, field_name)
      array_options = construct_options(force_allow_string: true, attributes: field_name, rules: Array, allow_nil: !@is_required, required: @is_required)
      DataTypeValidator.new(array_options).validate(record)

      field_value = record.send(field_name)
      return if field_value.nil?
      record.errors.add(field_name, :invalid_attachement_ids) if Account.current.itil_attachments.where(id: field_value).count != field_value.size
    end

    # Required to validate custom multi lookup choices data type
    def validate_custom_multi_lookup_choices(record, field_name)
      array_options = construct_options(force_allow_string: true, attributes: field_name, rules: Array, required: @is_required)
      DataTypeValidator.new(array_options).validate(record)
    end

    # Required for MS field data type validation
    def validate_ms_choice_data_type(record, field_name)
      array_options = construct_options(ignore_string: :allow_string_param, attributes: field_name, rules: Array, required: @is_required)
      DataTypeValidator.new(array_options).validate(record)
    end
    # Required validator for string field based on condition
    def validate_custom_text(record, field_name)
      string_options = construct_options(ignore_string: :allow_string_param, attributes: field_name, rules: String, required: @is_required, allow_nil: !@is_required)
      DataTypeValidator.new(string_options).validate(record)
      CustomLengthValidator.new(options.merge(attributes: field_name, maximum: ApiConstants::MAX_LENGTH_STRING)).validate(record)
    end

    # Required validator for string field based on condition
    def validate_custom_paragraph(record, field_name)
      string_options = construct_options(ignore_string: :allow_string_param, attributes: field_name, rules: String, required: @is_required, allow_nil: !@is_required)
      DataTypeValidator.new(string_options).validate(record)
      CustomLengthValidator.new(options.merge(attributes: field_name, maximum: ApiConstants::MAX_LENGTH_TEXT)).validate(record) if @validate_custom_paragraph_size
    end

    # Numericality validator for number field
    def validate_custom_number(record, field_name)
      common_options = { only_integer: true, attributes: field_name, allow_nil: !@is_required, required: @is_required }
      # In the case of custom number field the ember can not send morethan 16 digits integer number to BE due to browser limitation
      # so allowing to pass string data type instead of integer.
      if record.instance_variable_get('@allow_string_param_for_custom_number')
        common_options[:force_allow_string] = true
      else
        common_options[:ignore_string] = :allow_string_param
      end
      numericality_options = construct_options(common_options)
      CustomNumericalityValidator.new(numericality_options).validate(record)
    end
    alias_method :validate_custom_big_number, :validate_custom_number

    # Datatype validator for boolean field
    def validate_custom_checkbox(record, field_name)
      boolean_options = construct_options(ignore_string: :allow_string_param, attributes: field_name, rules: 'Boolean', required: @is_required)
      DataTypeValidator.new(boolean_options).validate(record)
    end

    def validate_custom_multi_select_checkbox(record, field_name)
      choices = proc_to_object(@multiselect_checkbox_choices, record)
      CustomInclusionValidator.new(options.merge(attributes: field_name, in: choices[field_name], allow_nil: !@is_required, required: @is_required)).validate(record)
    end

    # Numericality validator for decimal field
    def validate_custom_decimal(record, field_name)
      numericality_options = construct_options(force_allow_string: true, attributes: field_name, allow_nil: !@is_required, required: @is_required)
      CustomNumericalityValidator.new(numericality_options).validate(record)
    end

    # Inclusion validator for nested field level 0
    def validate_nested_field_level_0(record, field_name)
      choices = get_choices(record, field_name, nil, nil, 0)
      CustomInclusionValidator.new(options.merge(attributes: field_name, in: choices, allow_nil: !@is_required,  required: @is_required)).validate(record)
    end
    alias_method :validate_default_category_level_0, :validate_nested_field_level_0

    def validate_nested_field_level_1(record, field_name)
      choices = get_choices(record, field_name, nil, nil, 1)
      CustomInclusionValidator.new(options.merge(attributes: field_name, in: choices, allow_nil: !@is_required,  required: @is_required)).validate(record)
    end
    alias_method :validate_default_category_level_1, :validate_nested_field_level_1

    # Inclusion validator for nested field level 2
    # will not be validated if parent value (i.e., level 0 value) is nil
    def validate_nested_child_level_2(record, field_name)
      return unless @parent[:value]
      choices = get_choices(record, @parent[:name], @parent[:value], nil, 2)
      unless choices.nil?
        CustomInclusionValidator.new(options.merge(attributes: field_name, in: choices, allow_nil: !@is_required,  required: @is_required)).validate(record)
      end
    end
    alias_method :validate_category_child_level_2, :validate_nested_child_level_2

    def validate_nested_child_level_3(record, field_name)
      return unless @parent[:value] && @parent[:ancestor_value]
      choices = get_choices(record, @parent[:name], @parent[:value], @parent[:ancestor_value], 3)
      unless choices.nil?
        CustomInclusionValidator.new(options.merge(attributes: field_name, in: choices, allow_nil: !@is_required,  required: @is_required)).validate(record)
      end
    end
    alias_method :validate_category_child_level_3, :validate_nested_child_level_3

    # Inclusion validator for dropdown field
    def validate_custom_dropdown(record, field_name)
      choices = proc_to_object(@drop_down_choices, record)
      CustomInclusionValidator.new(options.merge(attributes: field_name, in: choices[field_name], allow_nil: !@is_required, required: @is_required)).validate(record)
    end

    def validate_custom_multi_select_dropdown(record, field_name)
      choices = proc_to_object(@multiselect_dropdown_choices, record)
      CustomInclusionValidator.new(options.merge(attributes: field_name, in: choices[field_name], allow_nil: !@is_required, required: @is_required)).validate(record)
    end

    def validate_bo_multi_select_lookup_limit(record, field, value)
      return if value.nil?
      return unless field.bo_lookup? && value.is_a?(Array)
      return unless value.size > Itil::BusinessObject::BoConstants::BO_MULTI_SELECT_MAX_VALUES
      field_name = field.respond_to?(:field_display_name) ? field.field_display_name : field.name
      record.errors.add(field.name, I18n.t('validation.multi_select_lookup_limit_exceeded',
                                           field_name: field_name,
                                           limit: Itil::BusinessObject::BoConstants::BO_MULTI_SELECT_MAX_VALUES))
    end

    def validate_lookup_field(record, field, value, attributes)
      cust_field = field.dup
      if field.data_source_label.eql?('assets') && !(journey_task?(record))
        lookup_condition = cust_field.field_options['conditions'] || []
        lookup_condition << { 'name' => 'workspace_id', 'operator' => 'is', 'value' => record.workspace_id }
        cust_field.field_options['conditions'] = lookup_condition
      end
      WorkspaceStrategies::Helpers::Lookup.fetch('handle_custom_field_conditions', cust_field, record)
      lf_parent_form_attributes = (Account.current.ticket_custom_lookup? && record.respond_to?(:module_type) && record.module_type.eql?('ticket')) ? attributes.merge(record.default_properties_hash).merge(@request_params) : attributes
      lookup_value = if journey_task?(record) && field.bo_lookup?
        validate_bo_lookup_field_value(cust_field, value)
      else
        validate_lookup_field_value(cust_field, value, lf_parent_form_attributes, lookup_options(field))
      end
      record.errors.add(field.name, I18n.t('validation.invalid_value')) unless lookup_value
    end

    def validate_bo_lookup_field_value(field, value)
      return true if value.nil?

      bo_lookup_value_array = value.is_a?(Array) ? value.map(&:to_i) : (value || nil).to_s.split(',').map(&:to_i)
      return false if bo_lookup_value_array.empty?

      records_data = fetch_bo_display_ids_by_values(field.field_options, bo_lookup_value_array)
      arrays_equal?(bo_lookup_value_array, records_data.map { |hash| hash[:id] })
    end

  def lookup_options(field)
    return {} unless LookupFields::Constants::USER_LOOKUP_DATASOURCES.include?(field.data_source)
    { only_active: @validation_context&.to_sym == :create }
  end

    # Format validator for url field
    def validate_custom_url(record, field_name)
      # REGEX is taken from jquery.validate.js
      format_options = construct_options(attributes: field_name, with: ApiConstants::URL_REGEX,  allow_nil: !@is_required, required: @is_required, accepted: 'valid URL')
      CustomFormatValidator.new(format_options).validate(record)
    end

    def validate_custom_phone_number(record, field_name)
      string_options = construct_options(ignore_string: :allow_string_param, attributes: field_name, rules: String, required: @is_required, allow_nil: !@is_required)
      DataTypeValidator.new(string_options).validate(record)
      CustomLengthValidator.new(options.merge(attributes: field_name, maximum: ApiConstants::MAX_LENGTH_STRING)).validate(record)
    end

    # Date validator for date field
    def validate_custom_date(record, field_name)
      date_options = construct_options(attributes: field_name, allow_nil: !@is_required, only_date: @only_date, required: @is_required)
      DateTimeValidator.new(date_options).validate(record)
    end
    alias_method :validate_custom_date_time, :validate_custom_date

    def absence_validator_check(record, field_name, values)
      if section_field? && !section_parent_present?(record, values)
        parent = section_parent_list.keys.first
        message_options = { field: parent_name_mapping(parent.to_s), value: parent_value(parent, record, values) }
        CustomAbsenceValidator.new(attributes: field_name, message: :section_field_absence_check_error, message_options: message_options).validate(record)
      end
    end

    def assign_options(attribute)
      @attribute = attribute
      @validatable_custom_fields = options[attribute][:validatable_custom_fields] || []
      @validatable_multi_select_fields = options[attribute][:validatable_multi_select_fields] || []
      @validatable_lookup_fields = options[attribute][:validatable_lookup_fields] || []
      @nested_field_choices = options[attribute][:nested_field_choices] || {}
      @category_field_choices = options[attribute][:category_field_choices] || {}
      @drop_down_choices = options[attribute][:drop_down_choices] || {}
      @multiselect_dropdown_choices = options[attribute][:multiselect_drop_down_choices] || {}
      @multiselect_checkbox_choices = options[attribute][:multiselect_checkbox_choices] || {}
      @section_field_mapping = options[attribute][:section_field_mapping] || {}
      @required_based_on_status = options[attribute][:required_based_on_status]
      @required_attribute = options[attribute][:required_attribute]
      @request_params = options[attribute][:request_params] || {}
      @validate_custom_paragraph_size = options[attribute][:validate_custom_paragraph_size]
    end

    # http://www.blrice.net/blog/2013/11/07/rails-validator-classes-and-instance-vars/
    # Resetting attr_accessors since Validator class being instantiated only once.
    def reset_attr_accessors
      ATTRS.each { |var| instance_variable_set("@#{var}", nil) }
    end

    def proc_to_object(proc, record = nil)
      proc.respond_to?(:call) ? proc.call(record) : proc
    end

    def call_method(method_name, record = nil)
      return unless method_name.is_a?(Symbol)
      record.respond_to?(method_name) ? record.send(method_name) : nil
    end

    # Get parent hash with name, ancestor_name, value , ancestor_value and required in case of nested_field
    def get_parent(values)
      ancestor = @custom_fields.detect { |x| x.id == @current_field.ticket_field_id }
      #if we increase the levels to more than 3 the below will break
      parent = @current_field.level == 2 ? ancestor : @custom_fields.detect { |x| x.ticket_field_id == @current_field.ticket_field_id && x.level == 2 if (nested_child? x) }
      parent && ancestor ? { name: ancestor.name, value: values.try(:[], parent.name), ancestor_value: values.try(:[], ancestor.name), required: (ancestor.required || (ancestor.required_for_closure && @closure_status)) } : {}
    end

    # required based on ticket field attribute or combination of status & ticket field attribute.
    def required_field?(record, values)
      # Should we have to raise exception or warn if current_field doen't respond to required_attribute?
      is_required = (@required_attribute && @current_field.send(@required_attribute.to_sym)) || (@closure_status && @current_field.required_for_closure)
      is_required ||= @parent[:required] if @parent.present?
      is_required = section_parent_present?(record, values) if is_required && section_field?
      is_required
    end

    def section_parent_present?(record, values)
      section_parent_list.any? { |parent_field, value_mapping| value_mapping.include?(parent_value(parent_field, record, values)) }
    end

    def section_parent_list
      @section_field_mapping ||= proc_to_object(options[@attribute][:section_field_mapping]) || {}
      @section_field_mapping[@current_field.id] || {}
    end

    def parent_value(parent_field, record, values)
      custom_field?(parent_field) ? values.try(:[], parent_field) : (record.instance_variable_get("@#{parent_field}_set") && record.send(parent_field))
    end

    def section_field?
      # To handle multi threading issue, we are safe handling the respond_to? and section_field? methods
      @current_field&.respond_to?(:section_field?) && @current_field&.section_field?
    end

    def parent_name_mapping(field)
      mapping = NAME_MAPPING[field] || custom_field?(field) || field
      mapping
    end

    def custom_field?(field)
      field.ends_with?("_#{Account.current.id}") ? ::Ticket::ApiTicketHelper.display_name(field) : nil
    end

    # should allowed to be validated upon satisfying any of the below conditions
    # 1. required field
    # 2. value present?
    # 3. nested parent field with children not set
    def validate?(record, field_name, values)
      if section_field? && @current_field_defined && section_parent_has_errors?(record, values)
        # Adding the below major_incident check, if ticket_type have section and major_incident feature present exclude orphan_child_validation
        return if section_parent_list.keys.first == "ticket_type" and Account.current.features_included?(:major_incident)
        section_field_orphan_child_validate?(record, field_name, values)
        return false
      end

      nested_field_values_present = (values.present? && !values.try(:[], field_name) && (nested_field? || nested_child?(@current_field) ) && !children_set_or_blank?(record, field_name, values))
      @is_required || record.instance_variable_get("@#{field_name}_set") || nested_field_values_present
    end


    def section_parent_has_errors?(record, values)
      section_parent_list.all? { |parent_field, value_mapping| record.errors[parent_field].present? || parent_value(parent_field, record, values).nil? }
    end

    def key_exists?(values, key)
      values.try(:key?, key).present?
    end

    def children_set_or_blank?(record, field_name, values)
      return true if (nested_child? @current_field) && (@current_field.level == 3)

      if (nested_child? @current_field) && (@current_field.level == 2)
        children = @custom_fields.select { |x| ( (nested_child? x) && x.level==3 && x.ticket_field_id == @current_field.ticket_field_id ) }
      else
        children = @custom_fields.select { |x| ( (nested_child? x) && x.ticket_field_id == @current_field.id ) } #|| (x.level == 3 && x.ticket_field_id == @current_field.ticket_field_id && x.id != @current_field.id) }
      end
      children.each do |child|
        next if values[child.name].blank?
        record.errors.add(field_name, :conditional_not_blank, child: child.name.ends_with?("_#{Account.current.id}") ? ::Ticket::ApiTicketHelper.display_name(child.name) : child.name) # we are explicitly calling decorator here, instead of handling this in the controller, in order to avoid unnecessary looping across all ticket fields.
        return true
      end
      true
    end

    def section_field_orphan_child_validate?(record, field_name, values)
      parent = section_parent_list.keys.first
      return if parent.nil?
      return unless values[parent].nil? && values.key?(field_name) && !values[field_name].blank?
      record.errors.add(parent, :conditional_not_blank, child: ::Ticket::ApiTicketHelper.display_name(field_name))
    end

    def method_name
      method = "validate_#{@current_field.field_type}"
      method += "_level_#{@current_field.level.to_i}" if ( nested_field? || (nested_child? @current_field) )
      method.freeze
    end

    def nested_field?
      ['nested_field', 'default_category'].freeze.include?(@current_field.field_type)
    end

    def nested_child? x
      (x.is_a? Helpdesk::NestedTicketField)? true : false
    end

    # construct options hash for diff validators
    def construct_options(custom_options)
      options.merge(custom_options)
    end

   # Get choices based on level, field name & parent value for nested fields
    def get_choices(record, field_name, parent_value, ancestor_value, level )
      if ApiConstants::DEFAULT_CATEGORY_FIELDS.include?(field_name.to_sym)
        @category_fields ||= proc_to_object(@category_field_choices, record) if @category_field_choices.present?
        temp_field = @category_fields
      else #normal custom fields
        @nested_fields ||= proc_to_object(@nested_field_choices, record) if @nested_field_choices.present?
        temp_field = @nested_fields
      end
      case level
      when 0, 1
        return temp_field[field_name.to_s].try(:keys)
      when 2
        return temp_field[field_name.to_s].try(:[], parent_value).try(:keys)
      when 3
        return temp_field[field_name.to_s].try(:[], ancestor_value).try(:[], parent_value)
      end
    end

end
