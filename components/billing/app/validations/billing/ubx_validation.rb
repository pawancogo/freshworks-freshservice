# frozen_string_literal: true
class Billing::UbxValidation < ApiValidation
  attr_reader :type, :account_id, :organisation_id, :payload, :content

  validates :type, data_type: {rules: String}, required: { allow_nil: false, message: :missing_field}, custom_length: { maximum: ApiConstants::TAG_MAX_LENGTH_STRING, minimum: 1, message: :too_long_too_short }, presence: true, on: :process_event
  validates :organisation_id, required: true, custom_numericality: { only_integer: true, greater_than: 0, ignore_string: :allow_string_param}, on: :process_event
  validates :account_id, custom_numericality: { only_integer: true, greater_than: 0, ignore_string: :allow_string_param}, on: :process_event, if: :account_id
  validates :payload, :content,  required: true,  data_type: {rules: Hash}, on: :process_event

  def skip_hash_params_for_parameters
    %w[payload content]
  end
end
