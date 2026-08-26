# frozen_string_literal: true

class InsightsPrivilegeMigration
  def initialize
    @account = Account.current
    @migrated_roles = []
  end

  def call
    return unless insights_migration_required?
    update_roles_with_insights_priviledge
    log_migrated_roles
  end

  private

  def update_roles_with_insights_priviledge
    agent_roles.find_each(batch_size: 10) do |role|
      begin
        privileges = role.abilities
        next unless insights_privilege_required?(role)
        privileges << :ai_freddy_insights
        mark_migration_complete(role) if RoleUpdateService.new({role_params: {privilege_list: privileges}, role_obj: role}).call
      rescue => error
        Rails.logger.error("Error while adding insights privilege - Role: #{role.name}, Account ID: #{@account.id}, Error: #{error.full_message}")
      end
    end
  end

  def mark_migration_complete(role)
    @migrated_roles.push(role.id)
    Rails.logger.info("Migration Status: Account: #{@account.id}, Role id: #{role.id}, Role name: #{role.name}, Insights Privilege: #{role.privilege?(:ai_freddy_insights)}")
  end

  def log_migrated_roles
    VirtualAgent::Metrics.new(type: 'insights_role_migration', params: { migrated_roles: @migrated_roles }, source: :freshservice).call if @migrated_roles.present?
  end

  def insights_privilege_required?(role)
    role.report_abilities.include?(:analytics_view_tickets) && !role.abilities.include?(:ai_freddy_insights)
  end

  def insights_migration_required?
    @account.freddy_insights_feature? && FreddyConfigs.freddy_insights?
  end

  def agent_roles
    @account.roles.where(id: default_supervisor_roles_ids + custom_roles_ids)
  end

  def default_supervisor_roles_ids
    @account.roles.where(default: true, name: [Itil::RolesConstants::IT_SUPERVISOR_ROLE_NAME, Itil::RolesConstants::B_TEAM_SUPERVISOR]).ids
  end

  def custom_roles_ids
    @account.roles.where(default: false, role_type: Role::ROLE_TYPES[:data]).ids
  end
end
