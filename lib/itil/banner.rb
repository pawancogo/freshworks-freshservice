module Itil::Banner
  include SubscriptionAdmin::SubscriptionHelper
  include TimeHelperMethods
  include Metering::Helper
  include ExplorePlanHelper::TrialSubscription
  include Itil::RouteHelper
  include DewHelper

  def list_banners
    current_user = User.current
    return unless current_user && current_user.agent?
    _output = []
    if current_account.instance_management_enabled? && current_account.cloned_account?
      _output << check_sandbox_scheduled_deletion_message
      _output << sandbox_account_message
    end
    _output << geo_limitation_consent_banner if show_geo_limitation_consent_banner?
    _output << assumed_identity_message_agent if is_assumed_user?
    _output << freshworks_security_upgrade if current_account.freshid_v2_sso_migration_in_progress? && ((!current_account.multi_account_msp_enabled? && (current_user.is_account_admin? || current_user.is_admin?)) ||
      current_account.multi_account_msp_enabled? && current_user.admin_task_privilege_in_org_accounts?)
    _output << delegator_header_message_agent if current_account.features_included?(:delegate_approvals)
    _output << payment_banners if show_payment_banner
    _output << freddy_copilot_metric_banner if current_account.show_freddy_copilot_notifications? && current_account.admin_eligible_for_copilot_banner?
    _output << custom_mailbox_error_banner if current_user.is_admin? && show_custom_mailbox_error_banner?
    _output << trans_expiry_message(:orchestration, 11) if Account.current.workflow_orchestration? && show_trans_message(:orchestration)
    _output << trans_expiry_message(:'E-Signature Requests', 33, I18n.t('esign_banner_info')) if show_trans_message(:e_signature) && current_user.privilege?(:edit_service_catalog)
    _output << trans_expiry_message(:webrequest, 35, I18n.t('webrequest.webrequest_transaction_message', percentage: @per_trans, mod: :webrequest)) if show_trans_message(:webrequest)
    _output << downgrade_or_cancel_banner unless current_account.is_sandbox?
    _output << freddy_copilot_banner if show_freddy_banner
    _output << downgrade_banner if current_user.is_admin?
    _output << oauth_banner if oauth_banner_enabled? && (current_user.is_account_admin? || current_user.is_admin?)
    _output << sandbox_header_message if current_account.is_sandbox?
    _output << activation_banner_message if current_user.active? && !current_user.primary_email.verified? && !Account.current.personalized_onboarding?
    _output << sandbox_expiry_header_message if current_account.is_sandbox? && 
      (current_user&.is_account_admin? || current_user.is_admin?)
    _output << trial_subscription_banner if current_account.try_higher_plan_enabled? && current_user&.is_account_admin?
    _output.concat(banner_from_subscription_table)
    _output << itsm_dap_banner if (current_user.is_admin? || current_user.is_account_admin?) && itsm_dap_banner_enabled?
    resultant = _output.compact
    return resultant, resultant.collect {|op| op[:index]}
  end

def json?(msg)
  begin 
    JSON.parse(msg)
  rescue Exception => e
    return nil
  end
end

  private

 def banner_from_subscription_table
  subscriptions = SubscriptionAnnouncement.active_announcements_filter
  _output = []
  subscriptions.each do |subs|
    next unless subs.criteria.present?
    criteria = subs.criteria
    load_announcement = true
    load_announcement &&= criteria['accountId'].blank? || criteria['accountId'].split(',').map(&:strip).include?(current_account.id.to_s)
    load_announcement &&= criteria['plans'].blank? || criteria['plans'].include?(current_account.subscription_from_cache.subscription_plan.name.to_s)
    load_announcement &&= criteria['account_state'].blank? || criteria['account_state'].include?(current_account.subscription_from_cache.state)
    load_announcement &&= check_permission_available(criteria)
    load_announcement &&= criteria['current_plan'].blank? || Account.current.features_included?(criteria['current_plan'].to_sym)
    load_announcement &&= criteria['account_type'].blank? || criteria['account_type'].include?(current_account.mode)
    _output << load_subscription_data(subs, criteria) if load_announcement
  end
  _output
