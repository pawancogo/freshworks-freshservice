# frozen_string_literal: true
class AgentWorkspaceRoleDelegator < BaseDelegator
  include Users::Helper
  validate :validate_workspace, :check_for_restricted_workspace, unless: -> { Account.current.msp_client_acl? }
  validate :validate_workspaces, :check_for_restricted_workspaces, if: -> { Account.current.msp_client_acl? }
  validate :validate_role_ids, if: -> { @role_ids && @roles.nil? }
  validate :validate_roles, if: -> { @roles && !Account.current.msp_client_acl? }
  validate :validate_multi_ws_roles, if: -> { @roles && Account.current.msp_client_acl? }
  validate_for_account :validate_itsm_roles, if: -> { @roles }, mode: :itsm
  validate_for_account :validate_msp_roles, if: -> { @roles }, mode: :msp
  validate_for_account :validate_roles_for_only_ws_manager, if: -> { @workspace && @roles && !Account.current.msp_client_acl? }, mode: :itsm
  validate_for_account :validate_multi_ws_roles_for_only_ws_manager, if: -> { @roles && Account.current.msp_client_acl? }, mode: :itsm
  validate_for_account :validate_user_workspace_ids, if: -> { Account.current.msp_client_acl? && !Current.private_api? }, mode: :msp

  def initialize(record, item = nil, current_user = nil, from_import = false)
    @roles = record[:roles]
    @member_of = record[:member_of]
    @observer_of = record[:observer_of]
    @workspace_id = record[:workspace_id]
    @workspace_ids = record[:workspace_ids]
    @user_workspace_ids = @workspace_ids || item.user.workspace_privileges.pluck(:workspace_id)
    @current_user = current_user
    @item = item
    @from_import = from_import

    # Extract workspace_ids during initialization
    @all_workspace_ids = Array(@roles).flat_map { |role| role[:workspace_ids] }.compact.uniq if Account.current.msp_client_acl?

    super(item.user)
  end

  private

  attr_reader :current_roles, :current_groups, :admin_roles, :data_roles

  def validate_workspace
    @workspace = Account.current.workspaces.where('state != ?', Workspace::ARCHIVED_STATE).find_by(display_id: @workspace_id)
    errors.add(:roles, message: :workspace_not_present, workspace_id: @workspace_id) and return if @workspace.nil?
  end

  def validate_workspaces
    @workspaces = []
    invalid_workspace_ids = []
    @all_workspace_ids.each do |workspace_id|
      workspace = Account.current.workspaces_from_cache_by_display_ids[workspace_id]
      if workspace.present?
        @workspaces.push(workspace)
      else
        invalid_workspace_ids.push(workspace_id)
      end
    end
    errors.add(:roles, message: :workspaces_not_present, workspace_ids: invalid_workspace_ids) and return if invalid_workspace_ids.present?
  end

  def validate_user_workspace_ids
    return if @workspace_id != Workspace::GLOBAL_WORKSPACE_DISPLAY_ID || @workspace_ids.nil?
    invalid_workspace_ids = @user_workspace_ids - [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, *@all_workspace_ids]
    errors.add(:roles, message: :agent_not_in_workspaces, workspace_ids: invalid_workspace_ids, nested_field: :workspaces) and return if invalid_workspace_ids.present?
  end

  def check_for_restricted_workspace
    return if @workspace.nil? || !@workspace.restricted?

    can_access = @current_user.privilege?(:manage_agents, nil, options: { workspace_id: @workspace_id })
    errors.add(:roles, message: :restricted_workspace, workspace_id: @workspace_id) unless can_access
  end

  def check_for_restricted_workspaces
    inaccessible_workspaces = []
    @workspaces.each do |workspace|
      next unless workspace.restricted?

      can_access = @current_user.privilege?(:manage_agents, nil, options: { workspace_id: workspace.display_id })
      inaccessible_workspaces << workspace.display_id unless can_access
    end
    errors.add(:roles, message: :restricted_workspaces, workspace_ids: inaccessible_workspaces) and return false if inaccessible_workspaces.present?
  end

  def validate_role_ids
    invalid_roles = @role_ids.map(&:to_i) - Account.current.roles.map(&:id)
    errors.add(:role_ids, message: :invalid_list, list: invalid_roles.join(', ')) if invalid_roles.present?
  end

  def validate_roles
    return if @workspace.nil?
    errors.add(:roles, message: :agent_not_in_workspace, workspace_id: @workspace_id, nested_field: :workspaces) and return if workspace_not_mapped?

    return false unless validate_common_role_attributes
    return false unless validate_single_workspace_business_agent_restrictions
    return false unless copilot_validations(current_roles)
    return false unless validate_group_mappings

    true
  end

  def validate_multi_ws_roles
    return false unless validate_workspaces_mapping
    return false unless validate_common_role_attributes
    return false unless validate_business_agent_restrictions
    return false unless copilot_validations(current_roles)
    return false unless validate_group_mappings

    true
  end

  def workspace_not_mapped?
    # below added a condition @roles.present?, when we need to remove the workspace parallelly need to remove corresponding roles. So, user won't be part of workspace but have to empty the roles.
    @user_workspace_ids.exclude?(@workspace_id) && @roles.present?
  end
  # In ITSM account, roles can only be added to a specific workspace, but data roles cant
  # be added to the global workspace
  def validate_itsm_roles
    if Account.current.msp_client_acl?
      validate_ws_data_roles
    else
      validate_single_ws_data_roles
    end
  end

  def validate_ws_data_roles
    invalid_data_roles = @roles.filter_map do |role|
      role[:role_id] if data_roles&.include?(role[:role_id]) && role[:workspace_ids].include?(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
    end
    errors.add(:roles, message: :data_role_in_account_level_scope, list: invalid_data_roles, nested_field: :workspace_id) if invalid_data_roles.present?
  end

  def validate_single_ws_data_roles
    return if @workspace_id != Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
    errors.add(:roles, message: :data_role_in_account_level_scope, list: data_roles.join(', '), nested_field: :workspace_id) if data_roles.present?
  end

  # when msp_client_acl? flag is on - In MSP account, admin roles can only be added to global workspace
  # when msp_client_acl? flag is off - In MSP account, both admin and data roles can only be added to global workspace
  def validate_msp_roles
    if Account.current.msp_client_acl?
      validate_ws_admin_roles
    else
      validate_single_ws_admin_roles
    end
  end

  def validate_ws_admin_roles
    invalid_admin_roles = @roles.filter_map do |role|
      role[:role_id] if admin_roles&.include?(role[:role_id]) && role[:workspace_ids].exclude?(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
    end

    errors.add(:roles, message: :admin_role_in_non_global_ws, list: invalid_admin_roles, nested_field: :workspace_id) if invalid_admin_roles.present?
  end

  def validate_single_ws_admin_roles
    return if @workspace_id == Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
    errors.add(:roles, message: :data_role_in_non_global_ws, nested_field: :workspace_id) if data_roles.present?
    errors.add(:roles, message: :admin_role_in_non_global_ws, nested_field: :workspace_id) if admin_roles.present?
  end

  def validate_role_presence(current_roles)
    # Roles do not exist
    invalid_roles = current_roles - Account.current.roles.ids
    errors.add(:roles, message: :invalid_list, list: invalid_roles.join(', '), nested_field: :role_id) and return false if invalid_roles.present?
    true
  end

  def validate_groups_presence_in_roles(all_groups, current_groups, mem_obs_groups)
    # Groups in roles object that does not exist
    current_groups = (current_groups - mem_obs_groups).uniq
    current_groups - all_groups
  end

  def validate_agent_group_mapping_in_roles(all_groups, current_groups, mem_obs_groups, workspace_id)
    # Groups that agent is not a member or observer of
    workspace_id = WorkspaceStrategies::Helpers::AgentGroup.fetch('workspace_id_for_groups', workspace_id)
    user_groups = (@member_of || @observer_of) ? mem_obs_groups : @item.member_observer_groups.where(workspace_id: workspace_id).pluck(:group_id)
    (current_groups - user_groups) & all_groups
  end

  # Validates if essential role ids of ws managers are not being removed. Adds error otherwise
  def validate_roles_for_only_ws_manager
    return if !@workspace.restricted?
    only_gatekeeper_workspaces = @item.only_gatekeeper_workspaces.map(&:display_id)
    return unless only_gatekeeper_workspaces.include?(@workspace_id)
    roles_to_be_assigned = @roles.map { |role |role[:role_id] }
    return if Workspaces::Managers::Base.can_be_a_manager?(@item.license_type.to_sym, roles_to_be_assigned)

    errors.add(:roles, message: :remove_roles_from_only_workspace_manager, agent_name: @item.name, workspace_name: @workspace.name, nested_field: :role_id)
  end

  def validate_multi_ws_roles_for_only_ws_manager
    only_gatekeeper_workspaces = @item.only_gatekeeper_workspaces.map(&:display_id)
    restricted_gatekeeper_workspaces = @workspaces.filter_map do |workspace|
      workspace.name if workspace.restricted? && only_gatekeeper_workspaces.include?(workspace.display_id)
    end
    return if restricted_gatekeeper_workspaces.blank?
    roles_to_be_assigned = @roles.map { |r| r[:role_id] }
    return if Workspaces::Managers::Base.can_be_a_manager?(@item.license_type.to_sym, roles_to_be_assigned)
    errors.add(:roles, message: :remove_roles_from_only_workspace_manager, agent_name: @item.name, workspace_name: restricted_gatekeeper_workspaces, nested_field: :role_id)
  end

  def copilot_validations(current_roles)
    if Account.current.freddy_copilot_addon? && !@item.user.roles.any? { |role| role if role.co_pilot_abilities? }
      data_roles = Account.current.roles.where(id: current_roles, role_type: Role::ROLE_TYPES[:data])
      data_roles.each do |data_role|
        next unless data_role.co_pilot_abilities?
        errors.add(:roles, message: :copilot_license_breached, nested_field: :role_id) and return false if Account.current.available_co_pilot_count.zero?
      end
    end
    true
  end

  def validate_common_role_attributes
    return false unless set_current_roles_and_groups

    invalid_scope_roles = @roles.filter_map do |role|
      role[:role_id] if role[:role_id].in?(admin_roles) && role[:assignment_scope] != 'entire_helpdesk'
    end
    errors.add(:roles, message: :admin_role_in_non_global_scope, list: invalid_scope_roles.join(', '), nested_field: :role_id) and return false if invalid_scope_roles.present?

    executive_insights_role_id = Account.current.roles.find_by(name: Itil::RolesConstants::EXECUTIVE_INSIGHTS_ROLE_NAME, default: true)&.id
    errors.add(
      :roles,
      message: :executive_insights_role_requires_enterprise,
      nested_field: :role_id
    ) and return false if
    executive_insights_role_id &&
      @roles.any? { |role| role[:role_id] == executive_insights_role_id } &&
      !Account.current.er_executive_role? &&
      !Account.current.features_included?(:executive_insights_role)
    true
  end

  def set_current_roles_and_groups
    @current_roles, @current_groups = [], []
    @roles.map do |role|
      @current_roles.push(role[:role_id])
      @current_groups.push(*role[:groups])
    end

    return false unless validate_role_presence(current_roles)

    @admin_roles = Account.current.roles.where(id: current_roles, role_type: Role::ROLE_TYPES[:admin]).ids
    @data_roles = Account.current.roles.where(id: current_roles, role_type: Role::ROLE_TYPES[:data]).ids
  end

  def validate_single_workspace_business_agent_restrictions
    errors.add(:roles, message: :ba_in_it_workspace_for_admin_role, list: admin_roles.join(', '), nested_field: :role_id) and return false if admin_roles.present? && @item.user.business_agent? && ba_in_it_workspace?(@workspace_id)

    validate_business_agent_privileges
    true
  end

  def validate_business_agent_privileges
    return true unless @item.user.business_agent? && non_it_primary_workspace?(@workspace_id)

    invalid_privilege_roles = Role.where(id: @roles.map { |role| role[:role_id] }).filter_map { |role| role.id if role.privilege?(:admin_tasks) }
    errors.add(:roles, message: :ba_in_non_it_single_workspace_role, list: invalid_privilege_roles.join(', '), nested_field: :role_id) and return false if invalid_privilege_roles.present?
    true
  end

  def validate_group_mappings
    workspace = @workspace || @workspaces.first
    all_groups = WorkspaceStrategies::Scoper::Base.new(mod: :groups_from_cache, workspace: workspace).call.map(&:id)
    mem_obs_groups = (@member_of || []) + (@observer_of || [])
    invalid_groups = validate_groups_presence_in_roles(all_groups, current_groups, mem_obs_groups)
    errors.add(:roles, message: :invalid_list, list: invalid_groups.uniq.join(', '), nested_field: :groups) if invalid_groups.present?
    groups_not_a_member_of = validate_agent_group_mapping_in_roles(all_groups, current_groups, mem_obs_groups, workspace&.display_id)
    errors.add(:roles, message: :agent_not_in_group, nested_field: :groups) and return if groups_not_a_member_of.present?
    true
  end

  def validate_workspaces_mapping
    return true if @roles.blank? || @from_import

    invalid_workspace_ids = @workspaces.map(&:display_id) - [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, *@user_workspace_ids]
    errors.add(:roles, message: :agent_not_in_workspaces, workspace_ids: invalid_workspace_ids, nested_field: :workspaces) and return false if invalid_workspace_ids.present?
    true
  end

  def validate_business_agent_restrictions
    @workspaces.each do |workspace|
      errors.add(:roles, message: :ba_in_it_workspace_for_admin_role, list: admin_roles.join(', '), nested_field: :role_id) and return false if admin_roles.present? && @item.user.business_agent? && ba_in_it_workspace?(workspace.display_id)
    end
    validate_business_agent_privileges
    true
  end
end
