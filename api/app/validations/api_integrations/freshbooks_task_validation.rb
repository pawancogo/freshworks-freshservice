# frozen_string_literal: true
class ApiIntegrations::FreshbooksTaskValidation < ApiValidation
  attr_accessor :name, :billable

  validates :name, required: true, data_type: { rules: String }, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING }
  validates :billable, data_type: { rules: 'Boolean' }
end
