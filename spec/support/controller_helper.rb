module ControllerHelper

  def log_in(user)
    expect(user).not_to be_nil
    session = UserSession.create!(user)
    expect(session).to be_valid
    session.save
    user.make_current
  end

  def login_admin()
    @agent = get_admin
    log_in(@agent)
  end

  def login_admin_user()
    @admin_agent = create_admin_user(@account)
    session = AdminSession.create!(@admin_agent)
    expect(session).to be_valid
    session.save
  end

  def get_admin()
    users = @account.account_managers
    if @account.reload.roles.account_admin_role.blank?
      account_admin_role_params = Helpdesk::Roles::DEFAULT_CORE_ROLES[0]
      scopes = Helpdesk::Roles::ALL_SCOPE_PERMISSION_MAP.each_with_object({}) do |(permission, scope_id), scps|
        scps[permission] = scope_id if account_admin_role_params[1].include?(permission)
      end
      @account.roles.create(name: account_admin_role_params[0], default: true,
        privilege_list: account_admin_role_params[1], description: account_admin_role_params[2],
        modules_scope: scopes)
    end
    users.each do |user|
      return user if user.active? and user.can_view_all_tickets? and user.privilege?(:manage_canned_responses)
    end
    add_test_agent(@account)
  end

  def get_email_config_params(reply_email: @email)
    {
      email_config: { name: Faker::Name.name,
      reply_email: @email,
      group_id: "",
      smtp_mailbox_attributes: { _destroy: '1' },
      to_email: "#{@domain}com#{@name}@#{@account.full_domain}",
      imap_mailbox_attributes: { _destroy: '1', delete_from_server: '0'}
      }
    }
  end

  def clear_email_config
    @account.smtp_mailboxes.destroy_all
    return if @account.primary_email_config || @account.primary_email_config.to_email == "support@#{@account.full_domain}"
    @account.all_email_configs.destroy_all
    create_primary_email_config
  end

  def create_primary_email_config(destroy_email_configs = false)
    @account.all_email_configs.destroy_all if destroy_email_configs
    email_config = @account.email_configs.build({to_email: "support@#{@account.full_domain}",
                                       reply_email: "support@#{@account.full_domain}",
                                       active: true,
                                       primary_role: true,
                                       name: 'Test Account'})
    email_config.save
  end

  def enable_esm_enhancements
    seed_workspace_email_notifications
    @account.reload
    @account.technicians.first.make_current
    create_base_workspaces_util
    map_email_config
    map_pm
  end

  def create_base_workspaces_util
    if @account.workspaces.where(name: 'Global Settings', display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID).blank?
      Rails.logger.info "create_base_workspaces_util : Global Settings Workspace is blank "
      @account.workspaces.create({ name: 'Global Settings', account_id: @account.id, display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, state: Workspace::WORKSPACE_STATE[:active], template_type: Workspace::WORKSPACE_GLOBAL_TEMPLATE })
      @account.all_users.where(helpdesk_agent: 1).each do |user|
        user.user_roles.each do |user_role|
          RoleAssignmentService::Update.new(user_role_obj: user_role, user_role_params: {workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID}).call
        end
        user.workspace_privileges.create({ workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
      end
    end
    return if @account.workspaces.primary_workspace.present?
    Rails.logger.info "create_base_workspaces_util : Primary Workspace is blank "
    @account.workspaces.create({ name: 'IT', account_id: @account.id, state: Workspace::WORKSPACE_STATE[:active], template_type: Workspace::TEMPLATE_TYPE[:it], primary: 1, display_id: Workspace.primary_workspace_display_id })
    @account.groups.each { |group| group.update_column(:workspace_id, @account.workspaces.primary_workspace&.display_id) }
    @account.agent_groups.each { |agent_group| agent_group.update_column(:workspace_id, @account.workspaces.primary_workspace&.display_id) }
  end

  def create_base_workspaces
    if @account.workspaces.where(name: 'Global Settings', display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID).blank?
      Rails.logger.info "create_base_workspaces_util : Global Settings Workspace is blank "
      @account.workspaces.create({ name: 'Global Settings', account_id: @account.id, display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, state: Workspace::WORKSPACE_STATE[:active], template_type: Workspace::WORKSPACE_GLOBAL_TEMPLATE })
    end
    return if @account.workspaces.primary_workspace.present?
    Rails.logger.info "create_base_workspaces_util : Primary Workspace is blank "
    @account.workspaces.create({ name: 'IT', account_id: @account.id, state: Workspace::WORKSPACE_STATE[:active], template_type: Workspace::TEMPLATE_TYPE[:it], primary: 1, display_id: Workspace.primary_workspace_display_id })
  end

  def disable_esm_enhancements
  end

  def stub_access_control(advanced = true)
    if advanced
      allow_any_instance_of(Account).to receive(:advanced_access_control_enabled?).and_return(true)
    end
  end

  def map_email_config
    email = @account.email_configs.first
    return if email.workspace_id.present?
    Rails.logger.info "map_email_config : email_configs : workspace_id : #{email.workspace_id} is blank"
    email.workspace_id = @account.workspaces.primary_workspace.display_id
    email.save!
  end

  def unmap_email_config
  end

  def unmap_pm
  end

  def map_pm
    pm = @account.priority_matrix
    return if pm.workspace_id.present?
    Rails.logger.info "map_pm : priority_matrix : workspace_id : #{pm.workspace_id} is blank"
    key = MemcacheKeys.multi_key(:priority_matrix, Account.current.id, Workspace.primary_workspace.display_id)
    MemcacheKeys.delete_from_cache(key)
  end

  def clear_workspace_email_notifications
  end

  def seed_workspace_email_notifications
    workspace_notifications = []
    if @account.email_notifications.where(notification_type: EmailNotification::AGENT_ADDED_TO_WORKSPACE).blank?
      Rails.logger.info "seed_workspace_email_notifications : notification_type : EmailNotification::AGENT_ADDED_TO_WORKSPACE : #{EmailNotification::AGENT_ADDED_TO_WORKSPACE} is blank "
      workspace_notifications << {
        notification_type: EmailNotification::AGENT_ADDED_TO_WORKSPACE,
        account_id: @account&.id,
        workspace_id: 1,
        requester_notification: false,
        agent_notification: true,
        agent_template: '<p>Hi,<br /><br />You have been added as an agent to {{workspace_name}} workspace in {{service_desk_name}} ({{service_desk_url}}).<br /><br />Click <a href="{{activation_url}}">here</a> to go to your account.<br/><br/>Thanks, <br/>{{service_desk_name}} <br/></p>',
        agent_subject_template: 'Added to {{workspace_name}} workspace in {{service_desk_name}}'
      }
    end

    if @account.email_notifications.where(notification_type: EmailNotification::AGENT_REMOVED_FROM_WORKSPACE).blank?
      Rails.logger.info "seed_workspace_email_notifications : notification_type : EmailNotification::AGENT_REMOVED_FROM_WORKSPACE : #{EmailNotification::AGENT_REMOVED_FROM_WORKSPACE} is blank "
      workspace_notifications << {
        notification_type: EmailNotification::AGENT_REMOVED_FROM_WORKSPACE,
        account_id: @account&.id,
        workspace_id: 1,
        requester_notification: false,
        agent_notification: true,
        agent_template: "<p>Hi,<br /><br />You have been removed as an agent from {{workspace_name}} workspace in {{service_desk_name}} ({{service_desk_url}}).</p>",
        agent_subject_template: 'Removed from {{workspace_name}} workspace in {{service_desk_name}}'
      }
    end

    if @account.email_notifications.where(notification_type: EmailNotification::WORKSPACE_DELETED).blank?
      Rails.logger.info "seed_workspace_email_notifications : notification_type : EmailNotification::WORKSPACE_DELETED : #{EmailNotification::WORKSPACE_DELETED} is blank "
      workspace_notifications << {
        notification_type: EmailNotification::WORKSPACE_DELETED,
        account_id: @account&.id,
        workspace_id: 1,
        requester_notification: false,
        agent_notification: true,
        agent_template: '<p>Hi,<br /><br /> {{workspace_name}} workspace in {{service_desk_name}} ( {{service_desk_url}} ) has been permanently deleted. Any data contained in the workspace has been deleted and is no longer retrievable<br/><br/>This action was performed by {{performed_agent}} ( {{performed_agent_email}} ) at {{performed_time}}.<br/><br/>Thanks, <br/>
                           Freshservice Customer Support</p>',
        agent_subject_template: 'Workspace deleted in {{service_desk_name}}'
      }
    end
    Rails.logger.info "seed_workspace_email_notifications : workspace_notifications : #{workspace_notifications.inspect}"
    Itil::EmailNotification.seed_many(:account_id, :notification_type, workspace_notifications)
  end

  def update_onboarding_emails(action = 'destroy')
    email_notifications = @account.email_notifications.where({ notification_type: Itil::EmailNotificationConstants::EMP_ONBOARDING_OFFBOARDING_NOTIFICATION})
    email_notifications.each do |email_notification|
      email_notification.workspace_id = action.eql?('create') ? Workspace.primary_workspace_display_id : nil
      email_notification.save!
    end
  end

  def get_workspace_default_field(module_name)
    {
      name: "workspace_id",
      label: "Workspace",
      description: "Default Workspace",
      field_type: 'default_workspace',
      required: true,
      position: 0,
      type: "Itil::#{module_name.capitalize}Field",
      required_for_closure: 1
    }
  end
end
