# frozen_string_literal: true

module WorkspaceHelper
  include AgentsHelper
  SERVICE_FORMS_WITH_WS_FIELD_SUPPORT = %w(purchase_order_form cmdb_application_form ticket_task_form problem_task_form
  change_task_form release_task_form)
  ITIL_MODS_WITH_WS_FIELD_SUPPORT = %w(ticket_fields change_fields problem_fields release_fields)

  WORKSPACE_TYPE_NAMES = {
    it: 'it',
    business: 'business'
  }.deep_freeze

  def fetch_workspaces(privilege)
    workspaces = Workspace.dropdown_choices_by_privilege(privilege.to_sym)
    return workspaces if workspaces.length.eql?(1)
    workspaces.insert(0, [I18n.t('js_translations.workspace.all_workspaces'), Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, { 'data-logo-url' => AssetHelper.cdn_url('workspace/all-workspaces.svg'), 'data-logo-present' => true, 'data-logo-id' => '' }])
    workspaces
  end

  def ws_signup(msp = false, template_type = nil)
    template_type = :it
    workspace_name = (msp ? 'My Team' : I18n.t("js_translations.workspace.templates.#{template_type}.name"))
    ws_attrs = { name: workspace_name, account_id: account.id, primary: true, state: Workspace::WORKSPACE_STATE[:active],
                 template_type: Workspace::TEMPLATE_TYPE[template_type.to_sym], seed_data: true, seed_template_data: true }
    ws_attrs[:preferences] = { change_risk_mapping: ::Workspace::Constants::DEFAULT_CHANGE_RISK_MAPPING } if account.itsm_change_risk_mgmt?
    workspace = account.itsm_workspaces.create!(ws_attrs)
    return workspace unless msp
    account.add_feature(:msp_plugin)
    account.enable_freshid_phase3! if account.freshid_v2_key_exists?
  end

  def set_workspace_mode
    WorkspaceStrategies::Helpers::AccountSignup.fetch('has_multiple_workspaces?') ? update_account_additional_settings(false, account) : update_account_additional_settings(true, account)
  end

  def enable_single_workspace_mode
    return if current_account.more_than_one_workspace?
    SidekiqWorker.enqueue(SingleWorkspaceMigration, { current_account_id: current_account.id, acts_as_tenant: true })
    update_account_additional_settings(true)
  end

  def switch_to_multi_workspace
    current_workspace = Workspace.current
    return unless Account.current.workspaces_from_cache.length == ::Workspace::MULTI_WORKSPACE_LENGTH
    MultiWorkspaceMigration.new.perform({ account_id: current_account.id })
    current_workspace.make_current
  end

  def archive_ws_sandbox(item, params)
    return unless params[:state].eql?(Workspace::WORKSPACE_STATE[:archived]) && current_account.has_sandbox?
    sandbox_account_id = Account.current.sandbox_account_id
    prod_account = Account.current
    Sharding.select_sandbox_shard do
      sandbox_account = Account.fetch_by_id(sandbox_account_id).make_current
      ActsAsTenant.current_tenant = sandbox_account
      sandbox_ws = sandbox_account.workspaces.find_by(display_id: item.display_id)
      if sandbox_ws.present?
        sandbox_ws.make_current
        sandbox_ws.update(params)
      end
    end
    prod_account.make_current
    ActsAsTenant.current_tenant = prod_account
  end

  def update_user_workspace_preferences(display_id)
    ws_preferences = { isNewWSPopupShown: display_id, isDraftWSModalShown: false }
    old_current_user_preferences = current_user.preferences
    if current_user.user_workspaces_exclude_global(:view_admin).count == 2
      ws_preferences = ws_preferences.merge({
        isPrimaryWSPopupShown: old_current_user_preferences.dig(:workspace, :isPrimaryWSPopupShown) || false,
        isGlobalSettingsBtnPopupShown: old_current_user_preferences.dig(:workspace, :isGlobalSettingsBtnPopupShown) || false
      })
    end
    current_user.merge_preferences = { workspace: ws_preferences }
    current_user.update({ preferences: current_user.preferences })
  end

  def update_account_additional_settings(flag, account_obj = current_account)
    Rails.logger.info("Updating account additional settings for single workspace mode: #{account_obj.account_additional_settings_from_cache.inspect}")
    additional_settings = account_obj.account_additional_settings_from_cache.additional_settings || {}
    additional_settings = additional_settings.merge({single_workspace_mode: flag})
    account_obj.account_additional_settings.update(additional_settings: additional_settings)
  end

  def update_workspace_settings
    ActiveRecord::Base.transaction do
      ws_count = Account.current.workspaces_from_cache.all_workspaces.length
      case ws_count
      when Workspace::SINGLE_WORKSPACE_LENGTH
        update_workspace_field(false)
      when Workspace::MULTI_WORKSPACE_LENGTH
        return unless state_previously_changed? && (state_previous_change[1].eql?(Workspace::WORKSPACE_STATE[:active]) || state_previous_change[1].eql?(Workspace::WORKSPACE_STATE[:draft])) # Workspace flags updated even when a draft workspace is created
        update_workspace_field(true)
      end
    end
  end

  def update_workspace_field(input)
    update_ticket_fields(input)
    update_change_fields(input)
  end

  def populate_workspace_privilege
    assign_data_role(User.current, template_type)
  end

  def update_onboarding_progress
    data = Config.onboarding_progress_ws_config(Workspace.current) || {}
    data[:create_workspace] = true
    data[:workspace] = Workspace.current
    Config.onboarding_progress_ws = data
  end

  def assign_data_role(user, template_type = nil)
    workspace_priv = user.workspace_privileges.find_or_initialize_by(workspace_id: display_id)
    workspace_priv.assign_workspace_data_role(display_id, user, template_type)
    workspace_priv.assign_feature_based_roles(display_id, user)
    workspace_priv.user_id = user.id
    workspace_priv.save
  end

  def ws_options(mail_config, send_to_user)
    { mail_config[:user_key] => send_to_user }
  end

  def deliver_ws_notification(mail_type, workspace, performed_agent, send_to_user, email_config = nil)
    portal = Portal.current || Account.current.main_portal_from_cache
    mail_config = workspace.mail_configs(portal, EmailHelper::MAIL_TYPES[mail_type.to_s], email_config, false, {}, send_to_user)
    subject_template = workspace.subject_content(mail_config[:subj_template], 'service_desk_name', portal)
    params = {
      email_body: render_email_template(workspace, mail_config[:template], ws_options(mail_config, send_to_user), performed_agent),
      subject: render_email_template(workspace, subject_template, ws_options(mail_config, send_to_user), performed_agent),
      reply_email: Helpdesk::EMAIL[:from]
    }
    UserNotifier.send_with_sidekiq(mail_type, send_to_user, params, mail_config[:email_config] || current_account.primary_email_config, mail_type)
  end

  def users_to_notify(mail_type, workspace)
    agents = Account.current.admin_task_agents | workspace.leaders
    agents |= Account.current.workspace_admins([display_id]) if mail_type != :workspace_created && mail_type != :workspace_deleted
    agents
  end

  def notification_attr(notification_type)
    changed_attributes = {
      performed_by: User.current,
      sandbox_enabled: false,
      action_key: "workspace_marked_#{notification_type}_info",
      workspace_url: "#{Account.current.full_url}/ws/#{display_id}/admin/home",
    }
    if account.is_sandbox_account?
      changed_attributes[:sandbox_enabled] = true
      Sharding.select_shard_of(account.fetch_prod_account_id) do
        prod_account = Account.fetch_by_id(account.fetch_prod_account_id)
        changed_attributes[:prod_account_name] = prod_account.name
        changed_attributes[:prod_account_url] = prod_account.full_domain
      end
    end
    return changed_attributes, "mailer_notifier.security_notification.workspace_marked_#{notification_type}_subject"
  end

  def pop_rem_ws_field_configs(operation_type)
    cur_ws = Workspace.current
    Account.current.global_workspace_from_cache.make_current
    SERVICE_FORMS_WITH_WS_FIELD_SUPPORT.each do |form_name|
      fields = Account.current.safe_send(form_name).try(:fields) || []
      wsf = fields.detect(&:workspace_field?)
      wsf.try(:safe_send, operation_type)
    end
    ITIL_MODS_WITH_WS_FIELD_SUPPORT.each do |getter|
      wsf = Account.current.safe_send(getter).find_by(field_type: 'default_workspace')
      wsf.try(:safe_send, operation_type)
    end
    nil
  ensure
    Workspace.reset_current
    cur_ws.try(:make_current)
  end

  def associate_workspace_admins(item, params)
    ws_admin_user_ids = params[:user_ids]
    current_user_id = User.current.id
    ws_admin_user_ids += [current_user_id] if params['action'].eql?('create')
    ws_admin_user_ids.compact!
    ws_admin_user_ids.uniq!
    return if ws_admin_user_ids.blank?
    check_for_requesters(params)
    item.add_agent([current_user_id], false, fetch_template_type(item), false, params) unless ws_admin_user_ids.include?(current_user_id)
    item.add_agent(ws_admin_user_ids, true, fetch_template_type(item), false, params)
  end

  # Used for MSP use case alone. Currently only 12 notifications are overridable at client level.
  # The logic needs to be moved to sidekiq worker with proper UX supporting the same in the next releases.
  def manage_workspace_notification_preferences(item, override_flag)
    ActiveRecord::Base.transaction do
      override_flag ? clone_global_notifications(item) : Itil::EmailNotification.where(workspace_id: item.display_id).destroy_all
      item.update_preferences(:ws_specific_email_notifications, override_flag)
    end
  end

  def update_risk_threshold_preferences(item, params)
    updated_preferences = (item.preferences || {}).merge(change_risk_mapping: params[:change_risk_mapping])
    item.update(preferences: updated_preferences)
  end

  def category_name
    it_like_template? ? WORKSPACE_TYPE_NAMES[:it] : WORKSPACE_TYPE_NAMES[:business]
  end

  def permissible_domains_for_workspace
    return { allowed_domains: email_domains } if email_domains.present?
    { restricted_domains: Account.current.helpdesk_permissible_domains.pluck(:domain) }
  end

  private

  def clone_global_notifications(item)
    condition = { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }
    Itil::EmailNotification.overridable_ws_notifications.includes([:dynamic_notification_templates, :email_notification_agents]).where(condition).find_each do |notification|
      cloned_notification = notification.dup
      cloned_notification.assign_attributes(
        workspace_id: item.display_id,
        dynamic_notification_templates: notification.dynamic_notification_templates.map(&:dup),
        email_notification_agents: notification.email_notification_agents.map(&:dup)
      )
      cloned_notification.save!
    end
  end

  def update_ticket_fields(input)
    workspace_field = Account.current.ticket_fields.find_by(field_type: 'default_workspace')
    workspace_field.visible_in_portal = input
    workspace_field.editable_in_portal = input
    workspace_field.required_in_portal = input
    workspace_field.save
    Account.current.clear_ticket_fields_from_cache
  end

  def update_change_fields(input)
    change_workspace_field = Account.current.change_fields.find_by(field_type: 'default_workspace')
    field_options = JSON.parse(change_workspace_field[:field_options]) rescue {} if change_workspace_field[:field_options]
    field_options ||= {}
    field_options['meta'] ||= {}
    field_options['meta'].merge!({ visible_in_portal: input, editable_in_portal: input, required_in_portal: input }.deep_stringify_keys!)
    change_workspace_field.field_options = field_options
    change_workspace_field.save
    Account.current.clear_change_fields_from_cache
  end

  def render_email_template(workspace, template, options, performed_agent)
    workspace_name = workspace.name
    workspace_name = workspace_name.gsub(/_#{workspace.display_id}$/, '') if workspace_name.end_with?("_#{workspace.display_id}")
    Liquid::TemplateWrapper.parse(template).render(options.merge({
      'performed_agent_email' => performed_agent.email,
      'performed_agent' => performed_agent.name,
      'performed_time' => formatted_current_time,
      'service_desk_name' => portal_name,
      'service_desk_url' => Account.current.full_domain,
      'workspace_name' => workspace_name,
    }))
  end

  def portal_name
    Portal.current&.name.presence || Account.current.portal_name
  end

  def formatted_current_time
    Time.zone.now.strftime('%B %e %l:%M %p %Z')
  end

  def construct_inline_seed_params
    { workspace_id: display_id, workspace_name: name, template_type: Workspace::TEMPLATE_TYPE_BY_ID[template_type],
      primary: primary?, state: state, selected_request_type: selected_request_type, workspace_object: self }
  end

=begin
This method is responsible for:
  1. creation of instance_management_configurations
  2. deletion of instance_management_configurations
  Moving from single ws to multi ws mode, this will create ws_field im_configuration
  Moving from multi ws to single ws mode, this will delete ws_field im_configuration
=end
  def handle_workspace_im_configuration
    workspace_count = Account.current.workspaces_from_cache.length
    operation_type = begin
      case workspace_count
      when Workspace::SINGLE_WORKSPACE_LENGTH
        :remove_configuration
      when Workspace::MULTI_WORKSPACE_LENGTH
        :populate_configuration
      end
    end

    return if operation_type.nil?
    pop_rem_ws_field_configs(operation_type)
  end

  def check_for_requesters(params)
    return if params[:user_licenses].blank?
    workspace_requester_to_agent(requester_helper(params[:user_ids], params[:user_licenses]))
  end

  def fetch_template_type(item)
    Workspace::TEMPLATE_TYPE[:it] if item.it_like_template?
  end
end
