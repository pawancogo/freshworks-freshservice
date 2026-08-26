# frozen_string_literal: true
class AgentRoleValidation < ApiValidation
  attr_accessor :roles, :id, :workspace_id, :workspace_ids

  CHECK_PARAMS_SET_FIELDS = %w(roles).freeze

  validates :roles, data_type: { rules: Array }
  validates :roles, data_type: { rules: Array, required: true, allow_blank: true }, on: :map_workspace_roles
  validates :roles, custom_absence: { message: :agent_roles_error, code: :inaccessible_field }, if: -> { id && User.current.id == id }
  validates :workspace_id, data_type: { rules: Integer }, unless: -> { Account.current.msp_client_acl? }
  validates :workspace_ids, data_type: { rules: Array, allow_nil: true}
  validate :check_workspace_ids_for_role, if: -> { Account.current.msp_client_acl? }
  validate :check_advanced_access_control_enabled, if: -> { roles.present? && !Account.current.advanced_access_control_enabled? }
  validate :check_roles_format, if: -> { roles.present? && errors['roles'].blank? }

  def initialize(request_params, item = nil, from_import = false)
    user = item.user if item
    @from_import = from_import
    super(request_params, user)
  end

  def check_advanced_access_control_enabled
    return unless @roles.is_a?(Array) && @roles.any? { |role| ParamsHelper.hash_like?(role) && role[:assignment_scope] == User::TOKEN_MAPPING_BY_KEY[:spec_g] }
    error_obj = { message: :require_feature_for_attribute, code: :inaccessible_field, attribute: :roles,
                  nested_field: :assignment_scope, feature: :advanced_access_control }
    errors.add(:roles, error_obj)
  end

  def check_roles_format
    valid_scopes = User::SCOPE_MAPPING_BY_TOKEN.keys
    role_ids = Set.new()
    admin_role_ids = Account.current.roles.where(name: User::ENTIRE_HELPDESK_ROLES).ids
    executive_insights_role_id = Account.current.roles.find_by(name: Itil::RolesConstants::EXECUTIVE_INSIGHTS_ROLE_NAME, default: true)&.id
    @roles.each do |role|
      error_obj = {message: :datatype_mismatch, code: :datatype_mismatch, expected_data_type: 'Hash'}
      unless ParamsHelper.hash_like?(role)
        errors.add(:roles, error_obj) unless errors.added?(:roles, error_obj)
        next
      end
      valid_formats = check_mandatory_role_attributes(role)

      if valid_formats[:role_id]
        if !WorkspaceStrategies::Helpers::Agent.fetch('duplicate_role_id?', role_ids, role, @from_import)
          error_obj = {message: :invalid_roles_combination, code: :invalid_value, nested_field: :role_id}
          errors.add(:roles, **error_obj) unless errors.added?(:roles, error_obj)
        elsif check_play_god_role_mapping(role)
          error_obj = {message: :invalid_play_god_role, code: :invalid_value, nested_field: :role_id}
          errors.add(:roles, **error_obj)
        else
          error_obj = {message: :invalid_scope_for_admin_role, code: :invalid_value, nested_field: :role_id, list: role[:assignment_scope]}
          errors.add(:roles, error_obj) if admin_role_ids.include?(role[:role_id]) && role[:assignment_scope] != 'entire_helpdesk'
        end
        if executive_insights_role_id && role[:role_id] == executive_insights_role_id && role[:assignment_scope] != 'entire_helpdesk'
          error_obj = {message: :invalid_scope_for_executive_insights_role, code: :invalid_value, nested_field: :role_id, list: role[:assignment_scope]}
          errors.add(:roles, **error_obj)
        end
      end

      if valid_formats[:assignment_scope] && valid_scopes.exclude?(role[:assignment_scope])
        error_obj = {message: :not_included, nested_field: :assignment_scope, list: "#{User::SCOPE_MAPPING_BY_TOKEN.keys.join(', ')}"}
        errors.add(:roles, error_obj) unless errors.added?(:roles, error_obj)
      end

      if role[:assignment_scope] == User::TOKEN_MAPPING_BY_KEY[:spec_g] && valid_formats[:groups]
        if role[:groups].empty?
          error_obj = {message: :blank, nested_field: :groups}
          errors.add(:roles, error_obj) unless errors.added?(:roles, error_obj)
        elsif role[:groups].all? { |group| !(group.is_a?(Numeric) && group > 0) }
          error_obj = {message: :datatype_mismatch, nested_field: :groups, expected_data_type: 'Positive Integer', code: :datatype_mismatch}
          errors.add(:roles, error_obj) unless errors.added?(:roles, error_obj)
        end
      end
    end
  end

  # This check is common for import and public api to restrict roles with admin_task privilege from added to workspace
  def check_play_god_role_mapping(role)
    return false if private_api? || role[:workspace_id] == Workspace::GLOBAL_WORKSPACE_DISPLAY_ID || Account.current.workspaces.single_workspace_mode
    return Account.current.roles.select { |role| role.privilege?(:admin_tasks) }.map(&:id).include?(role[:role_id])
  end

  def check_mandatory_role_attributes(role)
    valids = {role_id: false, assignment_scope: true, groups: false}
    if !role.key?(:role_id)
      error_obj = {message: :missing_field, nested_field: :role_id, code: :missing_field}
    elsif !(role[:role_id].is_a?(Numeric) && role[:role_id] > 0)
      error_obj = {message: :datatype_mismatch, nested_field: :role_id, expected_data_type: 'Positive Integer', code: :datatype_mismatch}
    else
      valids[:role_id] = true
    end
    errors.add(:roles, error_obj) if !errors.added?(:roles, error_obj) && !valids[:role_id]

    if !role.key?(:assignment_scope)
      error_obj = {message: :missing_field, code: :missing_field, nested_field: :assignment_scope}
      errors.add(:roles, error_obj) unless errors.added?(:roles, error_obj)
      valids[:assignment_scope] = false
    end
    if role[:assignment_scope] == User::TOKEN_MAPPING_BY_KEY[:spec_g] && !role.key?(:groups)
      error_obj = {message: :groups_mandatory_for_assignment_scope, code: :missing_field, nested_field: :groups}
    elsif role[:assignment_scope] == User::TOKEN_MAPPING_BY_KEY[:spec_g] && role.key?(:groups) && !role[:groups].is_a?(Array)
      error_obj = {message: :datatype_mismatch, expected_data_type: 'Array', code: :datatype_mismatch, nested_field: :groups}
    elsif User::ACCESS_CONTROL_SCOPES.include?(role[:assignment_scope]) && role.key?(:groups)
      error_obj = {message: :groups_invalid_for_assignment_scope, code: :invalid_value, nested_field: :groups}
    else
      valids[:groups] = true
    end
    errors.add(:roles, error_obj) if !errors.added?(:roles, error_obj) && !valids[:groups]
    valids
  end

  def check_workspace_ids_for_role
    invalid_roles = []
    invalid_workspace_included_roles = []
    @roles.each do |role|
      invalid_roles << role[:role_id] unless role[:workspace_ids].is_a?(Array)
      invalid_workspace_included_roles << role[:role_id] if invalid_roles.blank? && role[:workspace_ids].include?(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID) && role[:workspace_ids].length > 1
    end
    errors.add(:roles, {message: :datatype_mismatch_in_roles, role_ids: invalid_roles, nested_field: :workspace_ids, expected_data_type: 'Array', code: :datatype_mismatch_in_roles}) and return false if invalid_roles.present?
    errors.add(:roles, :invalid_workspace_ids_in_roles, role_ids: invalid_workspace_included_roles, nested_field: :workspace_ids) and return false if invalid_workspace_included_roles.present?
  end
end
