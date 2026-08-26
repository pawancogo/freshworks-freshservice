# frozen_string_literal: true
require_relative Rails.root.join('spec/support/workspace_ticket_type_helper.rb')

module WorkspacesHelper
  include WorkspaceTicketTypeHelper

  def users_privileges_to_global_workspace(global_workspace)
    WorkspacePrivilege.all.delete_all
    @account.all_users.where(helpdesk_agent: 1).each do |user|
      user.user_roles.each do |user_role|
        RoleAssignmentService::Update.new(user_role_obj: user_role, user_role_params: {workspace_id: global_workspace.display_id}).call
      end
      user.workspace_privileges.create(workspace_id: global_workspace.display_id)
    end
    map_email_config
  end

  def global_workspace
    @account.workspaces.find_by(template_type: Workspace::WORKSPACE_GLOBAL_TEMPLATE)
  end

  def primary_workspace
    @account.workspaces.primary_workspace
  end

  def add_agent_to_workspace(user = @agent, options = {})
    new_role = create_role({name: options[:name] || "New Role#{(Time.zone.now.to_f * 1000).to_i}", privilege_list: options[:privilege_list]})
    role_hash = {role_id: new_role.id, workspace_id: options[:workspace_display_id] || primary_workspace.display_id}
    RoleAssignmentService::Create.new({role_hash: role_hash, user_obj: user}).call
    user.workspace_privileges.create(workspace_id: options[:workspace_display_id] || primary_workspace.display_id)
  end

  def add_manager_to_workspace(user = @agent, options = {})
    workspace_id = options[:workspace_id] || primary_workspace.display_id
    Agent::WORKSPACE_MANAGER_DEFAULT_ROLES[:it_agent].each do |role_name|
      role = Role.find_or_create_by(name: role_name)
      RoleAssignmentService::Create.new({role_hash: { role_id: role.id, workspace_id: workspace_id }, user_obj: user}).call
    end
    user.workspace_privileges.create(workspace_id: workspace_id, leader: true)
  end

  def map_email_config
    email = @account.email_configs.first
    email.workspace_id = @account.workspaces.primary_workspace.display_id
    email.save!
  end

  def unmap_email_config
    email = @account.primary_email_config
    email.workspace_id = nil
    email.save!
  end

  def create_workspace(options = {})
    workspace = @account.workspaces.create(
      name: options[:name] || 'LEGAL',
      account_id: @account.id,
      state: options[:state] || Workspace::WORKSPACE_STATE[:active],
      template_type: Workspace::TEMPLATE_TYPE[options[:template_type]] || Workspace::TEMPLATE_TYPE[:legal],
      display_id: options[:display_id] || FactoryBot.generate(:workspace_helper_display_id)
    )
    seed_priority_matrix(workspace)
    setup_ticket_form_fields_for_workspace({ workspace_display_id: workspace.display_id })
    seed_ticket_type_data(workspace, options[:template_type]&.to_s || 'legal')
    workspace
  end

  def seed_priority_matrix(workspace)
    priority_matrix = PriorityMatrix.create({ account_id: @account.id,
                            priority_values: TicketConstants::URGENCY_IMPACT_VALUES,
                            enabled: true, impact_switch: true })
    priority_matrix.workspace_id = workspace.display_id
    priority_matrix.save!
  end

  def clear_workspace_email_notifications
    notification_types = [EmailNotification::AGENT_ADDED_TO_WORKSPACE, EmailNotification::AGENT_REMOVED_FROM_WORKSPACE, EmailNotification::WORKSPACE_DELETED]
    @account.email_notifications.where(notification_type: notification_types).destroy_all
  end

  def create_client_portal(account, options = {})
    portal = Portal.create({name: "#{Faker::Lorem.words(number: 1)}", account_id: account.id, portal_url: "#{Faker::Internet.domain_name}.com"})
    workspace1 = options[:workspace] || FactoryBot.create(:workspace, account: account)
    portal.workspace_ids = [workspace1.display_id]
    portal.save!
    portal
  end

  def seed_workspace_email_notifications
    notification_types = [EmailNotification::AGENT_ADDED_TO_WORKSPACE, EmailNotification::AGENT_REMOVED_FROM_WORKSPACE, EmailNotification::WORKSPACE_DELETED]
    @account.email_notifications.where(notification_type: notification_types)&.destroy_all
    workspace_notifications = ws_email_contents
    Itil::EmailNotification.seed_many(:account_id, :notification_type, workspace_notifications)
  end

  def update_onboarding_emails(action = 'destroy')
    email_notifications = @account.email_notifications.where({ notification_type: Itil::EmailNotificationConstants::EMP_ONBOARDING_OFFBOARDING_NOTIFICATION})
    email_notifications.each do |email_notification|
      email_notification.workspace_id = action.eql?('create') ? Workspace.primary_workspace_display_id : nil
      email_notification.save!
    end
  end

  def channel_index_api_response_pattern(workspaces)
    workspace_arr = workspaces.map do |ws|
      prefs = ws.preferences
      # Match parse_response (JSON.parse): nested keys are strings, not symbols/integers from the model
      prefs_json = JSON.parse((prefs || {}).to_json)
      {
        'created_at' => ws.created_at.iso8601,
        'description' =>  ws.description,
        'display_id' =>  ws.display_id,
        'id' =>  ws.id,
        'name' =>  ws.name,
        'preferences' => prefs_json,
        'primary' =>  ws.primary,
        'restricted' =>  ws.restricted
      }
    end
    { 'workspaces' => workspace_arr}
  end

  def ws_email_contents
    [
      {
        notification_type: EmailNotification::AGENT_ADDED_TO_WORKSPACE,
        account_id: @account&.id,
        workspace_id: 1,
        requester_notification: false,
        agent_notification: true,
        agent_template: '<p>Hi,<br /><br />You have been added as an agent to {{workspace_name}} workspace in {{service_desk_name}} ({{service_desk_url}}).<br /><br />Click <a href="{{activation_url}}">here</a> to go to your account.<br/><br/>Thanks, <br/>{{service_desk_name}} <br/></p>',
        agent_subject_template: 'Added to {{workspace_name}} workspace in {{service_desk_name}}'
      },
      {
        notification_type: EmailNotification::AGENT_REMOVED_FROM_WORKSPACE,
        account_id: @account&.id,
        workspace_id: 1,
        requester_notification: false,
        agent_notification: true,
        agent_template: '<p>Hi,<br /><br />You have been removed as an agent from {{workspace_name}} workspace in {{service_desk_name}} ({{service_desk_url}}).</p>',
        agent_subject_template: 'Removed from {{workspace_name}} workspace in {{service_desk_name}}'
      },
      {
        notification_type: EmailNotification::WORKSPACE_DELETED,
        account_id: @account&.id,
        workspace_id: 1,
        requester_notification: false,
        agent_notification: true,
        agent_template: '<p>Hi,<br /><br /> {{workspace_name}} workspace in {{service_desk_name}} ( {{service_desk_url}} ) has been permanently deleted. Any data contained in the workspace has been deleted and is no longer retrievable<br/><br/>This action was performed by {{performed_agent}} ( {{performed_agent_email}} ) at {{performed_time}}.<br/><br/>Thanks, <br/>
                           Freshservice Customer Support</p>',
        agent_subject_template: 'Workspace deleted in {{service_desk_name}}'
      }
    ]
  end
end
