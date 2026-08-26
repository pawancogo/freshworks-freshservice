# frozen_string_literal: true
class RoleValidation < ApiValidation
  attr_accessor :role_type, :privilege_list

  CHECK_PARAMS_SET_FIELDS = %w(role_type).freeze

  validates :role_type, presence: true, if: -> { @action == :create }
  validates :role_type, custom_inclusion: { in: proc { Role::ESM_PERMISSIBLE_TYPES } }, if: -> { @action == :create }
  validates :role_type, custom_absence: { allow_nil: false }, if: -> { @action == :update }
  validates :privilege_list, data_type: { rules: Array, required: true }, if: -> { @action == :create && Account.current.er_restrict_empty_role? }
  validates :privilege_list, data_type: { rules: Array }, if: -> { @action == :update && @request_params.key?(:privilege_list) && Account.current.er_restrict_empty_role? }
  validate :privilege_mappings, if: -> { Account.current.freddy_copilot_addon? && (privilege_list & Helpdesk::Roles::CO_PILOT_ONLY_PRIVILEGES.map(&:to_s)).present? }
  validate :validate_privilege_list

  def initialize(request_params, item = nil, options = {})
    @action = options[:action]
    @item = item
    @request_params = request_params
    allow_string_param = options[:allow_string_param] || false
    super(request_params, item, allow_string_param)
  end

  private

  def privilege_mappings
    current_abilities = @item&.abilities || []
    errors.add(:privilege, :role_operation_not_supported) if !(current_abilities.include?(:freddy_co_pilot) || privilege_list.include?('freddy_co_pilot'))
  end

  def existing_privileges_empty?
    @item&.abilities&.empty?
  end

  def update_without_privilege_list?
    @action == :update && !@request_params.key?(:privilege_list)
  end

  def validate_privilege_list
    return if errors[:privilege_list].any? || !Account.current.er_restrict_empty_role?
    return validate_update_without_privilege_list if update_without_privilege_list?

    validate_privilege_list_content
  end

  def validate_update_without_privilege_list
    errors.add(:privilege_list, I18n.t('validation.role_privileges_cannot_be_empty')) if existing_privileges_empty?
  end

  def validate_privilege_list_content
    privileges = privilege_list.reject(&:blank?)
    if privileges.empty?
      errors.add(:privilege_list, I18n.t('validation.role_privileges_cannot_be_empty'))
    elsif (privileges.map(&:to_sym) & PRIVILEGES_BY_NAME).empty?
      errors.add(:privilege_list, I18n.t('validation.role_privileges_all_invalid'))
    end
  end
end
