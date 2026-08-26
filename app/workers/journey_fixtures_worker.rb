# frozen_string_literal: true
class JourneyFixturesWorker < BaseWorker
  sidekiq_options queue: :signup, retry: 3

  JOURNEY_PRIVILEGES = [
    :view_journeys,
    :create_journeys,
    :edit_journeys,
    :delete_journeys
  ]

  include RolesConcern

  def perform(_args)
    begin
      seed_journey_email_notifications

      # Adding journey privileges to account admin temporarily when the feature is getting added
      # Should handle it in roles/constants and helpdesk/roles during the actual ERM release
      add_journey_privileges_to_account_admin

      # Create missing journey roles if needed (conditionally based on ERM flag)
      roles_to_create = [Itil::RolesConstants::JOURNEY_ADMIN, Itil::RolesConstants::JOURNEY_REQ_OWNER]
      roles_to_create = Itil::RolesConstants::JOURNEY_ROLE_NAMES

      journey_roles = Role.where(name: roles_to_create)
      missing_roles = roles_to_create - journey_roles.pluck(:name)
      roles_to_seed = Helpdesk::Roles::JOURNEY_ROLES.select { |role| role[0].in?(missing_roles) } if missing_roles.present?
      return if roles_to_seed.blank?

      roles_to_seed.each { |role| create_role_with_report_privileges(role, true) }
      journey_request_supervisor_role = Role.find_by(name: Itil::RolesConstants::JOURNEY_REQ_SUPERVISOR)
      add_journey_request_role(journey_request_supervisor_role) if journey_request_supervisor_role

      # Call an API to journey service to seed data for journey_type table
      ::Journeys::ApiHelper.fetch_data(:seed_journey_types, {}, {}, :post)

      # seed journey as ticket source if not seeded already for existing accounts
      seed_journey_ticket_source
    rescue => e
      NewRelic::Agent.notice_error(e)
      Rails.logger.error("Error in Journey Fixtures worker : Exception: #{e.class} Exception Message: #{e.message}")
      raise e
    end
  end

  private

  def add_journey_privileges_to_account_admin
    acc_admin_role = Account.current.roles.where(name: 'Account Admin').first
    return if acc_admin_role.abilities.include?(:view_journeys)
    role_params = {privilege_list: acc_admin_role.abilities + JOURNEY_PRIVILEGES}
    RoleUpdateService.new({role_params: role_params, role_obj: acc_admin_role}).call
  end

  def add_journey_request_role(journey_request_role)
    account_manager = Account.current.account_managers.reorder(:id).first
    return unless account_manager

    roles_list = []
    role_ids = account_manager.user_roles.where(workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID).map(&:role_id) + [journey_request_role.id]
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

  def seed_journey_email_notifications
    scoper = WorkspaceStrategies::Helpers::EmailNotification.fetch('scoper', Workspace.global_workspace)
    return if scoper.send('journey_notifications').present?

    journey_email_notifications = Seeds::Workspace::Itsm::ItilEmailNotifications.journey_email_notifications(Account.current.id, Workspace.global_workspace.display_id)
    Itil::EmailNotification.seed_many(:account_id, :workspace_id, :notification_type, journey_email_notifications)
  end

  def seed_journey_ticket_source
    return if Account.current.ticket_sources.find_by(value: 'journey')
    field = Account.current.ticket_sources.build(visible: true, field_type: Itil::FieldChoice::FIELD_TYPE[:ticket_source], value: 'journey')
    field.choice_id = TicketConstants::SOURCE_KEYS_BY_TOKEN[:journey]
    field.position = Helpdesk::TicketSource.default_sources.last.position + 1
    field.default = true
    field.save!
  end
end
