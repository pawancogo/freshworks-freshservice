# frozen_string_literal: true
class Software::ApplicationUserUsageValidation < FilterValidation
  attr_accessor :key, :value, :metric

  validates :key, :value, required: true
  validates :key, data_type: { rules: String }, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING, minimum: 1, message: :too_long_too_short }
  validates :value, data_type: { rules: Integer, message: :allowed_value_types }, custom_numericality: { allow_nil: false, only_integer: true, greater_than: -1 }, if: -> { value.respond_to?(:integer?) && value.integer? }
  validates :value, data_type: { rules: Array, message: :allowed_value_types }, custom_length: { maximum: 100, message: :max_usage_value }, array: { data_type: { rules: String }, custom_length: { maximum: 200, minimum: 1, message: :too_long_too_short }}, if: -> { !(value.respond_to?(:integer?) && value.integer?) }
  validates :metric, data_type: { rules: String, allow_nil: false }, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING, minimum: 1, message: :too_long_too_short }

  def initialize(request_params, item = nil, allow_string_param = true)
    super(request_params, item, allow_string_param)
  end

  def remove_validated_attributes(keys)
    keys.each do |key|
      remove_instance_variable("@#{key}")
    end
  end
end
