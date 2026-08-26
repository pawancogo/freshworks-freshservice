# frozen_string_literal: true
class FreddyCopilotFeature < Features::Feature
  include RolesConcern
  include Reports::Freshvisuals::ConfigPublisher

  after_create :seed_data, :enable_freddy_addon_check, :assign_freddy_role, :dispatch_central_freddy_create
  after_destroy :remove_data, :reset_copilot_license, :dispatch_central_freddy_destroy, :tfs_fields_destroy

  private

  def seed_data
    create_role(Helpdesk::Roles::CO_PILOT_ROLE, true) if copilot_role.blank?
    (create_role(Helpdesk::Roles::INSIGHTS_ROLE, true) rescue nil) if insight_role.blank? && !Account.current.esm_cloud_type?
  end

  def assign_freddy_role
    return unless BaseRedis.get_key(Account.current.copilot_license_key).to_i < 0
    BaseRedis.set_key(Account.current.copilot_license_key, 0)
    account_manager = Account.current.account_managers.order(:id).first
    update_agent_roles(account_manager) if account_manager
  end

  def update_agent_roles(account_manager)
    roles_list = []
    role_ids = account_manager.user_roles.where(workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID).map(&:role_id) + [copilot_role.id]
    role_ids << insight_role.id unless Account.current.esm_cloud_type?
    role_ids.each do |role_id|
      roles_list << { role_id: role_id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk'], group_id: nil, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID }
    end
    roles_info = {
      workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID,
      roles: roles_list,
      agent_id: account_manager.agent.id
    }
    Agents::MapGroupsAndRoles.new(account_manager, roles_info).update_agent
  end

  def remove_data
    RoleDeleteService.new({role_obj: copilot_role}).call if copilot_role
    privileges = Helpdesk::Roles::FREDDY_AI_PRIVILEGES
    remove_privileges_from_custom_roles(privileges, :freddy_co_pilot)
  end

  # This is temp flag, only after this flag enabled we will add restriction based on ACL
  def enable_freddy_addon_check
    Account.current.enable_freddy_addon_check!
  end

  def reset_copilot_license
    BaseRedis.remove_key(account.copilot_license_key)
  end

  def dispatch_central_freddy_create
    Freddy::Central::CopilotFeatureDispatcher.handle_addon_feature_create
  end

  def dispatch_central_freddy_destroy
    Freddy::Central::CopilotFeatureDispatcher.handle_addon_feature_destroy
  end

  def tfs_fields_destroy
    return unless account.tfs_unification?

    SidekiqWorker.enqueue(Freddy::TfsFieldsDestroyWorker, account_id: account.id)
  end

  def copilot_role
    account.roles.find_by(default: true, name: Itil::RolesConstants::FREDDY_AI_ROLE_NAME)
  end

  def insight_role
    account.roles.find_by(default: true, name: Itil::RolesConstants::FREDDY_INSIGHTS_ROLE_NAME)
  end
end
