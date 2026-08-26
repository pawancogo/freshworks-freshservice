# frozen_string_literal: true
class Catalog::RequestItemsFieldValidation < ApiValidation
  include FormService::Attachment::ValidationHelper

  attr_reader :field_param_name, :desanitized_names, :default_attachments, :custom_field_attachments

  validate :field_attachments

  def initialize(field_request_params, fields, default_field_names = [], support_portal = false, options = {})
    @journey_validator = options[:journey_validator]
    sanitized_params = sanitize_field_names(field_request_params)
    super(sanitized_params, nil, false)
    @params = sanitized_params
    @support_portal = support_portal
    @all_field_names = default_field_names
    @field_param_mapping  = {}
    @field_param_name = {}
    initialize_attachments(options[:attachments])
    validate_field_type(fields)
    @params.permit(*(@all_field_names))
  end

  def validate_field_type(fields)
    fields.each do |field|
      next if @support_portal && !field.requester_can_edit? && !field.formula_field?
      map_param_name(field)
      validate_section_fields(field) if field.has_section? && @params[api_name(field)]
      validate_nested_fields(field, field.formatted_nested_choices) if field.nested_fields
      validate_field(field, field.required)
    end
  end

  private

  def map_param_name(field, nested = false)
    @field_param_name[field.api_name(nested)] = field.name
    @all_field_names << api_name(field)
  end

  def validate_nested_fields(field, choice_hash)
    parent_field_name = api_name(field)
    field.nested_fields.each do |sub_field|
      nested = !Current.private_api? # nested is passed as false for private API to handle the duplicate nested field names.
      map_param_name(sub_field, nested)
      possible_choices = choice_hash.present? ? choice_hash[@params[parent_field_name]] : {}
      parent_field_name = api_name(sub_field, true)
      next if possible_choices.nil?
      required = field.required ? nested_required(field, sub_field) : false
      validate_field(sub_field, required, :custom_dropdown, possible_choices)
      choice_hash = possible_choices
    end
  end

  def nested_required(field, sub_field)
    parent_field = sub_field.level.eql?(2) ? field : field.nested_fields.first
    mapped_choices = Hash[parent_field.choices.map { |choice| [choice.value, choice.dependent_ids[:choice]] }] # Example: {category_1: [sub_1, sub_2], category_2: []}
    mapped_choices[@params[api_name(parent_field)]].present?
  end

  def validate_section_fields(field)
    dep_field_ids = field.fetch_opted_choice(@params[api_name(field)])
    dep_field_ids.each do |id|
      next unless id # this has been done because there some times nil ids come in the results
      fld = field.fetch_sec_field_by_id(id)
      validate_field_type([fld]) if fld
    end
  end

  def sanitize_params(field, field_type)
    @params[api_name(field)] = @params[api_name(field)].to_i
  end

  def validate_field(field, required = false, field_type = nil, possible_choices = nil)
    field_type ||= field.field_type.to_sym
    return if [:custom_multi_select_dropdown, :custom_multi_lookup, :custom_lookup_bigint].include?(field_type) && @support_portal
    sanitized_name = api_name(field)
    singleton_class.send(:attr_accessor, sanitized_name)
    validation_hash = {}
    sanitize_params(field, field_type) if [:custom_number].include?(field_type) && @support_portal

    # Handle custom_attachment differently for public vs private API
    if field_type == :custom_attachment && @params.key?(sanitized_name)
      # Get appropriate validation rules based on API type
      validation_hash = custom_attachment_validation_hash
    elsif @params.key?(sanitized_name)
      # For all other field types, use standard rules
      validation_hash = Catalog::ApiItemConstants::FIELD_TYPE_VS_DATATYPE[field_type].dup
    end

    validate_field_attachment_limit(field, validation_hash, sanitized_name) if Account.current.itsm_sr_new_fields? && field_type == :custom_attachment
    is_dropdown_fields = [:custom_dropdown, :nested_field, :custom_multi_select_dropdown]
    choices = validate_field_choices(field, validation_hash, possible_choices) if is_dropdown_fields.include?(field_type) && (@params.key?(sanitized_name) || required )
    validation_hash[:required] = is_dropdown_fields.include?(field_type) ? (choices.present? && required) : required
    singleton_class.public_send(:validates, sanitized_name.to_sym, validation_hash)
    @desanitized_names[sanitized_name] = field.api_name
  end

  def custom_attachment_validation_hash
    return Catalog::ApiItemConstants::FIELD_TYPE_VS_DATATYPE[:custom_attachment].dup if private_api? || @support_portal || @journey_validator
    Catalog::ApiItemConstants::FIELD_TYPE_VS_DATATYPE_PUBLIC_API[:custom_attachment].dup
  end

  def validate_field_choices(field, validation_hash, possible_choices)
    choices = choice_values(field, possible_choices)
    validation_hash[:custom_inclusion] = choices.present? ? { message: 'not_included' } : { message: 'should_be_blank' }
    validation_hash[:custom_inclusion][:in] = choices
    return choices
  end

  def choice_values(field, possible_choices)
    return field.choices.map(&:id) if field.field_type == 'custom_multi_select_dropdown' && @journey_validator

    choices = possible_choices || field.choices.map(&:value)
    ParamsHelper.hash_like?(choices) ? choices.keys : choices
  end

  # To avoid conflicts with the default variables we use. Eg. class, errors, params etc.
  def sanitize_field_names(field_request_params)
    @desanitized_names = {}

    return field_request_params if @journey_validator
    field_request_params.transform_keys do |k|
      "#{k}_#{Account.current.id}"
    end
  end

  # Sanitized API name
  def api_name(field, nested = false)
    return field.name if @journey_validator

    formatted_name = field.api_name(nested)
    "#{formatted_name}_#{Account.current.id}"
  end
end
