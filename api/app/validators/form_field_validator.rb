# frozen_string_literal: true
class FormFieldValidator < ActiveModel::EachValidator
  include BasicFieldTypeValidations
  include FieldValidationHelper
  attr_accessor(*ATTRS)
  def validate(record)
    attributes.each do |attribute|
      @values = record.read_attribute_for_validation(attribute) # Sample Format: {"employee_name"=>"daga agag", "employee_email_address"=>"test@fd.com" }
      next if record.errors[attribute].present? || (@values.nil? && options[:allow_nil]) || (@values.blank? && options[:allow_blank])
      reset_attr_accessors
      assign_options(attribute)
      # get all validatable custom fields
      @custom_fields = proc_to_object(@validatable_custom_fields, record)
      @validation_context = proc_to_object(options[attribute][:validation_context], record)
      validate_custom_fields(record)
    end
  end

  protected

  def validate_custom_fields(record)
    @custom_fields.each do |custom_field|
      validate_field(record, custom_field)
    end
  end

  def validate_field(record, custom_field)
    @current_field = custom_field
    field_name = @current_field.name # assign field name
    value = @values.dig(field_name) # assign value
    @is_required = @current_field.send(@required_attribute.to_sym) # find if the field is required
    @current_field_defined = key_exists?(field_name) # check if the field is defined for required validator
    @field_options = custom_field.try(:field_options)
    return unless validate?(record, field_name) # check if it can be validated
    record.singleton_class.send(:attr_accessor, field_name)
    record.instance_variable_set("@#{field_name}", value) if @current_field_defined
    validate_each(record, field_name, value) if record.errors[field_name].blank?
  end

  def validate_each(record, attribute, _values)
    method = method_name
    if respond_to?(method, true)
      send(method, record, attribute)
    else
      NewRelic::Agent.notice_error(StandardError.new("Validation Method #{method} is not present for the #{current_field.field_type} - #{current_field.name} - #{current_field.class}"))
    end
  end

  def validate_custom_dropdown(record, field_name)
    CustomInclusionValidator.new(options.merge(attributes: field_name, in: @current_field.choices_list, allow_nil: !@is_required, required: @is_required)).validate(record)
    return unless @current_field.has_section?
    @current_field.section_for(@values.dig(field_name)).each do |section_field|
      validate_field(record, section_field)
    end
  end
  alias_method :validate_custom_multi_select_dropdown, :validate_custom_dropdown

  def validate_custom_dropdown_dependent(record, field_name)
    @nested_field_choices = @current_field.nested_choices
    CustomInclusionValidator.new(options.merge(attributes: field_name, in: @nested_field_choices.keys, allow_nil: !@is_required, required: @is_required)).validate(record)
    parent_value = @values.dig(field_name)
    @current_field.nested_fields.each do |nested_child|
      field_name = nested_child.name
      record.singleton_class.send(:attr_accessor, field_name)
      value = @values.dig(field_name)
      record.instance_variable_set("@#{field_name}", value)
      choices = get_choice(parent_value)
      CustomInclusionValidator.new(options.merge(attributes: field_name, in: choices, allow_nil: !@is_required , required: @is_required)).validate(record)
      parent_value = value
    end
    @nested_field_choices = nil
  end

  def get_choice(parent_value)
    list = (@nested_field_choices[parent_value] || [])
    if ParamsHelper.hash_like?(list)
      @nested_field_choices = list
      list = list.keys
    end
    list
  end

  def validate_custom_date_time(record, field_name)
    date_only = @field_options['date_only'] == 'true'
    date_options = construct_options(attributes: field_name, allow_nil: !@is_required, only_date: date_only, required: @is_required)
    DateTimeValidator.new(date_options).validate(record)
  end

  def validate_custom_lookup_bigint (record, attribute)
    record.errors.add(attribute, message: :blank, code: :missing_field) and return  unless record.read_attribute_for_validation(attribute)
    return if validate_value(current_field.field_options, false, record.read_attribute_for_validation(attribute), true, @lookup_source_attribute_mapping, nil, lf_options(current_field))
    record.errors.add(attribute, I18n.t('activerecord.errors.messages.invalid_field_value', field: current_field.label, entity: record.class))
  end
  alias_method :validate_custom_multi_lookup, :validate_custom_lookup_bigint

  def lf_options(field)
    return {} unless LookupFields::Constants::USER_LOOKUP_DATASOURCES.include?(field.data_source)
    { only_active: true } # employee_offboarding/onboarding have only create action. So no need to specify the action here.
  end

  def key_exists?(key)
    @values && @values.key?(key)
  end

  def validate?(record, field_name)
    @is_required || record.instance_variable_get("@#{field_name}_set")
  end

  # construct options hash for diff validators
  def construct_options(custom_options)
    options.merge(custom_options)
  end
end
