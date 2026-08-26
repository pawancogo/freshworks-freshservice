# frozen_string_literal: true
class UpdateFreshworksSupportAgentRoles < BaseWorker
  sidekiq_options queue: :scripts, retry: 3
  attr_reader :fw_support_config

  def perform(args)
    return unless Account.current.er_fw_support_mode?
    Rails.logger.info("Processing worker : UpdateFreshworksSupportAgentRoles - #{args}")
    begin
      Account.current.system_user_from_cache.make_current
      @fw_support_config = Account.current.freshworks_support
      return unless @fw_support_config
      update_account_wide_role if args[:account_wide_roles_changed]
      update_workspace_wide_role if args[:workspace_wide_roles_changed]
      unmap_workspaces(args[:unmap_workspaces]) if args[:unmap_workspaces].present?
    rescue => e
      Rails.logger.info "Exception while updating freshworks support agent roles acc_id: #{Account.current.id}, msg: #{e.message}"
    ensure
      User.reset_current_user
    end
  end

  def update_account_wide_role
    admin_roles, data_roles = generate_account_wide_roles_hash
    freshworks_support_agents.each do |fw_agent|
      assign_roles_to_agent(fw_agent, admin_roles, Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
      assign_roles_to_agent(fw_agent, data_roles, Workspace::PRIMARY_WORKSPACE_DISPLAY_ID) if Workspace.single_workspace_mode
    end
  end

  def update_workspace_wide_role
    workspace_ids = fw_support_config.workspace_ids
    workspace_ids.each do |workspace_id|
      roles = generate_workspace_wide_roles_hash(workspace_id)
      next if roles.blank?
      freshworks_support_agents.each do |fw_agent|
        assign_roles_to_agent(fw_agent, roles, workspace_id)
      end
    end
  end

  def generate_account_wide_roles_hash
    admin_roles = []
    data_roles = []
    account_wide_role_ids = fw_support_config.account_wide_role_ids
    roles = Account.current.roles_from_cache.select { |role| account_wide_role_ids.include?(role.id) }
    roles.each do |role|
      if role.admin_role?
        admin_roles << { role_id: role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk'], group_id: nil, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }
      else
        data_roles << { role_id: role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk'], group_id: nil, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID }
      end
    end
    [admin_roles, data_roles]
  end

  def generate_workspace_wide_roles_hash(workspace_id)
    workspace_wide_role_ids = fw_support_config.workspace_wide_role_ids
    workspace_wide_role_ids.each_with_object([]) do |role_id, roles|
      roles << { role_id: role_id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk'], group_id: nil, workspace_id: workspace_id }
    end
  end

  def assign_roles_to_agent(fw_agent, roles, workspace_id)
    roles_info = { roles: roles, agent_id: fw_agent.id, workspace_id: workspace_id }
    Agents::MapGroupsAndRoles.new(User.current, roles_info).update_agent
  end

  def unmap_workspaces(workspace_ids)
    freshworks_support_agents.each do |fw_agent|
      ws_privileges = fw_agent.user.workspace_privileges.where(workspace_id: workspace_ids)
      ws_privileges.find_each(&:destroy)
    end
  end

  def freshworks_support_agents
    @freshworks_support_agents ||= Account.current.agents.freshworks_support_agents
  end
end
