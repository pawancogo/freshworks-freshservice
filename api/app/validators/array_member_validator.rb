# frozen_string_literal: true
# It can be used in the following way:
# validates :array_data, array_member: { target: { 0 => :custom_validator_method, 1 => { custom_inclusion: { in: [1, 2, 3] } } } }
# The above one validates an array(array_data) with two elements. The first element is validated by custom_validator_method and the second element is validated by custom_inclusion.
# So, when there is a need of validation each array value in separate way, then this validator can be used.
# Especially, when the array is a nested array and dropdown values with ID and Value.
class ArrayMemberValidator < ApiValidator
  def validate_each
    raise 'invalid options' unless options[:target].is_a?(Hash)
    valid_options = options.except(*record.class.send(:_validates_default_keys), *:nested_field)
    valid_options[:target].each do |index, arg|
      validate_member(index, arg)
    end
  end

  def validate_member(index, arg)
    element_value = value[index]
    nested_field = (nested_field_name ? nested_field_name : '') + "[#{index}]"
    # proc can be added if needed
    if arg.is_a?(Symbol)
      record.send(arg, attribute, nested_field, element_value) if record.respond_to?(arg)
    elsif ParamsHelper.hash_like?(arg)
      arg.each do |key, target_args|
        call_custom_validator(element_value, nested_field, key, target_args)
      end
    end
  end

  private

  def call_custom_validator(element_value, nested_field, key, args)
    validator_options = { attributes: attribute, nested_field: nested_field }
    validator_options.merge!(args) if ParamsHelper.hash_like?(args)
    validator_class = ValidationHelper.custom_validator_class_mapping[key] || ValidationHelper.default_validator_class_mapping(key)
    validator = validator_class.new(validator_options)
    validator.validate_value(record, element_value)
  end

  def skip_validation?
    super || !value.is_a?(Array)
  end

  def validate_each_value
    validate_each
  end
end
