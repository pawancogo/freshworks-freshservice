# frozen_string_literal: true
module Admin::GettingStartedHelper
  GET_STARTED_URL = '/get-started'
  SIGNUP_USER_ACTIVATION_URL = '/get-started/user-activation'
  ONBOARDING_PATH = '/admin/getting_started/'
  # Endpoints permitted until the department selection (primary workspace creation) process is completed for ESM cloud accounts.
  WS_SIGNUP_WHITELISTED_PATHS = ['/mobile/settings/mobile_configurations_v2', "#{::API_V2_PATH}/bootstrap/account", GET_STARTED_URL].freeze

  private

  def current_workspace
    @current_workspace ||= begin
      Workspace.current || Workspace.current_workspace(cookies['current_workspace_id'])
    end
  end

  def workspace_onboarding_guide_v2?
    onboarding_progress_config.key?(:create_workspace)
  end

  def ws_setup_items
    workspace_onboarding_guide_v2? ? ws_setup_items_v2 : ws_setup_items_v1
  end

  def ws_setup_items_v1
    ws_setup_items = {
      ws_setup_email: { class_name: "ws_setup_email", privilege: true},
      invite_team: { class_name: "invite_team", privilege: true },
      ws_service_catalog: { class_name: "ws_service_catalog", privilege: Account.current.features_included?(:service_catalog) },
      ticket_form_manager: { class_name: "ticket_form_manager", privilege: true},
      automate_workflow: { class_name: "automate_workflow", privilege: current_account.workflow_feature_enabled?},
      publish_workspace: { class_name: "publish_workspace", privilege: true}
    }
    ws_setup_items.select { |_k, v| v[:privilege] }
  end

  def ws_setup_items_v2
    ws_setup_items = {
      create_workspace: { class_name: "create_workspace", privilege: true, list_icon: "icon-checkmark2"},
      ws_setup_email: { class_name: "ws_setup_email", privilege: true, list_icon: "icon-checkmark2"},
      ws_service_catalog: { class_name: "ws_service_catalog", privilege: Account.current.features_included?(:service_catalog), list_icon: "icon-checkmark2" },
      knowledge_base: { class_name: "knowledge_base", privilege: true, list_icon: "icon-checkmark2"},
      publish_workspace: { class_name: "publish_workspace_v2", privilege: true, list_icon: "ficon-publish-arrow"}
    }
    ws_setup_items[:create_workspace] = { class_name: "create_workspace_insetup", privilege: true, list_icon: "icon-checkmark2" }
    ws_setup_items[:publish_workspace] = { class_name: "publish_workspace_insetup_v2", privilege: true, list_icon: "ficon-publish-arrow" }
    ws_setup_items.select { |_k, v| v[:privilege] }
  end

  def setup_email_items
    {
      gmail: { img: "user_onboarding/gmail.png", class: "gmail" },
      outlook: { img: "user_onboarding/microsoft.png", class: "microsoft" },
      other: { img: "user_onboarding/other-email.png", class: "other" }
    }
  end

  def setup_email_items_v2
    {
      gmail: { img: 'email/gmail_icon.svg', class: 'gmail', title: 'mailbox.gmail', desc: 'mailbox.connect_via_oauth' },
      outlook: { img: 'email/outlook_icon.svg', class: 'microsoft', title: 'mailbox.microsoft_outlook', desc: 'mailbox.connect_via_oauth' },
      other: { img: 'email/custom_email.svg', class: 'other', title: 'mailbox.custom_email_server', desc: 'mailbox.connect_via_smtp_imap' }
    }
  end

  def total_items_length
    ws_setup_items.length
  end

  def completed_items_length
    onboarding_progress_config.length
  end

  def onboarding_progress_config
    if secondary_workspace?
      Config.onboarding_progress_ws_config(current_workspace) || {}
    else
      Config.nuo_progress_config || {}
    end
  end

  def percent_completed
    # When the current agent have no privileges to view any basic/advanced steps
    return 100 if total_items_length == 0
    ((completed_items_length.to_f / total_items_length.to_f) * 100.0).round(-1)
  end

  def show_recommended_for_you?
    privilege?(:admin_tasks) && is_trial_account?
  end

  def can_access_ws_onboarding_guide?
    (privilege?(:admin_tasks) || (current_user.present? && current_user.user_roles.exists?(workspace_id: current_workspace.try(:display_id), role_id: [Role.account_admin_role.id, Role.workspace_admin&.id])))
  end

  def show_ws_get_started?
    !current_workspace.try(:default_workspace?) && !current_workspace.try(:global_workspace?) && current_workspace.try(:draft?) && can_access_ws_onboarding_guide?
  end

  def secondary_workspace?
    Workspace.current.present? && !Workspace.current.try(:default_workspace?) && !Workspace.current.try(:global_workspace?)
  end

  def available_agents
    return 0 if current_account.subscription_from_cache.trial?
    current_account.subscription.agent_limit - current_account.full_time_agents.size
  end

  def available_business_agent_licenses
    return 0 unless Account.current.business_agent_type_addon?
    current_account.subscribed_business_agent_licenses - current_account.business_agent_count
  end

  def primary_workspace?
    (Workspace.single_workspace_mode || Workspace.current.try(:default_workspace?))
  end

  def partial_path
    WorkspaceStrategies::Helpers::AccountOnboarding.fetch('onboarding_partial_path', primary_workspace: primary_workspace?)
  end

  def onboarding_questionnaire
    WorkspaceStrategies::Helpers::AccountOnboarding.fetch('onboarding_questionnaire')
  end

  def ws_field_visible_to_customer?
    workspace_field = Account.current.ticket_fields.find_by(field_type: 'default_workspace')
    workspace_field.visible_in_portal
  end

  # @return [String] i18n context for cloud type. Possible values: esm_, msp_ and empty string for ITSM
  def i18n_key_context
    return 'esm_' if current_account.esm_cloud_type?
    WorkspaceStrategies::Helpers::AccountOnboarding.fetch('i18n_key_context')
  end

  def show_progress_banner?
    show_ws_get_started? && (percent_completed < 100)
  end

  def config_progress
    Hash[ws_setup_items.keys.collect { |v| [v, nil] }].merge(onboarding_progress_config)
  end

  def save_basic_setup_progress
    data = onboarding_progress_config
    return if data.dig(onboarding_key) == true && !params[:item_value]
    data[onboarding_key] = params[:item_value].nil? ? true : params[:item_value]
    if secondary_workspace?
      data[:workspace] = Workspace.current
      Config.onboarding_progress_ws = data
    else
      Config.nuo_progress = data
    end
    update_lead_to_crm
  end

  def questionnaire_setup_mandatory_enabled?
    @questionnaire_setup_mandatory_enabled ||= Account.current && Account.current.questionnaire_setup_mandatory? && Account.current.primary_trial_account? && User.current.try(:email) == Account.current.admin_email
  end

  def redirect_to_questionnaire_setup_page
    return if controller_path.eql?('admin/getting_started') || !request.method.eql?('GET')
    redirect_to GET_STARTED_URL
  end

  def questionnaire_setup_pending?
    Account.current && !Account.current.esm_cloud_type? && User.current && Config.nuo_progress_config&.dig(:personalization).blank?
  end

  def signup_user_activation_mandatory_enabled?
    @signup_user_activation_mandatory_enabled ||= Account.current.grow_usr_act_mandate? && Account.current.primary_trial_account? && User.current.try(:email) == Account.current.admin_email
  end

  def signup_user_activation_pending?
    Account.current && User.current && signup_user_activation_mandatory_enabled? && current_user.active? && !current_user.primary_email.try(:verified?)
  end

  def redirect_to_signup_user_activation_page
    return if controller_path.eql?('admin/getting_started') || !request.method.eql?('GET')
    redirect_to SIGNUP_USER_ACTIVATION_URL
  end

  def update_lead_to_crm
    return unless Rails.env.production?
    answers = params[:item_value]
    return if answers.nil?
    begin
      payload = Interstellar::PayloadBuilder.new('update_lead').build_payload(answers)
      SidekiqWorker.enqueue_at(5.minutes.from_now, Interstellar::CustomEventsWorker, payload ) if payload.present?
    rescue StandardError => e
      Rails.logger.error("Failed to update lead to interstellar: #{Account.current.id}, #{e.message} : #{e.backtrace}")
    end
  end
end
