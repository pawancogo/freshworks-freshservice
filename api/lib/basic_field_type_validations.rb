module BasicFieldTypeValidations
  
  protected 
  # Format validator for url field
  def validate_custom_url(record, field_name)
    # REGEX is taken from jquery.validate.js
    format_options = construct_options(attributes: field_name, with: ApiConstants::URL_REGEX,  allow_nil: !@is_required, required: @is_required, accepted: 'valid URL')
    CustomFormatValidator.new(format_options).validate(record)
  end
  
  # Datatype validator for boolean field
  def validate_custom_checkbox(record, field_name)
    boolean_options = construct_options(ignore_string: :allow_string_param, attributes: field_name, rules: 'Boolean', required: @is_required)
    DataTypeValidator.new(boolean_options).validate(record)
  end
  
  # Required validator for string field based on condition
  def validate_custom_text(record, field_name)
    string_options = construct_options(ignore_string: :allow_string_param, attributes: field_name, rules: String, required: @is_required)
    DataTypeValidator.new(string_options).validate(record)
    CustomLengthValidator.new(options.merge(attributes: field_name, maximum: ApiConstants::MAX_LENGTH_STRING)).validate(record)
  end
  
  def validate_custom_number(record, field_name)
    numericality_options = construct_options(ignore_string: :allow_string_param, only_integer: true, attributes: field_name, allow_nil: !@is_required, required: @is_required)
    CustomNumericalityValidator.new(numericality_options).validate(record)
  end
  alias_method :validate_custom_big_number, :validate_custom_number
  
  def validate_custom_decimal(record, field_name)
    numericality_options = construct_options(force_allow_string: true, attributes: field_name, allow_nil: !@is_required, required: @is_required)
    CustomNumericalityValidator.new(numericality_options).validate(record)
  end
  
  # Required validator for string field based on condition
  def validate_custom_paragraph(record, field_name)
    string_options = construct_options(ignore_string: :allow_string_param, attributes: field_name, rules: String, required: @is_required)
    DataTypeValidator.new(string_options).validate(record)
  end
  
  def validate_custom_email(record,field_name)
    format_options = construct_options(attributes: field_name, with: ApiConstants::EMAIL_VALIDATOR,  allow_nil: !@is_required, required: @is_required, accepted: 'valid email address')
    CustomFormatValidator.new(format_options).validate(record)
  end
  
end