class HashValidator < ApiValidator
  def validate_each
    validate_hash
  end

  def validate_each_value
    validate_hash
  end

  def validate_hash
    valid_options = options.except(*record.class.send(:_validates_default_keys), *:nested_field)
    # the delimiter could be a proc (eg: SatisfactionRatingValidation) in
    # some cases. So the proc has to be invoked for those cases.
    valid_options = call_block(delimeter) if delimeter and delimeter.is_a? Proc
    valid_options.keys.each do |nested_field|
      validations = valid_options[nested_field]
      validations.each do |key, args|
        validator_options = {
          attributes: attribute.to_sym
        }
        validator_options[:nested_field] = @options[:nested_field].present? ? @options[:nested_field].to_s + +"." + nested_field.to_s : nested_field
        validator_options.merge!(args) if ParamsHelper.hash_like?(args)
        custom_validator = ValidationHelper.custom_validator_class_mapping[key]
        if custom_validator
          validator = custom_validator.new(validator_options)
          element_value = value.fetch(nested_field, ApiConstants::VALUE_NOT_DEFINED)
          validator.validate_value(record, element_value)
        else
          raise DefaultValidatorNotImplementedError,
                  "API Validators are developed to provide enhanced error
                  messages and custom_codes to the users for clear understanding.
                  Validations that are possible in default validators
                  can be achieved using the API Validators, as a result
                  API Validators wont support the default ones.
                  Please extend if you have such requirement."
        end
      end
    end
  end

  def delimeter
    options[:validatable_fields_hash]
  end

  private

    def skip_validation?
      super || !ParamsHelper.hash_like?(value)
    end
end
