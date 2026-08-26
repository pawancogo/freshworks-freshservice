# frozen_string_literal: true

class SetupFreddyInsights
  include RolesConcern

  def initialize
    @account = Account.current
  end

  def call
    seed_insights_role
    assign_insights_role
    enable_freddy_config
  end

  private

  def seed_insights_role
    create_role(Helpdesk::Roles::INSIGHTS_ROLE, true) unless insight_role
  end

  def assign_insights_role
    account_manager = @account.account_managers.order(:id).first
    process_user_roles(account_manager) if account_manager
  end

  def process_user_roles(account_manager)
    roles_list = []
    role_ids = account_manager.user_roles.where(workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID).map(&:role_id) + [insight_role.id]
    role_ids.each do |role_id|
      roles_list << { role_id: role_id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk'], group_id: nil, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID }
    end

    update_agent_roles(account_manager, roles_list)
  end

  def update_agent_roles(account_manager, roles_list)
    roles_info = { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, roles: roles_list, agent_id: account_manager.agent.id }
    Agents::MapGroupsAndRoles.new(account_manager, roles_info).update_agent
  end

  def insight_role
    @account.roles.find_by(default: true, name: Itil::RolesConstants::FREDDY_INSIGHTS_ROLE_NAME)
  end

  def enable_freddy_config
    @account.enable_freddy_config!
  end
end
