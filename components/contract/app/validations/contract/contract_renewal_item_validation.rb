# frozen_string_literal: true

class Contract::ContractRenewalItemValidation < FilterValidation
  attr_accessor :item_name, :pricing_model, :count, :comments, :cost

  validates :item_name, :comments,
            data_type: { rules: String, allow_nil: true },
            custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING, message: :too_long }
  validates :cost,
            custom_numericality: { only_integer: false, greater_than: -1, less_than: (max_deci_val = Cmdb::CmdbConstants::MAX_DECIMAL_VAL),
            custom_message: :max_number_exceeded, message_options: { max_value: max_deci_val - 0.01 }, ignore_string: :allow_string_param }
  validates :count,
            custom_numericality: { only_integer: true, greater_than: -2 , less_than: Contract::ContractConstants::MAX_COUNT_VALUE,
            custom_message: 'it should be a number >= 0 or -1 for unlimited', message_options: { max_value: Contract::ContractConstants::MAX_COUNT_VALUE - 1 }, ignore_string: :allow_string_param }
  validates :pricing_model,
            data_type: {rules: String },
            custom_inclusion: { in: Contract::ContractConstants::PRICING_MODEL_KEYS_BY_TOKEN.keys.map { |val| val.to_s } }, allow_nil: false
  validate :validate_count, if: -> { count == -1 }

  def initialize(request_params, item = nil, allow_string_param = true)
    super(request_params, item, allow_string_param)
  end

  def remove_validated_attributes(keys)
    keys.each do |key|
      remove_instance_variable("@#{key}")
    end
  end

  def validate_count
    return if errors[:count].present?
    errors.add(:count, :invalid_unlimited_count) if pricing_model && (pricing_model.eql? 'per_unit') && (count.eql? -1)
  end
end
