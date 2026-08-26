# frozen_string_literal: true
class DepartmentValidation < ApiValidation
  attr_accessor :id, :name, :description, :head_id, :prime_user_id, :workspace_id, :custom_fields, :domain_names
  validates :name, required: true, data_type: { rules: String }, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING }
  validates :description, data_type: { rules: String, allow_nil: true }
  validates :head_id,:prime_user_id, data_type: { rules: Integer, allow_nil: true}
  validates :custom_fields, data_type: { rules: Hash }
  validates :domain_names, data_type: {rules: Array}
  validates :custom_fields, custom_field: { custom_fields: {
    validatable_custom_fields: proc { Account.current.department_form_from_cache.custom_non_dropdown_fields },
    required_attribute: :required_for_agent,
    ignore_string: :allow_string_param
  }
  }
  CHECK_PARAMS_SET_FIELDS  = ( %w( custom_fields ) ).freeze
  def initialize(request_params, item, allow_string_param = false)
    super(request_params, item, allow_string_param)
    fill_custom_fields(request_params, item.custom_field) if item.try(:custom_field).present?
  end
end