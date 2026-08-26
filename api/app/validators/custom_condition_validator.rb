class CustomConditionValidator < ApiValidator
  attr_reader :condition_value_array

  def validate(record)
    attributes.each do |attribute|
      @condition_value_array = options[:value] || []
      @internal_values = {array: true}
      @record = record
      @attribute = attribute
      record.error_options[attribute] ||= {}
      validate_multiple_values
    end
  end

  def validate_multiple_values
    record_error if  condition_value_array.blank? || (validate_choice).any?
  end

  def validate_choice
    @condition_value_array - inclusion_list
  end

  def message
    @condition_value_array.present? ? :not_included_list : :should_not_be_blank
  end

  def inclusion_list
    @inclusion_list ||= call_block(delimiter)
  end

  def delimiter
    options[:in] || options[:within]
  end

  def custom_error_options
    error_options = {}
    error_options.merge!(list: validate_choice[0..2].map(&:to_s).uniq.join(','))
    error_options
    end
end
