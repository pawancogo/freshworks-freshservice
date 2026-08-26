# frozen_string_literal: true
class Agents::MapGroupsAndRoles
  attr_reader :ws_privilege_removed
  def initialize(current_user, parameters = {})
    set_current_user(current_user)
    @workspace = current_account.workspaces.where("state != ?",  Workspace::ARCHIVED_STATE).find_by(display_id: parameters[:workspace_id])
    @agent = current_account.all_agents.includes({user: [:flexifield, :user_roles]}, :member_observer_groups).find_by(id: parameters[:agent_id])
    @member_of = parameters[:member_of]
    @observer_of = parameters[:observer_of]
    @new_mem_and_obs = @member_of.to_a + @observer_of.to_a
    @roles = build_roles_hash_from_params(parameters[:roles])
    @ws_privilege_removed = parameters[:workspace_privilege_removed]
  end

  def update_agent
    return unless @workspace.present? && @agent.present?
    @workspace_display_id = @workspace.display_id
    update_agent_groups unless @member_of.nil? && @observer_of.nil?
    update_agent_roles
  end

  private

  def build_roles_hash_from_params(roles)
    return nil unless roles
    roles.each_with_object([]) { |role, assigned_user_roles| assigned_user_roles << role.slice(:role_id, :scope, :group_id, :workspace_id).symbolize_keys }
  end

  def set_current_user(current_user)
    return if current_user.blank? # Need to confirm if no current user passed then should we consider system user as current ?
    current_user.make_current
    current_user.account.make_current
    TimeZone.set_time_zone
  end

  def current_account
    Account.current
  end

  def update_agent_groups
    set_approval_mapping_hash if current_account.secret_groups_enabled?
    @agent.approval_mapping_hash = @approval_accessor
    build_ag_groups
    # During create agent in api v2, we are having a transaction. if we are saving the model twice even if we
    # recreate using id, callbacks wont be called twice, so we are firing this callback manually.
    @agent.send(:set_approval_mapping)
    @agent.save
  end

  def update_agent_roles
    @workspace_priv = @agent.user.workspace_privileges.find_or_initialize_by(workspace_id: @workspace_display_id) unless ws_privilege_removed
    unless @roles.nil?
      @groups_to_compute_privilege = Set.new
      agent_role_ids_in_ws = @roles.map { |role| role[:role_id] }
      build_user_role_attributes
      @roles.each do |role_hash|
        RoleAssignmentService::Create.new({role_hash: role_hash, user_obj: @agent.user}).call
        @groups_to_compute_privilege << role_hash[:group_id] if role_hash[:scope] == User::SCOPE_MAPPING_BY_TOKEN["specified_groups"]
      end
      @workspace_priv.populate_matching_scopes
      @workspace_priv.promote_or_demote_ws_manager(@agent, agent_role_ids_in_ws, @workspace_priv)
      populate_agent_group_privilege
    end
    @workspace_priv.save
  end

  def set_approval_mapping_hash
    existing_agent_groups = @agent.groups.map(&:id)
    # If ESM enabled then fetch workspace related groups else no workspace condition needed, fetch by workspace: nil
    approval_required_groups = current_account.groups.where(restricted: true, approval_required: true, id: @new_mem_and_obs, workspace_id: @workspace_display_id ).map(&:id)
    pending_approvals = current_account.approval_module_mappings.agent_actions.requested.where(actionable_data: @agent.user_id, workspace_id: @workspace_display_id ).map(&:actionable_id)
    new_agent_groups = approval_required_groups - existing_agent_groups - pending_approvals
    new_observer_groups = new_agent_groups & @observer_of.to_a
    new_member_groups = new_agent_groups - new_observer_groups
    @approval_accessor = {}
    @approval_accessor[:member_addition] = new_member_groups
    @approval_accessor[:observer_addition] = new_observer_groups
    @approval_accessor[:cancellation] = pending_approvals - approval_required_groups
  end

  def build_ag_groups
    @approval_required_groups = current_account.secret_groups_enabled? ? current_account.groups.where(workspace_id: @workspace_display_id).select(&:approval_required?).map(&:id) : {}
    existing_observer_groups, existing_member_groups = @agent.member_observer_groups.where(workspace_id: @workspace_display_id).partition(&:observer).map { |item| item.map(&:group_id) }
    # Consider updating member groups, If value given by customer else keep existing group values
    new_observer_of, new_member_of = (@observer_of || existing_observer_groups).to_a, (@member_of || existing_member_groups).to_a
    (WorkspaceStrategies::Helpers::AgentGroup.fetch('multi_ws_group_mapping?') && @roles.present?) ? build_msp_agent_group_mappings(new_member_of, new_observer_of) : build_agent_group_mappings(new_member_of, new_observer_of)
  end

  def build_agent_group_mappings(new_member_of, new_observer_of)
    @group_privileges, agent_group_hash = get_roles_by_group, []
    all_new_groups = (new_member_of + new_observer_of).uniq
    all_current_groups = @agent.member_observer_groups.where(workspace_id: @workspace_display_id).index_by(&:group_id)
    all_new_groups.each do |new_group_id|
      agent_group = all_current_groups[new_group_id]
      next if agent_group.nil? && @approval_required_groups.include?(new_group_id)
      agent_group_hash << {
          id: agent_group&.id,
          group_id: new_group_id,
          leader: agent_group&.leader || false,
          observer: current_observer_status(new_group_id, agent_group),
          privileges: get_agent_group_privilege(agent_group, new_group_id),
          workspace_id: @workspace_display_id
      }
    end
    removed_groups = all_current_groups.keys - all_new_groups
    removed_groups.each do |removed_group|
      agent_group_hash << { id: all_current_groups[removed_group].id, _destroy: true }
    end
    @agent.agent_groups_attributes = agent_group_hash
  end

  def build_msp_agent_group_mappings(new_member_of, new_observer_of)
    @group_privileges = get_roles_by_group
    specified_group_roles = @roles.select { |role| role[:scope] == User::SCOPE_MAPPING_BY_TOKEN['specified_groups'] }
    specified_group_role_group_ids = specified_group_roles.flat_map { |role| role[:group_id] }
    member_group_roles = @roles.select { |role| role[:scope] == User::SCOPE_MAPPING_BY_TOKEN['member_groups'] }
    all_new_groups = (new_member_of + new_observer_of).uniq
    all_current_groups = @agent.member_observer_groups.where(workspace_id: @workspace_display_id).index_by(&:group_id)

    agent_group_hash = construct_agent_group_hash(all_new_groups, all_current_groups, specified_group_role_group_ids, member_group_roles)

    groups_to_keep = specified_group_role_group_ids.presence || (member_group_roles.present? ? all_new_groups : [])
    removed_groups = all_current_groups.keys - groups_to_keep
    removed_groups.each do |removed_group|
      group = all_current_groups[removed_group]
      if group.workspace_id == Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
        # Preserve global workspace mapping; reset privileges instead of destroying
        group.privileges = '0'
        group.save
      else
        agent_group_hash << { id: group.id, _destroy: true }
      end
    end

    @agent.agent_groups_attributes = agent_group_hash
  end

  def construct_agent_group_hash(all_new_groups, all_current_groups, specified_group_role_group_ids, member_group_roles)
    agent_group_hash = []
    all_new_groups.each do |new_group_id|
      next unless specified_group_role_group_ids.include?(new_group_id) || member_group_roles.present?
      agent_group = all_current_groups[new_group_id]
      next if agent_group.nil? && @approval_required_groups.include?(new_group_id)
      agent_group_hash << {
        id: agent_group&.id,
        group_id: new_group_id,
        leader: agent_group&.leader || false,
        observer: current_observer_status(new_group_id, agent_group),
        privileges: get_agent_group_privilege(agent_group, new_group_id),
        workspace_id: @workspace_display_id
      }
    end
    agent_group_hash
  end

  def get_roles_by_group
    @agent.user.user_roles.includes(:role)
        .where(group_id: @groups_to_compute_privilege.to_a, scope: User::SCOPE_MAPPING_BY_TOKEN["specified_groups"])
        .group_by(&:group_id)
        .each_with_object({}) do |key, hash|
      group_id, user_roles = key
      hash[group_id] = user_roles.map { |user_role| user_role.role }
    end
  end

  def current_observer_status(group_id, agent_group)
    return false if @member_of.present? && @member_of.include?(group_id)
    return true if @observer_of.present? && @observer_of.include?(group_id)
    agent_group&.observer || false
  end

  def get_agent_group_privilege(agent_group, current_group_id)
    return '0' unless Account.current.advanced_access_control_enabled?
    if @groups_to_compute_privilege&.include?(current_group_id)
      @group_privileges.key?(current_group_id) ? union_privileges(@group_privileges[current_group_id]).to_s : '0'
    else
      agent_group&.privileges || '0'
    end
  end

  def build_user_role_attributes
    existing_user_roles = {}
    @agent.user.user_roles.where(workspace_id: @workspace_display_id).each { |role| existing_user_roles[role.slice(:role_id, :scope, :group_id, :workspace_id).symbolize_keys] = role[:id] }
    common_roles = existing_user_roles.keys & @roles
    @roles -= common_roles
    existing_user_roles.except!(*common_roles)
    @agent.user.user_roles.where(id: existing_user_roles.values, workspace_id: @workspace_display_id).each do |role|
      @groups_to_compute_privilege << role.group_id if role.scope == User::SCOPE_MAPPING_BY_TOKEN["specified_groups"]
      RoleAssignmentService::Delete.new({user_role_obj: role, user_obj: @agent.user}).call
    end
  end

  def populate_agent_group_privilege
    spec_group_roles = @agent.user.user_roles.where(scope: User::SCOPE_MAPPING_BY_TOKEN["specified_groups"], group_id: @groups_to_compute_privilege.to_a, workspace_id: @workspace_display_id)
    group_role_hash = {}
    spec_group_roles.each do |user_role|
      group_role_hash[user_role.group_id] = [] if group_role_hash[user_role.group_id].nil?
      group_role_hash[user_role.group_id] << user_role.role_id
    end

    @agent.agent_groups.where(group_id: @groups_to_compute_privilege.to_a, workspace_id: @workspace_display_id).each do |agent_group|
      group_roles = current_account.roles.where(id: group_role_hash[agent_group.group_id])
      agent_group.privileges = union_privileges(group_roles).to_s
      agent_group.save
    end
  end

  def union_privileges(roles)
    return "0" if roles.nil?
    roles.map { |r| r.privileges.to_i }.inject(0, :|)
  end
end
