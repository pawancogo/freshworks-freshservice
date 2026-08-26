# frozen_string_literal: true

class EmailConfigFilterQueryHashValidation < ApiValidation
  attr_reader :condition, :operator, :value

  validates :condition, required: true, data_type: { rules: String }, custom_inclusion: { in: EmailConfigFilterConstants::CONDITION_TYPES }
  validates :operator, required: true, data_type: { rules: String }, custom_inclusion: { in: EmailConfigFilterConstants::OPERATORS_LIST }
  validates :value, required: true
  validates :value, data_type: { rules: 'Boolean' }, if: -> { boolean_supported_condition? }

  private

  def boolean_supported_condition?
    EmailConfigFilterConstants::BOOLEAN_SUPPORTED_CONDITIONS.include?(condition)
  end
end