end

  def check_permission_available(criteria)
    return true unless criteria['permissions'].present? && criteria['permissions'].any?
    criteria['permissions'].detect {|permission| User.current.privilege?(permission.to_sym)}
  end

  def load_subscription_data(subscription, criteria)
    message_json = json?(subscription.message)
    return unless message_json
    _class_map = {
      'Error' => 'warning',
      'Info' => 'info-normal'
    }
    type_cls = _class_map[criteria['type']] || 'info'
    _output = { criticality: type_cls , index: subscription.id }
    _output[:message] = message_json[User.current.language] || message_json['en']
    _output[:close] = criteria[:close] if !criteria[:close].nil?
    _output
  end

  def check_sandbox_scheduled_deletion_message
    sandbox_expiry_date = get_sandbox_downgrade_date
    if sandbox_expiry_date.present?
      _output = { criticality: 'info', close: false, index: 1 }
      expiry_in_days = [(sandbox_expiry_date.to_date - Time.zone.today).to_i, 0].max
      downgrade_msg = %( #{I18n.t('instance_management.sandbox_downgrade', count: expiry_in_days)} )
      _output[:message] = downgrade_msg
      _output
    end
  end

  def sandbox_account_message
    _output = { criticality: 'info', close: false, index: 1 }
    msg = %( #{I18n.t('instance_management.in_sandbox_account',  name: current_account.current_instance.name )} )
    _output[:message] = msg
    _output
  end

  def get_sandbox_downgrade_date
    additional_data = current_account.current_instance.additional_data
    return nil if additional_data.nil? || additional_data['scheduled_for_deletion'].nil?

    return Account.current.subscription.next_renewal_at.to_s if Account.current.cloned_instance.production?
    acc_id = Account.current.cloned_instance.parent_account_id
    Sharding.select_shard_of(acc_id) do
      Account.fetch_by_id(acc_id).subscription.next_renewal_at.to_s
    end
  end

  def assumed_identity_message_agent
    _output = {criticality: 'info',  close: false , index: 1}
    msg = %( #{I18n.t('header.assumed_text')} <b> #{User.current.name}</b> - )
    msg << ActionController::Base.helpers.link_to(I18n.t('revert_identity_link_msg'), revert_identity_users_path, :class => "link")
    _output[:message] = msg
    _output
  end

  def delegator_header_message_agent
    delegation = Itil::Delegation.current_delegation(User.current.id)
    is_delegate_eob_eof = !current_account.skip_delegate_eob_eof?
    if delegation
      _output = {criticality: 'info',  close: false , index: 2}
      msg = %( #{is_delegate_eob_eof ? I18n.t('header.delegate_approvals', delegatee_name: delegation.delegatee.name) : I18n.t('header.delegator_text', delegatee_name: delegation.delegatee.name)} #{I18n.t('general.from')} #{formated_date(delegation.start_date, format: :short_day_with_time_separated)})
      msg << %( #{I18n.t('general.to')} #{formated_date(delegation.end_date, format: :short_day_with_time_separated)}) unless delegation.end_date.nil?
      msg << %( - )
      msg << ActionController::Base.helpers.link_to(I18n.t('header.turn_off'), destroy_delegate_profiles_path, method: :delete, remote: true, class: "link remove-delegate")
      _output[:message] = msg
    end
    _output
  end

  def payment_banners
    criticality = grace_period_exceeded? ? 'warning' : 'info'
    _output = {criticality: criticality, index: 3}
    _output[:message] = "#{payment_banner_content}"
    _output[:filterParams] = { account_state: [Subscription::SUBSCRIPTION_TYPES[0], Subscription::SUBSCRIPTION_TYPES[4]] }
    _output
  end

  def freddy_copilot_metric_banner
    _output = {criticality: 'freddy', index: 999, close: true, copilotLicenseBanner: true}
    _output[:message] = "#{I18n.t('copilot_metric_banner_info', numberOfLicenses: current_account.available_co_pilot_count, agents: I18n.t('module_names.agents'))}"
    _output[:filterParams] = {}
    _output
  end

  def downgrade_or_cancel_banner
    _output = {}
    if show_downgrade_request_banner
      _output = {criticality: 'info', index: 4}
      subscription_config = ::Config.scheduled_subscription_config
      return {} if subscription_config.nil?
      _output[:message] = "#{downgrade_request_banner_content(subscription_config[:request_type])}"
      _output[:filterParams] = { account_state: [Subscription::SUBSCRIPTION_TYPES[0]] }
    elsif show_cancel_banner
      _output = {criticality: 'warning', index: 5}
      _output[:message] = "#{cancel_banner_content}"
      _output[:filterParams] = { account_state: [Subscription::SUBSCRIPTION_TYPES[0]] }
    end
    _output unless _output.blank?
  end

  def downgrade_banner
    {criticality: 'info',  close: true , index: 6, filterParams: { account_state: [Subscription::SUBSCRIPTION_TYPES[0]] }, message: I18n.t('tc_banner_info')} if current_account.redis_key_exists?(:downgrade_tc_banner)
  end

  def freddy_copilot_banner
    {criticality: 'info-normal', close: true, index: 34, filterParams: {custom_icon: true, custom_class: "#{dew_freddy_icon_enabled? ? 'freddy-dew-icon' : 'freddy-icon'}"}, message: CustomTranslate.by_cloud_strategy('freddy_banner_info')}
  end

  def sandbox_header_message
    if Workspace.multi_workspace_mode? && current_ws&.instance_of?(Workspace)
      message = (current_account.ws_prod?(current_ws) ? "#{I18n.t('sandbox.esm_sandbox_header_message')}" : "#{I18n.t('sandbox.esm_inactive_sandbox_header_message', workspace_name: current_ws.name)}")
      {criticality: 'info',  close: false , index: 7, message: message}
    else
      {criticality: 'info',  close: false , index: 7, message: "#{I18n.t('sandbox.sandbox_header_message')}"}
    end
  end

  def sandbox_expiry_header_message(esm_final_exp = false)
    return if current_account.instance_management_enabled?
    expiry_in = [(current_account.get_sandbox_expiry_date(esm_final_exp).to_date - Time.zone.today).to_i, 0].max if current_account.get_sandbox_expiry_date(esm_final_exp)
    {criticality: 'info',  close: false , index: 8, message: "#{I18n.t('sandbox.expiry_msg', expiry_in:expiry_in )}"} if expiry_in && expiry_in <= Sandbox::Constants::SB_EXPIRY_NOTIFICATION_DAYS
  end

  def new_sandbox_feature_header_message
    return unless current_account.instance_management_enabled?
    expiry = current_account.get_sandbox_expiry_date(false)
    expiry_in = [(expiry.to_date - Time.zone.today).to_i, 0].max if expiry
    return if expiry_in.nil?
    "#{I18n.t('sandbox.new_feature_msg', expiry_in: expiry_in )}"
  end

  def oauth_banner
    { criticality: 'warning',  close: false , index: 10, message: I18n.t('email_configs.oauth_banner', url: "#{current_account.full_url}/admin/email_configs") }
  end

  def oauth_banner_enabled?
    key = Redis::RedisKeys.key(:migrate_mailbox_to_oauth, current_account.id)
    BaseRedis.key_exists?(key)
  end

  def custom_mailbox_error_banner
    { criticality: 'warning',  close: false , index: 11, message: I18n.t('custom_mailbox_error_banner_title', email_config_url: resource_locator('admin_email_configs', :index)) }
  end

  def show_custom_mailbox_error_banner?
    return false unless current_account.custom_mailbox_enhancements? && current_account.features_included?(:mailbox)
    if Workspace.multi_workspace_mode?
      return false unless current_ws && current_ws.instance_of?(Workspace)
      current_account.ws_specific_custom_mailbox_errors.include?(current_ws.display_id)
    else
      current_account.custom_mailbox_errors?
    end
  end

  def freshworks_security_upgrade
    is_msp_enabled = current_account.msp_enabled? || current_account.multi_account_msp_enabled?
    no_days = (Date.parse(current_account.freshid_v2_sso_migration_details[:last_date]) - Date.today).to_i
    banner_info = (no_days <= 0) ? I18n.t('admin.security.index.migration_overdue') : I18n.t('admin.security.index.upgrade_freshworks_security', rem_days: no_days)
    if is_msp_enabled
      support_article_url = current_account.msp_enabled? ? 'https://support.freshservice.com/support/solutions/articles/50000003564' : 'https://support.freshservice.com/support/solutions/articles/50000003565'
      helpdesk_security_path = admin_security_index_path(open_pane: true)
    else
      support_article_url = 'https://support.freshservice.com/support/solutions/articles/50000003339-migrating-freshservice-sso-to-freshworks-organization'
      helpdesk_security_path = admin_security_index_path
    end
    {criticality: 'info',  close: false , index: 12, message: "#{banner_info} <a href='#{support_article_url}' target='_blank' rel='noreferrer noopener'>#{I18n.t('common.learn_more')}</a> | <a href=#{helpdesk_security_path}>#{I18n.t('common.get_started')}</a>"}
  end

  def show_trans_message(mod)
    @per_trans = metering_method(mod, :check_trans_threshold)
    @per_trans
  end

  # orch index used here are 1150, 1180, 1190
  # esign index used here are 3350, 3380, 3390
  # webrequest index used here are 3550, 3580, 3590
  def trans_expiry_message(mod, index_val, msg = nil)
    index_num = "#{index_val}#{@per_trans}".to_i
    subscription_url = current_account.subscription_url
    message = msg || "#{I18n.t('orchestration.orchestration_transaction_message', percentage: @per_trans, mod: mod, link: subscription_url)}"
    {criticality: 'info',  close: true , index: index_num, message: message, workflow: true}
  end

  def activation_banner_message
    activation_url = send_invite_activation_path(User.current)
    email = User.current.email
    {criticality: 'info',  close: false , index: 13, message: "<span class='activation-mail-banner'><span>#{I18n.t('admin_onboarding.account_verification_message.activation_banner', user_email: email)}<a class='activation-link ml12' tabindex='0' data-activation-email='#{email}' data-activation-url='#{activation_url}' >#{I18n.t('admin_onboarding.account_verification_message.resend_email')}</a></span><span class='close_full_banner close-notify' id='activation-banner-reminder' data-index='13'><i class='ficon ficon-close'></i></span></span>"}
  end

  def itsm_dap_banner
    calendly_link = "https://www.freshworks.com/freshservice/bookings/?utm_source=Admin%20Page"
    dap_learn_more_path = "https://www.freshworks.com/product-adoption/"
    {criticality: 'info',  close: true , index: 14, filterParams: { account_state: [Subscription::SUBSCRIPTION_TYPES[0]] }, message: "<b>#{I18n.t('itsm_dap_banner_title')}: </b>#{I18n.t('itsm_dap_banner_message')}<br><a href='#{calendly_link}' target='_blank'>#{I18n.t('schedule_now')}</a> | <a target='blank' href='#{dap_learn_more_path}'>#{I18n.t('collaboration.admin_page.learn_more')}</a>"}
  end

  def itsm_dap_banner_enabled?
    # Is being hardset to false temporarily. Once needed we can go back to old logic. We need to update ITSM_DAP_BANNER_TEMP_DISABLED to false or best yet remove that completely from the code
    current_account.subscription_from_cache.cmrr < 3300 && !(BaseRedis.smembers(Redis::RedisKeys::ITSM_DAP_BANNER_DISABLED).include?(current_account.id.to_s)) && BaseRedis.get_key(Redis::RedisKeys::ITSM_SHOW_DAP_BANNER).to_s.to_bool
  end

  def trial_subscription_banner
    banner_details, index_value = explore_plan_banner_details
    return unless banner_details
    # index 15,16,17 is used when explore plan is active, 18 is used during cancellation.
    { criticality: 'info',  close: true , index: index_value, message: banner_details }
  end

  def current_ws
    @current_ws ||= begin
      workspaces = User.current.user_workspaces(:view_admin).presence || User.current.user_workspaces(:manage_tickets)
      return if workspaces.blank?
      workspace = workspaces.detect { |ws| ws.display_id.eql?(cookies['current_workspace_id'].presence&.to_i) }
      workspace ||= workspaces.detect { |ws| ws.primary.eql?(true) || ws.template_type.eql?(Workspace::TEMPLATE_TYPE[:global]) } || workspaces.first
      workspace
    end
  end

  def geo_limitation_consent_banner
    _output = { criticality: 'info-normal', close: true, index: 21 }
    msg = " #{I18n.t('geo_limitation_consent_banner_info')} "
    msg << ActionController::Base.helpers.link_to(
      I18n.t('common.get_started'),
      url_generator(Freddy::CopilotConstants::FREDDY_FEATURES_ADMIN_PATH),
      class: "link"
    )
    _output[:message] = msg
    _output[:filterParams] = { custom_icon: true, custom_class: 'geo-announcement-icon' }
    _output
  end

  def show_geo_limitation_consent_banner?
    Account.current.ai_copilot_sts_geo_slider? && FreddyConfigs.similar_incident_suggester_enabled? && !FreddyConfigs.geo_limitation_consent?
  end
end
