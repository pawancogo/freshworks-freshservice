# frozen_string_literal: true
class AgentDepartmentValidation < ApiValidation
  attr_accessor :department_users_attributes, :department_head

  CHECK_PARAMS_SET_FIELDS = %w(department_users_attributes department_head).freeze

  validate :check_department_users_attributes
  validates :department_head, inclusion: { in: [true, false] }
  validate :check_department_head, unless: -> { errors['department_users_attributes'].present? }

  def initialize(request_params, item = nil)
    user = item.user if item
    super(request_params, user)
  end

  def check_department_users_attributes
    errors.add(:department_users_attributes, 'Check the format of department_users_attributes') unless department_users_attributes.present? && ParamsHelper.hash_like?(department_users_attributes) && department_users_attributes.key?(:department_id)
  end

  def check_department_head
    return if department_head.eql?(false)
    errors.add(:department_head, 'Department head should be false, when user is not part of any department') if department_users_attributes[:department_id].strip.blank?
  end
end
