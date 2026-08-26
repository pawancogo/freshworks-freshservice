# frozen_string_literal: true
class ApiCabValidation < ApiValidation
  attr_accessor :name, :description, :add_members, :remove_members
  validates :name, data_type: { rules: String, required: true }
  validates :name, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING }
  validates :add_members, data_type: { rules: Array , allow_nil: true}, array: { custom_numericality: { only_integer: true, greater_than: 0 } }
  validates :remove_members, data_type: { rules: Array , allow_nil: true}, array: { custom_numericality: { only_integer: true, greater_than: 0 } }
  validates :description, data_type: { rules: String, allow_nil: true }
  validate :member_param_max_limit, if: -> { add_members.present? || remove_members.present? }

  def member_param_max_limit
    [:add_members, :remove_members].each do |param_name|
      next unless send(param_name) && send(param_name).size > ApiConstants::MAX_BULK_ITEMS
      errors.add(param_name, :bulk_api_limit_exceed, resource: param_name, current: send(param_name).size, max: ApiConstants::MAX_BULK_ITEMS)
    end
  end
end
