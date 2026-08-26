class Account < ApplicationRecord
  self.primary_key = :id

  include Mobile::Actions::Account
  include Cache::Memcache::Account
  include Redis::RedisKeys
  include Redis::OthersRedis
  include Redis::TicketsRedis
  include AccountConstants
  include ::UtilityConcerns::CentralService
  include AccountAdditionalSettings::Flags
  include Sandbox::Utils
  include ::InfraConcerns::BigBrother
  include FeatureRedis
  include Billing::Helper::AccountSubscriptionHelper
  include Subscription::CloudTypes::AccountHelper
  include ::FreshidConcerns::Syncable
  include TimeTracking::Actions::TimeEntryFormActions

  enum mode: ACCOUNT_MODES

  has_many_attachments

  pod_filter "id"

  concerned_with :associations, :constants, :validations, :callbacks, :itil_associations, :itil_account, :freshid_methods

  include ::Account::Associations
  include ::Account::Constants
  include ::Account::Validations
  include ::Account::Callbacks

  # Callbacks will be executed in the order in which they have been included.
  # Included rabbitmq callbacks at the last
  include RabbitMq::Publisher #For Team Huddle
  include FreshreleaseConfig # For Freshrelease update on change domain
  include AccountSignup::FeaturesSetup # added as part of esm_essentials_signup.
  include AccountSignup::SignupHelper
  include Metering::Helper

  include ::Account::ItilAssociations
  include ::Account::ItilAccount
  include ::Account::FreshidMethods

  xss_sanitize  only: [:name, :helpdesk_name], plain_sanitizer: [:name, :helpdesk_name]

  after_commit :signup_to_fluffy, on: :create

  after_commit :signup_to_citadel, on: :create

  after_rollback :remove_stale_domain_mapping, on: :create

  attr_accessor :user, :plan, :plan_start, :creditcard, :address,
                :org_create, :freshid_version, :org_domain, :fs_cookie, :signup_details, :cloned_account, :multi_ws_source_account, :detached_clone_account
  scope :active_accounts, -> { where([" subscriptions.state != 'suspended' "]).joins(:subscription) }

  scope :suspended_accounts, -> { where([" subscriptions.state = 'suspended' "]).joins(:subscription) }

  scope :trial_accounts, -> { where([" subscriptions.state = 'trial' "]).joins(:subscription) }

  scope :free_accounts, -> { 
    where([" subscriptions.state IN ('free','active') and subscriptions.amount = 0 "]).joins(:subscription)
  }

  scope :paid_accounts, -> { 
    where([" subscriptions.state = 'active' and subscriptions.amount > 0 "]).joins(:subscription) 
  }

  scope :premium_accounts, -> { where(premium: true) }
              
  scope :non_premium_accounts, -> { where(premium: false) }
  
  alias_method :offboarding_form, :employee_offboarding_form

  Limits = {
    'agent_limit' => Proc.new { |a| a.full_time_agents.count }
  }
  
  Limits.each do |name, meth|
    define_method("reached_#{name}?") do
      return false unless self.subscription
      self.subscription.send(name) && self.subscription.send(name) <= meth.call(self)
    end
  end

  has_features do
    PLANS_AND_FEATURES.each_pair do |k, v|
      feature k, :requires => ( v[:inherits] || [] )
      v[:features].each { |f_n| feature f_n, :requires => [] } unless v[:features].nil?
      SELECTABLE_FEATURES.keys.each { |f_n| feature f_n }
    end
  end

  def sandbox_account=(value)
    @sandbox_account = value
  end

  def data_imports
    Admin::DataImport.admin_imports
  end

  def last_data_import
    data_imports&.last
  end

  def sandbox_account?
    @sandbox_account
  end

  # since name is not readable to indicate sandbox adding new method sandbox?, wil clean this post GA
  def cloned_account?
    cloned_account || account_additional_settings_from_cache&.additional_settings&.dig(:cloned_account)
  end
  alias_method :im_sandbox?, :cloned_account?

  def detached_clone_account?
    detached_clone_account || account_additional_settings_from_cache&.additional_settings&.dig(:detached_clone_account)
  end

  def cloned_instance_sync_completed?
    return true unless cloned_account? # New account signup
    # scenario: sandbox account clone(false) and workspace signup(true)
    return @cloned_instance_status_completed if defined?(@cloned_instance_status_completed)
    @cloned_instance_status_completed = current_instance.completed?
  end
  # Clean Up - Post Old SB Deprecation
  def old_sandbox?
    has_sandbox? || is_sandbox_account?
  end

  def problem_activities_to_central?
    return @problem_activities_v2 if defined?(@problem_activities_v2)
    @problem_activities_v2 = NewFeature.greater_than?(:problem_activities, id)
  end

  def prod_account_id=(value)
    @prod_account_id = value
  end

  # account mode sent as sku for marketplace use
  def marketplace_sku
    account_sku = "#{MarketplaceConfig::TENANT_NAME}_#{cloud_type}"
    if itsm? && itam_powered_from_device42? && cloud_type != :esm
      "#{account_sku}_d42"
    else
      account_sku
    end
  end

  def msp_website_signup=(msp_website_signup)
    @legacy_msp_flag = msp_website_signup.to_s.to_bool
  end

  def multi_account_msp_signup=(multi_acc_msp)
    @multi_account_msp_flag = multi_acc_msp.to_s.to_bool
  end

  def multi_account_msp_signup?
    @multi_account_msp_flag
  end

  def msp_website_signup?
    @legacy_msp_flag
  end

  def ehawk_reputation_score
    if self.conversion_metric
      self.conversion_metric.spam_score
    else
      begin
        key = Redis::RedisKeys.key(:account_sign_up_params,self.id)
        signup_params_json = get_others_redis_key(key)
        return 0 unless signup_params_json
        signup_params = JSON.parse(signup_params_json)
        signup_params["api_response"]["status"]   
      rescue Exception => e
        Rails.logger.debug "Exception caught #{e}"
        0
      end
    end
  end

  def collaboration_enabled?
   @collboration ||= self.features_included?(:collaboration) && self.collab_settings.present? 
  end

  def dispatcher_observer_disabled?
    @dispatcher_observer_disabled ||= BaseRedis.key_exists?(Redis::RedisKeys.key(:disabled_dispatchr_observer, self.id))
  end

  def observer_disabled?
    @observer_disabled ||= BaseRedis.key_exists?(Redis::RedisKeys.key(:disable_ui_dispatchr_observer, self.id))
  end

  def iris_enabled?
    @iris_enabled ||= BaseRedis.key_exists?(Redis::RedisKeys.key(:iris_service, self.id))
  end

  def workload_management_enabled?
    @wlm_enabled ||= workload_management? && get_wlm_config[:enabled]
  end

  def permissible_domains
    helpdesk_permissible_domains_from_cache.join(",")
  end

  def permissible_domains=(list)
    self.helpdesk_permissible_domains_attributes = CustomNestedAttributes.new(list, self).helpdesk_permissible_domains_attributes if list.present? || permissible_domains.present?
  end

  def active_groups
    active_groups_in_account(id)
  end

  def primary_email_config
    # Once the MPS team finalizes a design pattern for this, we will refactor this line.
    (msp? ? Workspace.global_workspace : Workspace.primary_workspace).try(:primary_email_config) || super
  end

  def restricted_helpdesk?
    portal_config?(:restricted_helpdesk)
  end

  def clear_helpdesk_permissible_domains_configs_from_cache
    clear_helpdesk_permissible_domains_from_cache
  end

  def multiple_portals_itsm_enabled?
    features_included?(:multiple_portals_itsm) && esm_multiple_portals_itsm? && !Account.current.msp_enabled?
  end

  def multiple_portals_feature_enabled?
    esm_multiple_portals_itsm? && features_included?(:multiple_portals_itsm)
  end

  def user_basic_info_field_group
    @basic_information_group ||= user_field_groups_from_cache.find { |group| group.name == UserFieldGroup::BASIC_INFORMATION_GROUP_NAME }
  end

  def user_additional_info_field_group
    @additional_information_group ||= user_field_groups_from_cache.find { |group| group.name == UserFieldGroup::ADDITIONAL_INFORMATION_GROUP_NAME }
  end

  def reseller_paid_account?
    account_additional_settings_from_cache.additional_settings[:paid_by_reseller] || false
  end

  # dirty hack to add user here. but the method is called in account scope everywhere.
  def is_analytics_enabled?
    !(self.analytics_disabled? || (User.current && User.current.analytics_disabled?))
  end

  def explore_plan_enabled?
    (subscription_from_cache.active? && is_analytics_enabled?) || explore_plan_enabled_account?
  end

  def try_higher_plan_enabled?
    try_higher_plan? && !Account.current.subscription.enterprise_plan? && subscription_from_cache.active? && ExplorePlan.try_higher_plan_accounts.include?(id.to_s)
  end

  def active_trial_subscription
    @active_trial_subscription ||= trial_subscriptions.find_by(status: ExplorePlan::TrialSubscription::TRIAL_STATUSES[:active])
  end

  def fetch_active_explore_plan_name
    SubscriptionPlan::SUBSCRIPTION_PLAN_NAME_BY_ID[active_trial_subscription.trial_plan] if active_trial_subscription.present?
  end

  def build_default_password_policy user_type
    if (user_type == PasswordPolicy::USER_TYPE[:contact])
      self.build_contact_password_policy(
        policies: FDPasswordPolicy::Constants::DEFAULT_PASSWORD_POLICIES,
        configs: FDPasswordPolicy::Constants::DEFAULT_CONFIGS,
        signup: true
        )
    elsif (user_type == PasswordPolicy::USER_TYPE[:agent])
      self.build_agent_password_policy(
        policies: FDPasswordPolicy::Constants::DEFAULT_PASSWORD_POLICIES,
        configs: FDPasswordPolicy::Constants::DEFAULT_CONFIGS,
        signup: true
        )
    end
  end

  def business_agent_type_addon?
    is_sandbox? ? prod_addons.dig(:business_agents) : addons_from_cache.dig(:business_agents)
  end

  def disabled_v2_api_basic_auth?
    redis_key_value = BaseRedis.get_key(Redis::RedisKeys::DEPRECATED_V2_API_BASIC_AUTH)
    Account.current.basic_auth_api_v2_deprecation? && redis_key_value.present?
  end

  class << self # class methods

    def reset_current_account
      Thread.current[:account] = nil
    end
    alias_method :reset_current, :reset_current_account

    def actual_customer_count
      Account.distinct(true).joins(:subscription_payments).count('id')
    end

    def current
      Thread.current[:account]
    end

    def fetch_all_active_accounts
      results = Sharding.run_on_all_shards do
        Account.where("subscriptions.next_renewal_at > now()").joins(:subscription).all
      end
    end

    def array_proto_legacy_fallback?
      MemoizeUntil.min(:array_proto_legacy_fallback) do
        BaseRedis.key_exists?(Redis::RedisKeys::ARRAY_PROTO_LEGACY_FALLBACK)
      rescue
        true
      end
    end

    protected :fetch_all_active_accounts
  end
  
  def installed_apps_hash
    installed_apps_from_cache
  end
  
  def can_add_agents?(agent_count)
    subscription.agent_limit.nil? or 
      (subscription.agent_limit >= (agent_count + full_time_agents.count))
  end

  # fr_pm_enabled? method can be used in places where ONLY NEW GEN PM check is needed
  def fr_pm_enabled?
    Account.current.features_included?(:fr_project) && Account.current.fr_app.present?
  end

  def workload_management?
    features_included?(:workload_management)
  end

  def devops_platform_enabled?
    return @devops_platform_enabled if defined?(@devops_platform_enabled)
    @devops_platform_enabled = Account.current.features_included?(:devops_platform) && itil_enabled?
  end

  def work_schedule_enabled?
    return @work_schedule_enabled if defined?(@work_schedule_enabled)
    @work_schedule_enabled = features_included?(:work_schedule)
  end

  def route_iq_enabled?
    return @route_iq if defined?(@route_iq)
    @route_iq = features_included?(:route_iq)
  end

  def change_risk_management_enabled?
    return @itsm_change_risk_mgmt if defined?(@itsm_change_risk_mgmt)
    @itsm_change_risk_mgmt = Account.current.itsm_change_risk_mgmt? && itil_enabled?
  end

  def change_risk_survey_enabled?
    return @itsm_change_risk_survey if defined?(@itsm_change_risk_survey)
    @itsm_change_risk_survey = Account.current.itsm_change_risk_survey? && change_risk_management_enabled?
  end

  def skill_based_routing_enabled?
    return @skill_based_routing if defined?(@skill_based_routing)
    @skill_based_routing = features_included?(:skill_based_routing)
  end

  def freddy_skillsets_feature_enabled?
    return @freddy_skillsets if defined?(@freddy_skillsets)
    @freddy_skillsets = features_included?(:freddy_skillsets)
  end

  def freddy_skillsets_enabled?
    freddy_skillsets? && freddy_skillsets_feature_enabled?
  end

  def agent_add_in_process_key(type)
    Redis::RedisKeys.key("#{type}_addition_in_process_count".to_sym, id)
  end

  def agents_in_account(license_type = nil)
    license_type = license_type || Agent::LICENSE_TYPE_REVERSE_MAPPING_STR_VALUES['it']
    # this will exclude the FS support agents.
    return agents_from_cache.count { |a| a.occasional == false && a.license_type == license_type && a.agent_type != 'fs_support' } if Account.current.er_fw_support_mode?
    agents_from_cache.find_all { |a| a.occasional == false && a.license_type == license_type }.count
  end

  def agents_including_inprocess_in_account(license_type = nil)
    agents_in_account(license_type) + BaseRedis.get_key(agent_add_in_process_key(license_type)).to_i
  end

  def available_agent_licence(agent_limit, license_type)
    # available count will be total agent license of account, subtract already present agents and in process of agent creation
    agent_limit - agents_including_inprocess_in_account(license_type)
  end

  def check_agent_limit(agent_limit = nil, license_type = nil)
    return false if subscription&.agent_limit.blank?
    limit_reached = true
    license_type ||= Agent::LICENSE_TYPE_REVERSE_MAPPING_STR_VALUES['it']
    agent_limit ||= ( license_type.eql?(Agent::LICENSE_TYPE_REVERSE_MAPPING_STR_VALUES['it']) ? subscription.agent_limit : subscribed_business_agent_licenses)
    if available_agent_licence(agent_limit, license_type) > 0
      key = agent_add_in_process_key(license_type)
      redis_value = BaseRedis.incr_key(key)
      BaseRedis.set_expiry(key, 60)
      limit_reached = false
      no_of_agents_in_account = agents_in_account(license_type)
      if (redis_value + no_of_agents_in_account) > agent_limit
        BaseRedis.decr_key_with_expiry(key, 60)
        Rails.logger.tagged("REVERT-AGENT-INPROCESS-REDIS-INCREMENT-#{id}") { Rails.logger.info("total agent count: #{no_of_agents_in_account} :: redis_value: #{redis_value}") }
        limit_reached = true
      end
    end
    limit_reached
  end

  def agent_limit_reached?(agent_limit, license_type = nil)
    license_type = license_type || 'it_agent'
    agent_limit && agents_in_account(license_type) >= agent_limit
  end

  def get_max_display_id
    ticket_dis_id = self.ticket_display_id
    max_tkt_dis_id = tickets.maximum('display_id') || 0
    max_archived_tkt_dis_id = ticket_archival? ? (archived_tickets.maximum('display_id') || 0) : 0
    max_dis_id = [max_tkt_dis_id, max_archived_tkt_dis_id].max
    return (ticket_dis_id > max_dis_id) ? ticket_dis_id : max_dis_id + 1
  end

  def get_ticket_display_id
    max_display_id = self.get_max_display_id rescue 0
    redis_display_id = if self.features_included?(:redis_display_id)
      newrelic_begin_rescue { RedisDisplayId.get(Redis::RedisKeys.key(:ticket_display_id, self.id))}
    end.to_i
    (max_display_id > redis_display_id) ? max_display_id : redis_display_id
  end

  def domain_ownership_txt
    Digest::SHA256.hexdigest("#{self.id}:#{self.created_at.to_i}")
  end

  def account_managers
    user_roles_condition = { user_roles: { role_id: get_role_ids(:manage_account), workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID } }
    get_admin_users(user_roles_condition)
  end

  def admin_task_agents
    user_roles_condition = {user_roles: {role_id: get_role_ids(:admin_tasks), workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID}}
    get_admin_users(user_roles_condition)
  end

  def workspace_admins(workspace_ids)
    admin_role_ids = get_role_ids(:manage_workspace) |
      get_role_ids(:manage_agents)
    get_admin_users({ user_roles: { role_id:  admin_role_ids, workspace_id: workspace_ids } })
  end

  def global_admins_excl_primary_ws_admins
    get_admin_users(user_roles: { role_id: get_role_ids(:admin_tasks), workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }).where.not(id: technicians.joins(:user_roles).where(user_roles: { role_id: Role.workspace_admin.id, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID }))
  end

  # In ITSM multi workspace accounts, different roles can be configured for each workspace
  def workspace_level_permissions?
    itsm? && more_than_one_workspace?
  end

  def get_role_ids(privilege)
    roles.select { |role| role.privilege?(privilege) }.map(&:id)
  end

  def get_roles_for_privileges(privilege_list = [])
    roles.select { |role| (role.abilities & privilege_list).present? }&.map(&:id)
  end

  def get_admin_users(user_roles_condition)
    technicians.joins(:user_roles).where(user_roles_condition)
  end

  # Does the account qualify for a particular subscription plan
  # based on the plan's limits
  def qualifies_for?(plan)
    Subscription::Limits.keys.collect {|rule| rule.call(self, plan) }.all?
  end

  def domain
    @domain ||= self.full_domain.blank? ? '' : self.full_domain.split('.').first
  end

  def domain=(domain)
    domain.downcase! if domain.present?
    @domain = domain
    self.full_domain = "#{domain}.#{AppConfig['base_domain'][Rails.env]}"
  end
  
  def default_friendly_email
    primary_email_config.friendly_email
  end

  def default_friendly_email_personalize(user_name)
    primary_email_config.friendly_email_personalize(user_name)
  end
  
  def default_email
    primary_email_config.reply_email
  end

  def aloha_signup?
    RequestStore.store[:aloha_signup].present? || BaseRedis.key_exists?(Redis::RedisKeys::SIGNUP_VIA_ALOHA % { account_id: id })
  end

  def to_s
    name.blank? ? full_domain : "#{name} (#{full_domain})"
  end
  
  #Will be used as :host in emails
  def host
    main_portal_from_cache.portal_url.blank? ? full_domain : main_portal_from_cache.portal_url
  end
  
  def full_url
    "#{url_protocol}://#{host}"
  end

  def full_domain_url
    "#{main_url_protocol}://#{full_domain}"
  end

  def url_protocol
    if main_portal_from_cache.portal_url.blank?
      main_url_protocol
    else
      main_portal_from_cache.ssl_enabled? ? 'https' : 'http'
    end
  end

  def main_url_protocol
    self.ssl_enabled? ? 'https' : 'http'
  end
  
  #Helpdesk hack starts here
  def reply_emails
    to_ret = (email_configs.exclude_archived_ws.collect { |ec| [ec.id, ec.friendly_email] }).sort
    to_ret.empty? ? [[ nil, "support@#{full_domain}" ]] : to_ret #to_email case will come, when none of the emails are active.. 
  end
  #HD hack ends..

  #Helpdesk hack starts here
  def reply_personalize_emails(user_name)
    to_ret = (email_configs.exclude_archived_ws.collect { |ec| [ec.id, ec.friendly_email_personalize(user_name)] }).sort
    to_ret.empty? ? [[ nil, "support@#{full_domain}" ]] : to_ret #to_email case will come, when none of the emails are active.. 
  end
  #HD hack ends..

  def from_emails
    features_included?(:personalized_email_replies) ? reply_personalize_emails(User.current&.name) : reply_emails
  end
  
  def support_emails
    to_ret = email_configs.collect { |ec| ec.reply_email }
    to_ret.empty? ? [ "support@#{full_domain}" ] : to_ret #to_email case will come, when none of the emails are active.. 
  end

  def get_ignorable_support_emails
    all_email_configs.pluck("LOWER(reply_email), LOWER(to_email)").flatten
  end

  def portal_name
    main_portal_from_cache.name
  end

  def portal_url_for_agents
    WorkspaceStrategies::Helpers::AgentGroup.fetch('portal_url')
  end

  # Sentient things start here, can move to lib some time later - Shan
  def make_current
    Thread.current[:account] = self
  end
  #Sentient ends here

  def add_new_gen_pm
    (!features_included?(:project) || !non_default_projects_exists?) && !old_gen_fr_exists? && freshid_org_v2_enabled?
  end

  def new_gen_pm_enabled?
    fr_pm_enabled? && freshid_bundle_id.present?
  end

  def remove_features_of(s_plan)
    p_features = PLANS_AND_FEATURES[s_plan]
    unless p_features.nil?
      p_features[:inherits].each { |p_n| remove_features_of(p_n) } unless p_features[:inherits].nil?
      
      features.send(s_plan).destroy
      p_features[:features].each { |f_n| features.send(f_n).destroy } unless p_features[:features].nil?
    end
  end

  def add_features(feature_list, new_plan_name = plan_name)
    # On plan upgrade/downgrade, check if feature is defined in ERM and Enabled for current_plan
    # If feature not defined in ERM, then it will be enabled
    feature_list.select! { |feature| Erm.enabled_for_plan?(feature, new_plan_name, true) }
    features.build(*feature_list)
    handle_sandbox_data({restore: true}) if features_included?(:sandbox)
  end

  def remove_feature(feature)
    features.send(feature).destroy
  end

  def portal_config?(config)
    (Portal.current || main_portal_from_cache).config_enabled?(config)
  end

  def update_rfc_for_portal_config(change_request_group_ids)
    return unless Account.current.mee_multiple_portals_erm?
    main_portal_from_cache.update_column(:configs, main_portal_from_cache.configs.deep_merge({change_request_group_ids: change_request_group_ids}))
  end

  def ticket_type_values
    ticket_fields.type_field.first.picklist_values
  end

  def incident_enabled_workspaces
    @incident_enabled_workspaces ||= Workspace.incident_enabled_workspaces(ws_ticket_types)
  end

  def major_incident_enabled_workspaces
    @major_incident_enabled_workspaces ||= Workspace.major_incident_enabled_workspaces(ws_ticket_types)
  end

  def ws_ticket_types
    @ws_ticket_types ||= begin
      type_field = Helpdesk::TicketField.find_by(name: 'ticket_type')
      Workspace.visible.map do |ws|
        enabled_ids = type_field.enabled_choice_ids(ws)
        values = (enabled_ids.present? && !ws.global_workspace?) ? type_field.picklist_values.select { |field| enabled_ids.include?(field.display_id) } : type_field.picklist_values.to_a
        [ws.display_id, values]
      end.to_h
    end
  end
  
  # [PRODUCTS_CHECK] - do we need to maintain this?
  def has_multiple_products?
    false
  end
  
  def kbase_email
    "kbase@#{full_domain}"
  end
  
  def has_credit_card?
    !subscription.card_number.nil?
  end

  def pass_through_enabled?
    pass_through_enabled
  end

  def google_account?
    !google_domain.blank?
  end

  def date_type(format)
    format_hash = DATEFORMATS_TYPES[DATEFORMATS[account_additional_settings_from_cache.date_format]][format]
    format_hash[FsTimeFormat.find_time_format]
  end

  def default_form
    ticket_field_def
  end
  
  def default_form
    ticket_field_def
  end

  def spam_email?
    return @spam_email if defined?(@spam_email)
    @spam_email = BaseRedis::SpamWatcher.sismember?(SPAM_EMAIL_ACCOUNTS, self.id)
  end

  def portal_languages
    account_additional_settings.additional_settings[:portal_languages]
  end

  def service_writes_enabled?
    true
  end

  def set_account_cancel_revertible_key(time_of_auto_cancel)
    BaseRedis.add_to_hash(Redis::RedisKeys.key(:account_cancel_revertible, self.id), :time_of_auto_cancel, time_of_auto_cancel)
  end

  def get_account_cancel_revertible_key
    BaseRedis.get_full_hash(Redis::RedisKeys.key(:account_cancel_revertible, self.id))
  end

  def remove_account_cancel_revertible_key
    BaseRedis.remove_key(Redis::RedisKeys.key(:account_cancel_revertible, self.id))
  end

  def account_cancel_revertible_key_exists?
    BaseRedis.key_exists?(Redis::RedisKeys.key(:account_cancel_revertible, self.id))
  end

  # rubocop:disable Style/RedundantSelf
  def win_back_account
    job_id = get_account_cancel_revertible_key['job_id']
    if job_id
      job = Sidekiq::ScheduledSet.new.find_job(job_id)
      job.delete if job.present?
    else
      args = {method: "deque_job".freeze, id: self.id , partition: KairosWrapper::LOW_RPM, webhook_params: { account_id: self.id ,  to_invoke: 'account_cancel'}}
      SidekiqWorker.enqueue(Scheduler::KairosScheduler, args)
    end
    remove_account_cancel_revertible_key
  end
  # rubocop:enable Style/RedundantSelf

  def set_freshid_key(value)
    BaseRedis.set_key((Redis::RedisKeys.key(:freshid, self.id)), value)
    @freshid_enabled = value
  end

  def remove_freshid_key
    BaseRedis.remove_key(Redis::RedisKeys.key(:freshid, self.id))
    remove_instance_variable(:@freshid_enabled) if defined?(@freshid_enabled)
  end

  def freshid_key_exists?
    BaseRedis.key_exists?(Redis::RedisKeys.key(:freshid, self.id))
  end

  def freshid_enabled?
    defined?(@freshid_enabled) ? @freshid_enabled : @freshid_enabled = BaseRedis.get_key(Redis::RedisKeys.key(:freshid, self.id)).try(:to_bool)
  end

  def set_disable_esm_bf_mandate_key(value)
    BaseRedis.set_key((Redis::RedisKeys.key(:disable_business_function_mandate, id)), value)
  end

  def remove_disable_esm_bf_mandate_key
    BaseRedis.remove_key(Redis::RedisKeys.key(:disable_business_function_mandate, id))
  end

  def disable_esm_bf_mandate_key_exists?
    BaseRedis.key_exists?(Redis::RedisKeys.key(:disable_business_function_mandate, id))
  end

  def set_force_migration_to_freshid_v2(value)
    BaseRedis.set_key((Redis::RedisKeys.key(:force_migration_to_freshid_v2, id)), value)
  end

  def remove_force_migration_to_freshid_v2
    BaseRedis.remove_key(Redis::RedisKeys.key(:force_migration_to_freshid_v2, id))
  end

  def force_migration_to_freshid_v2_exists?
    BaseRedis.key_exists?(Redis::RedisKeys.key(:force_migration_to_freshid_v2, id))
  end

  def legacy_recaptcha?
    BaseRedis.key_exists?(Redis::RedisKeys::LEGACY_RECAPTCHA)
  end

  def recaptcha_site_key
    return Recaptcha.configuration.site_key if legacy_recaptcha?
    RECAPTCHA_CONFIGS[:invisible_recaptcha_site_key]
  end

  def recaptcha_secret_key
    return Recaptcha.configuration.secret_key if legacy_recaptcha?
    RECAPTCHA_CONFIGS[:invisible_recaptcha_secret_key]
  end

  def set_force_migration_accepted_agent_data(agent_details)
    BaseRedis.add_to_hash(Redis::RedisKeys.key(:force_migration_accepted_agent_data, id), :agent_details, agent_details)
  end

  def get_force_migration_accepted_agent_data
    BaseRedis.get_full_hash(Redis::RedisKeys.key(:force_migration_accepted_agent_data, id))
  end

  def remove_force_migration_accepted_agent_data
    BaseRedis.remove_key(Redis::RedisKeys.key(:force_migration_accepted_agent_data, id))
  end

  def set_freshid_v2_flag(value)
    @freshid_org_v2_enabled = value
  end

  # FreshID v2 feature is stored as flag
  def freshid_org_v2_enabled?
    defined?(@freshid_org_v2_enabled) ? @freshid_org_v2_enabled : @freshid_org_v2_enabled = (0 != freshid_account_id.to_i)
  end

  # FreshID v2 phase 3 feature is stored as flag
  def freshid_phase3_enabled?
    defined?(@freshid_phase3_enabled) ? @freshid_phase3_enabled : @freshid_phase3_enabled = freshid_phase3?
  end

  def holiday_theme?
    main_portal_from_cache.theme_selected?
  end

  def esm_enhancements_enabled?
    true
  end

  def multi_workspace_mode?
    Workspace.multi_workspace_mode?
  end

  def single_entity_mode?
    account_additional_settings_from_cache.additional_settings.fetch(:single_entity_mode, true)
  end

  def multi_entity_mode?
    !single_entity_mode?
  end

  def more_than_one_entity?
    @more_than_one_entity ||= all_entities_from_cache.length > Entity::Constants::MULTI_ENTITY_LENGTH
  end

  def update_account_additional_settings_entity_mode(flag)
    additional_settings = account_additional_settings_from_cache.additional_settings || {}
    additional_settings = additional_settings.merge({ single_entity_mode: flag })
    account_additional_settings.update(additional_settings: additional_settings)
  end

  def freshid_v2_sso_migration_in_progress?
    Account.current.freshid_v2_sso_migration? && !Account.current.is_sandbox_account? && !(Account.current.freshid_v2_silent_migration_in_progress? || Account.current.freshid_org_v2_enabled?)
  end

  def freshid_phase3_check?
    Account.current.freshid_v2_key_exists? && !Account.current.freshid_phase3_enabled?
  end

  def time_format
    @time_format || (id && account_additional_settings_from_cache&.additional_settings.try(:[], :time_format)) || FsTimeFormat::TIME_FORMATS[:default]
  end

  def time_format=(tm_format)
    tm_format = tm_format.in?(FsTimeFormat::TIME_FORMATS.values) ? tm_format : time_format
    self.account_additional_settings.additional_settings[:time_format] = tm_format
    @time_format = tm_format
  end

  [:personalized_email_replies, :disable_agent_forward, :email_spam_enabled, :reply_to_based_tickets].each do |email_flag_name|
    define_method "#{email_flag_name}_enabled?" do
      return disable_agent_forward? if email_flag_name == :disable_agent_forward
      features_included?(email_flag_name.to_sym) || false
    end
  end

  def enable_service_writes
    $redis_others.set(Redis::RedisKeys.key(:service_writes, self.id),true)
  end

  def workflow_enabled?
    NewFeature.greater_than?(:workflow, self.id)
  end

  def nuo_enabled?
    self.id > AppConfig["nuo_account_id"]
  end

  def workflow_feature_enabled?
    NewFeature.greater_than?(:workflow, self.id) || features_included?(:workflow)
  end

  def itil_enabled?
    @itil_enabled ||= features_included?(:itil_modules)
  end

  def solution_folder_hierarchy_allowed?
    features_included?(:solution_folder_hierarchy) && support_v2_flag?
  end

  def email_bot_enabled?
    sas_lower_plan_account? || (features_included?(:sas) && FreddyConfigs.email_bot_enabled?)
  end

  def sas_lower_plan_account?
    BaseRedis.sismember?(Redis::RedisKeys::SAS_LOWER_PLAN_ACCOUNT, id)
  end

  def legacy_kb_insights?
    BaseRedis.sismember?(Redis::RedisKeys::LEGACY_KB_INSIGHTS_ACCOUNT, id)
  end

  def display_alert_management?
    return @display_alert_management if defined?(@display_alert_management)
    @display_alert_management = features_included?(:display_alert_management) && !alert_management_enabled?
  end

  def alert_management_enabled?
    @alert_management_enabled ||= {}
    @alert_management_enabled[Workspace.current&.display_id] ||= features_included?(:alert_management) && ::Config.alert_management(Workspace.current)
  end

  def msp_enabled?
    defined?(@msp_enabled) ? @msp_enabled : @msp_enabled = features_included?(:msp_plugin)
  end

  def advanced_time_tracking?
    return @advanced_time_tracking if defined?(@advanced_time_tracking)

    @advanced_time_tracking = WorkspaceStrategies::Helpers::TimeTracking.fetch('advanced_time_tracking')
  end

  def restricted_groups_for_secondary_workspaces?
    # we avoid the restricted_groups_in_secondary_workspaces? method since
    # account_additional_settings is incorrectly cached during signup transaction
    account_additional_settings.flags.include?('restricted_groups_in_secondary_workspaces')
  end

  def enable_banner
    # use this like account.enable_banner(:freshid_banner)
    # This uses key of BaseRedis
    BaseRedis.set_key(Redis::RedisKeys.key(:freshid_banner, self.id), true)
  end

  def redis_key_exists?(key)
    exists?(Redis::RedisKeys.key(key, self.id))
  end

  def remove_redis_key(key)
    remove_others_redis_key(Redis::RedisKeys.key(key, self.id))
  end

  def set_redis_key(key, value = true, ttl = 108000) # default 30days expiry
    set_others_redis_key(Redis::RedisKeys.key(key, self.id), value, ttl)
  end

  def employee_onboarding_enabled?
    @emp_onboarding ||= features_included?(:employee_onboarding)
  end

  def enable_freddy_banner
    set_redis_key(:freddy_banner)
  end

  def pmt_due_banner_disabled?
    redis_key_exists?(:pmt_banner_disable)
  end

  def set_subscription_creation_failure_key
    set_redis_key(:subscription_creation_failed, true, 50400) # default 14days expiry
  end

  def custom_dashboard_enabled?
    return true #by June 1, 2019, every account is migrated to es and hence custom dashboard enabled
  end

  def cancellation_date
    begin
      ubx_res = Billing::Service::SubscriptionService.retrieve_subscription
    rescue Exception => e
      Rails.logger.info "Error while retrieving subscription: #{e.message}\nBacktrace:\n#{e.backtrace.join("\n")}"
    end
    cancelled_at = ubx_res&.dig('subscription', 'cancelled_at')
    @cancellation_date = cancelled_at && Time.at(cancelled_at).to_datetime.utc
  end

  def component_pagination?
    if defined?(@component_pagination)
      @component_pagination
    else
      @component_pagination = MemoizeUntil.hour(:component_pagination) do
        BaseRedis.smembers(Redis::RedisKeys::FRESHPLUGS_ACCOUNT_IDS)
      end.exclude?(id.to_s)
    end
  end

  def multi_account_msp_enabled?
    defined?(@multi_account_msp) ? @multi_account_msp : @multi_account_msp = features_included?(:multi_account_msp)
  end

  def agent_assignability_enabled?
    defined?(@agent_assignability) ? @agent_assignability : @agent_assignability = features_included?(:agent_assignability)
  end

  def secret_groups_enabled?
    defined?(@secret_groups) ? @secret_groups : @secret_groups = features_included?(:secret_groups)
  end

  def secret_groups_index_name
    BaseRedis.get_key(Redis::RedisKeys.key(:secret_groups_index_name, id)) || 'index_account_id_department_id_and_created_at'
  end

  # TODO: Restricted Group Cleanup
  # replace this method with secret_groups_enabled? once GA
  def restricted_groups_enabled_esm_or_non_esm_account?
    secret_groups_enabled? && (restricted_groups_in_secondary_workspaces? || Workspace.current.primary)
  end

  def sr_date_only_migration_new_signup
    @sr_date_only_migration_new_signup ||= NewFeature.greater_than?(:sr_date_only_migration, id)
  end

  def sr_date_only_migration_enabled?
    sr_date_only_migration_new_signup || sr_date_only_migration?
  end

  def category_field_choices(preload_arr = [])
    Account.current.cache_ticket_picklists? ? category_picklists_from_cache.fetch("#{id}_#{self.class.name}", []) : category_picklist_values.includes(preload_arr)
  end

  def optimised_ticket_fields_scoper
    Account.current.cache_ticket_picklists? ? ticket_fields_only_scoper : ticket_fields_scoper
  end

  def email_approval_enabled?(mod)
    notification_type = Approval::Utils.get_approval_notification_type(mod)
    mod = Helpdesk::Archived::Ticket.get_sudo_archived_object(mod) if Account.current.ticket_archival? && mod.is_a?(Helpdesk::ArchivedDB::Ticket)
    mod.workspace.email_notifications.find_by(notification_type: notification_type)&.options&.key?('email_approval')
  end

  def kbase_multilingual_enabled?
    return @kbase_multilingual if defined?(@kbase_multilingual)
    @kbase_multilingual = features_included?(:kbase_multilingual)
  end

  def advanced_access_control_enabled?
    defined?(@advanced_access_control_enabled) ? @advanced_access_control_enabled : @advanced_access_control_enabled = features_included?(:advanced_access_control)
  end
  
  def bg_blacklists(bg_type)
    additional_settings = self.account_additional_settings_from_cache.try(:additional_settings)
    additional_settings[bg_type] rescue nil
  end

  def sandbox_feature_enabled?
    @sandbox_feature_enabled ||= features_included?(:sandbox)
  end

  def system_trigger_workflow_enabled?
    @system_trigger_workflow_enabled ||= features_included?(:system_trigger_workflow)
  end

  def clear_system_trigger_cache
    @system_trigger_workflow_enabled = nil
  end

  def cab_meeting_enabled?
    @cab_meeting_enabled ||= features_included?(:cab_meeting)
  end

  def loop_blocks_feature?
    features_included?(:loop_blocks)
  end

  def loop_blocks_enabled?
    loop_blocks_feature? || BaseRedis.zscore(Itil::RedisKeys::LOOP_BLOCKS_DATA_DROP, Account.current.id).present?
  end

  def loop_blocks_in_grace_period?
    !(features_included?(:loop_blocks)) && BaseRedis.zscore(Itil::RedisKeys::LOOP_BLOCKS_DATA_DROP, Account.current.id).present?
  end

  def business_object_enabled?
    features_included?(:business_object) || BaseRedis.zscore(Itil::RedisKeys::BUSINESS_OBJECT_DATA_DROP, Account.current.id).present?
  end

  def in_bo_grace_period?
    !(features_included?(:business_object)) && BaseRedis.zscore(Itil::RedisKeys::BUSINESS_OBJECT_DATA_DROP, Account.current.id).present?
  end

  def subflows_enabled?
    subflows_feature? || BaseRedis.zscore(Itil::RedisKeys::SUBFLOWS_DATA_DROP, Account.current.id).present?
  end

  def subflows_feature?
    features_included?(:subflows)
  end

  def business_object_feature?
    features_included?(:business_object)
  end

  def subflows_in_grace_period?
    !subflows_feature? && BaseRedis.zscore(Itil::RedisKeys::SUBFLOWS_DATA_DROP, Account.current.id).present?
  end

  def business_rules_enabled?
    @business_rules_enabled ||= features_included?(:business_rules)
  end

  # control system actions add_service_item, edit_service_item & add_child_ticket
  def br_system_action_enabled?
    business_rules_enabled?
  end

  def show_sandbox?
    features_included?(:sandbox) || features_included?(:sandbox_display)
  end

  def virtual_agent_enabled?
    features_included?(:virtual_agent) && !msp_enabled?
  end

  def virtual_agent_with_esm?
    features_included?(:virtual_agent) && esm_or_not_msp?
  end

  def oncall_scheduling_enabled?
    features_included?(:oncall_scheduling)
  end

  def get_sandbox_expiry_date(esm_final_exp = false)
    return esm_final_exp ? get_esm_final_expiry_date : get_esm_sandbox_expiry_date
  end

  def get_esm_sandbox_expiry_date
    key = is_prod? ? :sandbox : :prod
    get_sandbox_config ? @sandbox_config.config.dig(key, :workspace_info, Workspace.current.try(:display_id), :expiry_date) : nil if key
  end

  def get_esm_final_expiry_date(**options)
    raise_exception = options[:raise_exception].present?
    context_tags = options[:context_tags].presence || []

    sb_config = ::Config.find_by(account_id: id, config_type: ::Config::TYPES[:sandbox_config])
    workspace_info = sb_config&.config&.dig(:sandbox, :workspace_info) || sb_config&.config&.dig(:prod, :workspace_info) || {}
    expiry_dates = workspace_info.map { |_k , v| v[:expiry_date] }.compact
    latest_expiry_date = expiry_dates.map { |dt| DateTime.parse(dt.to_s) }.max

    if latest_expiry_date.blank? || latest_expiry_date.utc < DateTime.now.utc
      message = 'message = sandbox configuration not found or incorrect '\
        "| latest_expiry_date = #{latest_expiry_date.inspect} | config = #{sb_config&.attributes.inspect}"
      ::Utils::TaggedLogger.info(message, 'LegacySandboxExpiry', 'Exception', *context_tags, nrel: 1)
      raise(StandardError.new(message)) if raise_exception
      return
    end

    ::Utils::TaggedLogger.info("latest_expiry_date = #{latest_expiry_date}", 'LegacySandboxExpiry', *context_tags)
    latest_expiry_date
  end

  def has_sandbox?
    get_sandbox_config ? @sandbox_config.config.key?(:sandbox) : false
  end
  alias_method :is_prod?, :has_sandbox?

  def has_prod?
    get_sandbox_config ? @sandbox_config.config.key?(:prod) : false
  end
  alias_method :is_sandbox?, :has_prod?

  # This method is usde to check if account has sandbox for particular workspace
  def ws_sandbox?(workspace = Workspace.current)
   get_sandbox_config ? @sandbox_config.config.dig(:sandbox, :workspace_info, workspace.try(:display_id)) : false
  end

  # This method is used to check sandbox belong to particular workspace
  def ws_prod?(workspace = Workspace.current)
   get_sandbox_config ? @sandbox_config.config.dig(:prod, :workspace_info, workspace.try(:display_id)) : false
  end

  def sandbox_new_arch?
    true
  end

  def v2_sandbox?
    get_sandbox_config ? @sandbox_config.config.dig(:sandbox, :version).eql?('v2') : false
  end

  def v2_prod?
    get_sandbox_config ? @sandbox_config.config.dig(:prod, :version).eql?('v2') : false
  end

  # Method to identify account is sandbox
  # Using the sandbox_account attribute during create
  # Using is_sandbox? for other transactions.
  def is_sandbox_account?
    sandbox_account? || is_sandbox?
  end

  def sandbox_account_id
    @sandbox_config.config.dig(:sandbox,:id) if self.has_sandbox?
  end

  def prod_account_id
    @sandbox_config.config.dig(:prod,:id) if self.has_prod?
  end

  def fetch_prod_account_id
     @prod_account_id || prod_account_id
  end

  def sandbox_url
    @sandbox_config.config.dig(:sandbox,:url) if self.has_sandbox?
  end

  def get_sandbox_full_url
    "#{url_protocol}://#{sandbox_url}" if sandbox_url
  end

  def prod_url
    @sandbox_config.config.dig(:prod,:url) if self.has_prod?
  end

  def is_sandbox_instance?
    prod_url.present?
    #true
  end

  def is_sandbox_instance?
    prod_url.present?
    #true
  end

  def is_sandbox_configured?
    has_sandbox? || has_prod?
  end

  def account_addons
    is_sandbox? ? prod_addons : addons_from_cache
  end

  def get_sandbox_config
    @sandbox_config ||= ::Config.sandbox_config if features_included?(:sandbox)
  end

  def current_instance
    @current_instance ||= InstanceManagement::ClonedInstance.find_by(cloned_account_id: id)
  end

  def fetch_source_account_id
    current_instance&.source_account_id
  end

  def instance_management_enabled?
    features_included?(:instance_management) && freshid_org_v2_enabled?
  end
  def instance_management_feature_enabled?
    instance_management_enabled? && features_included?(:instance_management_enable)
  end

  def can_populate_instance_configuration?(model_namespace)
    (InstanceServiceModuleMapping.live_modules.where(module_name: model_namespace).present?) &&
      ((instance_management_enabled? && (current_instance&.created? || current_instance&.completed? || cloned_instances.other_active_instances.present?)) || cloned_account? || im_detached_clone? || current_instance&.detached_clone? || ws_configs_migration?)
  end

  def can_show_im?
    instance_management_enabled? ? !has_sandbox? : false
  end

  def reverse_sync_for_im_sandbox_accounts?
    !new_signup? && cloned_instances&.other_active_instances.present?
  end

  def active_sandbox_instances_present?
    instance_management_enabled? && cloned_instances&.other_active_instances.present?
  end

  def get_wlm_config
    return {} unless workload_management?
    @wlm_settings_config ||= begin
      wlm_config = ::Config.workload_management_config&.with_indifferent_access || {}
      config_hash = {
        enabled: wlm_config.fetch(:enabled, false),
        workload_settings: wlm_config[:workload_settings] || {}
      }
      config_hash[:workload_settings].merge!(Workload::Constants::DEFAULT_WORKLOAD_SETTINGS) if config_hash[:workload_settings][:allocation_levels].blank?
      config_hash.with_indifferent_access
    end
  end

  def public_url_restricted?
    !public_url_opened?
  end

  # If flag is set for Default restricted accounts, Public URL is opened.
  # If flag is set for Older accounts, Public URL is closed.
  # We have handled this way to avoid migration for both older and new signups.
  def public_url_opened?
    flag_set = public_url?
    public_url_restricted_by_default? ? flag_set : !flag_set
  end

  # Redis key is maintained to make the signups after the threshold, restricted public URLs by default.
  def public_url_restricted_by_default?
    NewFeature.greater_than?(:restrict_public_url, self.id)
  end

  def disable_user_pass_api_auth?
    return @disable_user_pass_api_auth if defined?(@disable_user_pass_api_auth)
    @disable_user_pass_api_auth = NewFeature.greater_than?(:disable_user_pass_api_auth, is_sandbox_account? ? fetch_prod_account_id : id)
  end

  def attachment_unescaping_enabled?
    MemoizeUntil.min(:attachment_unescaping_enabled) do
      $redis_others.get(Redis::RedisKeys::UNESCAPE_ATTACHMENT_URL)
    end
  end

  def transform_description_line_break?
    MemoizeUntil.min(:description_line_break) do
      $redis_others.get(Redis::RedisKeys::DESCRIPTION_LINE_BREAK)
    end
  end

  def utf8_encoding_for_text_files?
    MemoizeUntil.min(:utf8_encoding_for_text_files) do
      $redis_others.get(Redis::RedisKeys::UTF8_ENCODING_FOR_TEXT_FILES)
    end
  end

  def itil_field_id_generator_enabled?
    MemoizeUntil.min(:itil_field_id_generator) do
      # rubocop:disable Cop/CopDisableFinder, Style/GlobalVars
      !!$redis_others.get(Redis::RedisKeys::ITIL_FIELD_ID_GENERATOR_ENABLED)
      # rubocop:enable Cop/CopDisableFinder, Style/GlobalVars
    end
  end

  def tfs_enabled?
    @tfs_enabled ||= !!(::Config.ml_tfs_config.present? && ::Config.ml_tfs_config[:enabled] && features_included?(:ml_tfs) && (freddy_migration_enterprise_addon? || freddy_copilot_addon?))
  end

  def solution_article_or_canned_enabled?
    FreddyConfigs::canned_response_config? || FreddyConfigs::solution_article_config?
  end

  def priority_matrix_feature_enabled?
    @priority_matrix_enabled ||= features_included?(:priority_matrix)
  end

  def auto_ticket_impact_switch_enabled?
    @auto_ticket_impact_switch_enabled ||= features_included?(:auto_ticket_impact_switch)
  end

  def organisation
    organisation_from_cache
  end

  def remove_features(feature_list=[])
    handle_sandbox_data({restore: false}) if features_included?(:sandbox)
    feature_list.each { |f| features.send(f).destroy }
  end

  def get_user_for_email(email)
    user_emails.find_by(email: email)&.user if email.present?
  end

  def enable_central_v2?
    memoize_results(:@enable_central_v2) { $redis_others.get(Itil::RedisKeys::ENABLE_CENTRAL_V2 % {:account_id => self.id}) }
  end

  def get_sla_min_response_time
    $redis_others.hget(Redis::RedisKeys::SLA_MIN_RESPONSE_TIME, self.id)
  end

  def set_sla_min_response_time(time_in_seconds = 900)
    # Default SLA min response time 15 mins. It should not be less than 5 mins.
    time_in_seconds = (time_in_seconds < Helpdesk::SlaDetail::SECONDS_RANGE[:five_mins_in_seconds]) ? Helpdesk::SlaDetail::SECONDS_RANGE[:five_mins_in_seconds] : time_in_seconds
    $redis_others.hset(Redis::RedisKeys::SLA_MIN_RESPONSE_TIME, self.id, time_in_seconds)
  end

  def reset_sla_min_response_time
    $redis_others.hdel(Redis::RedisKeys::SLA_MIN_RESPONSE_TIME, self.id)
  end

  def attachments_from_cdn?
    defined?(@attachments_from_cdn) ? @attachments_from_cdn : @attachments_from_cdn = features_included?(:attachments_from_cdn)
  end

  def department_search_enabled?
    return @dep_search_enabled if defined?(@dep_search_enabled)
    @dep_search_enabled = Account.current.features_included?(:department_search)
  end

  def kbase_insights_enabled?
    return @kbase_enabled if defined?(@kbase_enabled)
    @kbase_enabled = features_included?(:kbase_insights)
  end
  def kbase_insights_onboard_enabled?
    return @kbase_insights_onboard_enabled if defined?(@kbase_insights_onboard_enabled)
    @kbase_insights_onboard_enabled = kbase_insights_enabled? && features_included?(:kbase_insights_onboard)
  end
  def kbase_insights_toggle_eligible?
    kbase_insights_temp_flag_enabled? && freddy_copilot_addon?
  end
  def kbase_insights_page_visible?
    kbase_insights_temp_flag_enabled? && user_has_kbase_privileges? && kbase_insights_feature_enabled?
  end

  def kbase_insights_toggle_on?
    kbase_insights_toggle_eligible? && FreddyConfigs.kbase_insights?
  end
  def user_has_kbase_privileges?
    User.current&.privilege?(:publish_solution) || User.current&.is_admin?
  end

  def non_copilot_customers_with_freddy_insights_on?
    kbase_insights_onboard_enabled? && !freddy_copilot_addon? && freddy_insights_enabled?
  end

  def kbase_insights_feature_enabled?
    (kbase_insights_toggle_on? || kbase_insights_access_based_on_freddy_insights? || legacy_kb_insights? || kbase_insights_v2_adhoc_accounts? )
  end

  def kbase_insights_access_based_on_freddy_insights?
    non_copilot_customers_with_freddy_insights_on? && !kbase_v2_depricated_account?
  end

  def kbase_v2_depricated_account?
    # currently we are supporting kbase insights v2 for non copilot customers if they have turned on the freddy insights settings.
    # we have to keep supporting it till deprication is announced.  when deprication is announced we will set account list in this redis key
    # set value - BaseRedis.sadd(Itil::RedisKeys::KBASE_V2_DEPRECATED_ACCOUNTS, id)
    BaseRedis.sismember?(Redis::RedisKeys::KBASE_INSIGHTS_V2_DEPRECATED_ACCOUNTS, id)
  end

  def kbase_insights_v2_adhoc_accounts?
    # When kbase insights v1 is deprecated and any cutsomer requests to continue using kbase insights, we are storing those customer_id in this redis key.
    # They will be able to access kbase insights V2 for limited time period.
    # set value - BaseRedis.sadd(Itil::RedisKeys::KBASE_INSIGHTS_V2_ADHOC_ACCOUNTS, id)
    BaseRedis.sismember?(Redis::RedisKeys::KBASE_INSIGHTS_V2_ADHOC_ACCOUNTS, id)

  end

  def kbase_insights_temp_flag_enabled?
    # we are not putting kbase insights v2 in ERM flag, we are keeping flag in redis.
    # set the value in redis as below
    # BaseRedis.set_key(Itil::RedisKeys::KBASE_INSIGHTS_V2_ENABLED % {region: PodConfig['CURRENT_POD']}, 'true')
    key = Redis::RedisKeys::KBASE_INSIGHTS_V2_ENABLED % {region: PodConfig['CURRENT_POD']}
    BaseRedis.get_key(key).present?
  end

  def kbase_insights_v2?
    freddy_copilot_addon? || kbase_insights_access_based_on_freddy_insights? || kbase_insights_v2_adhoc_accounts?
  end

  ############################################################
  # Freshvisuals Migration related methods - Start
  # Note: Below methods have account_level conditions only.
  # Some conditions might be redundant in below methods.
  # Once the requirements are frozen we can remove redundant methods
  ############################################################
  # TODO: LegacyReport: Cleanup - clean flags
  def view_roles_page?
    true
  end

  def access_default_reports?
    false
  end

  def access_analytics?
    true
  end

  def sync_freshvisuals_config?
    true
  end

  def access_custom_report?
    false
  end

  def access_only_analytics?
    NewFeature.greater_than?(:freshvisuals, id)
  end

  def manage_custom_report?
    false
  end
  # TODO: LegacyReport: Cleanup - clean flags

  def cloud_type_enabled?
    NewFeature.greater_than?(:freshid_v2_cloudtype, id)
  end

  ############################################################
  # Freshvisuals Migration related methods - End
  ############################################################

  def curated_reports_v2?
    NewFeature.greater_than?(:curated_reports_v2, id) || show_curated_reports_v2?
  end

  def show_shm_reports?
    NewFeature.greater_than?(:shm_reports, id) || shm_reports?
  end

  def deprecated_team_huddle?
    NewFeature.greater_than?(:deprecate_team_huddle, id)
  end

  def can_remove_custom_domain?
    NewFeature.greater_than?(:remove_custom_domain, id)
  end

  def esm_or_not_msp?
    esm? || !msp_enabled?
  end

  def support_v2_enabled?
    return @_support_v2 if(defined?(@_support_v2))
     @_support_v2 = (support_v2_flag? || Portal.current&.try_it_out?)
  end

  def support_v2_flag?
    defined?(@_support_v2_flag) ? @_support_v2_flag : @_support_v2_flag = support_v2?
  end

  def unset_support_v2
    remove_instance_variable(:@_support_v2) if defined?(@_support_v2)
  end

  # TODO: Portal V2 - Move to model as part of multi template approach(portal.rb)
  def portal_version
    @_portal_version ||= support_v2_enabled? ? :v2 : :v1
  end

  def handle_agent_dashboards(user_id)
    dashboards.where(user_id: user_id, is_shared: false).destroy_all
    dashboards.joins(:accessible).where("dashboards.user_id = ? AND admin_user_accesses.visibility = ?", user_id, Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me]).destroy_all

    system_user = system_user_from_cache.id
    dashboards.where(user_id: user_id).update_all(user_id: system_user)

    user_accesses.where(user_id: user_id, accessible_type: 'Dashboard::Board').update_all(user_id: system_user)
  end

  def workflow_orchestration?
    @workflow_orchestration ||= features_included?(:workflow_orchestration)
  end

  def fs_or_fr_project_enabled?
    features_any?([:fr_project, :project])
  end

  def saas_management_enabled?
    features_any?([:saas_app_management, :saas_app_management_trial])
  end

  def fr_app
    installed_app_data(:freshrelease)
  end

  def slack_app
    installed_app_data(:service_bot_slack)
  end

  def gchat_app
    installed_app_data(:service_bot_gchat)
  end

  # G Chat VA conversational (thread) flow requires both EX-AI integration exception and conversational-support temp features.
  def gchat_conversational_va_exai_enabled?
    conversational_support_in_gchat_channel? && exai_gchat_integration_exception?
  end

  def sharepoint_integration
    installed_app_data(:sharepoint)
  end

  def msteams_app
    installed_app_data(:msteams)
  end

  def msteams_v2_account?
    msteams_version_gte?('V2')
  end

  def refresh_popular_items
    SidekiqWorker.enqueue(RefreshPopularItems, {})
  end

  def msteams_rsc_supported?
    conversational_support_in_msteams_channel? && msteams_version_gte?(ServiceBot::MS_TEAMS_RSC_PERMISSION_VERSION)
  end

  def msteams_version_gte?(version)
    msteams_app && msteams_app.configs.dig(:inputs, 'version') && msteams_app.configs.dig(:inputs, 'version')[1..].to_i >= version[1..].to_i
  end

  def msteams_upgrade_needed?
    msteams_app.present? && !msteams_version_gte?(::ServiceBot.ms_teams_install_version)
  end

  def old_gen_fr_exists?
    fr_app.present? && freshid_bundle_id.nil?
  end

  def fr_account_details
    return unless fr_app
    @fr_details ||= begin
      details = {}
      response = make_api(:fr_details, freshrelease_domain, {}, {})
      if response.present? && response[:status] == 200
        response[:body].each do |key, data|
          data = data["data"]
          details[key] = data ? data["attributes"] : nil
        end
      end
      details
    end
  end

  # marketplace 2.0
  def encrypt_marketplace_gallery_data
    data = {
      account_id: id,
      product_id: MarketplaceConfig::TENANT_ID,
      user_id: User.current&.id,
      account_domain: full_domain,
      product_name: MarketplaceConfig::TENANT_NAME.downcase,
      billing_url: Account.current.manage_subscription_url,
      sku: marketplace_sku
    }
    if freshid_org_v2_enabled?
      data[:org] = organisation_domain
      data[:organisation_id] = organisation&.org_uid
    end
    key = MarketplaceConfig::MKP_GALLERY_ENC_KEY
    vector = MarketplaceConfig::MKP_GALLERY_ENC_VECTOR

    aes = OpenSSL::Cipher.new('AES-256-CTR')
    aes.encrypt
    aes.key = key
    aes.iv = vector
    encrypted_data = (aes.update(data.to_json) + aes.final).unpack('H*').first
    CGI.escape(encrypted_data)
  end

  def get_mkp_app_type(header, algorithm = 'AES-256-ECB')
    begin
      return nil unless BaseRedis.key_exists?(Redis::RedisKeys::API_V1_MKP_DEC_KEY)
      cipher = OpenSSL::Cipher.new(algorithm)
      cipher.decrypt
      cipher.key = BaseRedis.get_key(Redis::RedisKeys::API_V1_MKP_DEC_KEY)
      decrypt_val = cipher.update([header].pack('H*')) + cipher.final
      JSON.parse(decrypt_val).dig("type")
    rescue Exception => e
      Rails.logger.debug "Exception caught while decoding => #{e}"
    end
  end

  def get_mkp_allowlist_tokens
    BaseRedis.smembers(Redis::RedisKeys::API_V1_ALLOWLIST % { account_id: id })
  end

  def get_mkp_blocklist_tokens
    BaseRedis.smembers(Redis::RedisKeys::API_V1_BLOCKLIST % { account_id: id })
  end

  def add_token_to_mkp_allowlist(token)
    BaseRedis.sadd(Redis::RedisKeys::API_V1_ALLOWLIST % { account_id: id }, token)
  end

  def add_token_to_mkp_blocklist(token)
    BaseRedis.sadd(Redis::RedisKeys::API_V1_BLOCKLIST % { account_id: id }, token)
  end

  def group_leaders_email_id
    agent_groups.joins(:user).where(agent_groups: {leader: true}).distinct.pluck('users.email')
  end

  def migrate_to_support_v2!
    system_user_from_cache.make_current unless User.current
    enable_support_v2
    portals.each { |portal| portal.template.reset_to_default }
  end

  def get_misc_param
    key = Redis::RedisKeys.key(:account_sign_up_params, id)
    signup_params_json = BaseRedis::SpamWatcher.get_key(key)
    return nil unless signup_params_json
    signup_params = JSON.parse(signup_params_json)
    return signup_params.dig("metrics", "misc").present? ? signup_params["metrics"]["misc"] : nil
  end

  def complex_incident_form?(channel: :msteams, workspace_id: nil, tenant_id: nil)
    ServiceBot::ComplexForm::Incident.new(params: {channel: channel, workspace_id: workspace_id, tenant_id: tenant_id}).complex?
  end

  def feature_recommendations
    @_feature_recommendations ||= ExplorePlan::FeatureRecommendation.new(account: self)
  end

  def memoised_pm_requesters_ids
    @memoised_pm_requesters_ids ||= BaseRedis.smembers(Itil::RedisKeys::REQUESTER_FR_PM_LICENSE_USERS % { account_id: Account.current.id })
  end

  def ticket_fields_scoper
    active_ticket_fields
  end

  def ticket_fields_only_scoper
    active_ticket_fields_only
  end

  def active_ticket_fields
    ticket_fields.active_fields
  end

  def active_ticket_fields_only
    ticket_fields_only.active_fields
  end

  def account_type
    is_sandbox_account? ? :sandbox : :prod
  end

  def more_than_one_workspace?
    @more_than_one_workspace ||= Account.current.workspaces_from_cache.length > Workspace::MORE_THAN_ONE_WS_LENGTH
  end

  # Note: Kindly use workspaces_from_cache method instead of this method wherever possible.
  # we can use this method where we want to read from DB.
  def workspaces_from_db
    Workspace.all.all_workspaces
  end

  def employee_onboarding_toggle_enabled?
    employee_onboarding_enabled? && employee_onboarding_form&.active
  end

  def deletable_workspaces
    return [] if is_sandbox?
    ws_display_ids = Account.current.workspaces_from_cache.map(&:display_id)
    ws_display_ids.delete(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
    return ws_display_ids unless has_sandbox?
    return [] if ws_display_ids.length == Workspace::MORE_THAN_ONE_WS_LENGTH
    get_sandbox_config ? ws_display_ids - @sandbox_config.config.dig(:sandbox, :workspace_info).keys : ws_display_ids
  end

  def publishable_workspaces
    return [] if is_sandbox?
    ws_display_ids = Account.current.workspaces_from_cache.map(&:display_id)
    ws_display_ids.delete(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
    return ws_display_ids unless has_sandbox?
    get_sandbox_config ? ws_display_ids - @sandbox_config.config.dig(:sandbox, :workspace_info).keys : ws_display_ids
  end

  # workspaces_from_cache.visible excludes global and archived workspaces
  def it_like_workspaces
    @_it_like_workspaces ||= Account.current.workspaces_from_cache.select { |ws| ws.non_global_it_like_template? }
  end

  def latest_trial_subscription
    @latest_trial_subscription ||= trial_subscriptions.last
  end

  def subscribed_sandbox_licenses
    addons_from_cache.dig(:sandbox, :quantity).to_i
  end

  def business_agent_count
    agents.select { |agent| agent.occasional == false && agent.license_type == 'business_agent' }.count
  end

  def subscribed_business_agent_licenses
    is_sandbox? ? prod_addons.dig(:business_agents, :quantity).to_i : addons_from_cache.dig(:business_agents, :quantity).to_i
  end

  def subscribed_freddy_addon_licenses(addon_name)
    is_sandbox? ? prod_addons.dig(addon_name, :quantity).to_i : addons_from_cache.dig(addon_name, :quantity).to_i
  end

  def subscription_creation_failed?
     BaseRedis.key_exists?(Itil::RedisKeys::SUBSCRIPTION_CREATION_FAILED % {account_id: id})
  end

  def enable_portal_designer_for_main_portal
    return unless portal_designer_allowed?
    enable_portal_designer!
    main_portal.enable_portal_designer_on_create!
  end

  def portal_designer_allowed?
    !Thread.current[:account_clone] && support_v2? && enable_portal_designer_on_signup?
  end

  def enable_portal_designer_on_signup?
    exists?(Redis::RedisKeys::NEW_SIGNUP_PORTAL_DESIGNER)
  end

  def all_agents_except_specific_workspace_belonging(workspace_id = nil)
    workspace_id = workspace_id || Workspace.primary_workspace&.display_id
    agents_user_id = WorkspacePrivilege.where(workspace_id: workspace_id).map(&:user_id)
    agents.where('user_id not in (?)', agents_user_id)
  end

  def msp_account?
    (multi_account_msp_enabled? || msp_enabled?) ? true : false
  end

  def allowed_to_add_esm_addon?
    subscription_from_cache.business_agent_addon_supported_plan? && !msp_account?
  end

  def fsitim_addon_enabled?
    itam_powered_from_device42?
  end 

  def whitelisted_attachment_extensions_configs
    @whitelisted_extensions_configs ||= ::Config.whitelisted_attachment_extensions_config
  end

  def fsitim_addon
    addons_from_cache.detect { |k, _| k.to_s.start_with?('freshservice_it_infra_mgmt') }&.last
  end

  def whitelisted_attachment_extensions
    whitelisted_attachment_extensions_configs[:whitelisted_attachment_extensions] rescue []
  end

  def itim_usage_details
    begin
      @itim_usage ||= Billing::Service::ItimService.fetch_itim_usage_details
    rescue StandardError => error
      Rails.logger.error("Error while checking production account for Itim usages, error: #{error.message}")
      {}
    end
  end

  def allow_empty_extension?
    whitelisted_attachment_extensions_configs[:allow_empty_extension] rescue false
  end

  def freddy_sync_bots
    SidekiqWorker.enqueue_in(5.seconds, FreddySyncBots, {account_id: id})
  end

  def conv_analytics_feature_sync
    SidekiqWorker.enqueue(Reports::FreddyInsightsConfigPatchWorker, {})
  end

  def configure_insights_privilege
    SidekiqWorker.enqueue(ConfigureInsightsPrivilegeToRoles, {})
  end

  def setup_freddy_insights
    SidekiqWorker.enqueue(SetupFreddyInsightsWorker, {})
  end

  def whitelisted_attachment_extensions?
    whitelisted_attachment_extensions.present?
  end

  def unset_whitelisted_extensions
    remove_instance_variable(:@whitelisted_extensions_configs) if defined?(@whitelisted_extensions_configs)
  end

  def portal_scripting_possible_spam?
    is_sandbox_account? ? possible_spam_account?(prod_account_id) : possible_spam_account?(id)
  end

  def possible_spam_account?(account_id)
    Sharding.select_shard_of(account_id) do
      Sharding.run_on_replica do
        account = Account.fetch_by_id(account_id)
        account.subscription.trial? && !account.portal_scripting_whitelisted?(account_id)
      end
    end
  rescue StandardError => error
    Rails.logger.info("Error while checking production account for portal scripting spam with uuid: #{Thread.current[:message_uuid]}, message: #{error.message}")
    true
  end

  def folder_hierarchy_limit
    return Solution::Folder::DEPTH_LOWER_PLAN unless plan_name.in?SubscriptionPlan::SOLUTION_FOLDER_HIERARCHY
    depth = (folder_hierarchy_limit_in_redis || Solution::Folder::DEPTH_HIGHER_PLAN).to_i
    (depth < Solution::Folder::MAX_HIERARCHY_LIMIT) ? depth : Solution::Folder::MAX_HIERARCHY_LIMIT
  end

  def folder_hierarchy_limit_in_redis
    BaseRedis.get_key(Redis::RedisKeys::FOLDER_HIERARCHY_LIMIT % { account_id: id })
  end
  def portal_scripting_whitelisted?(account_id)
    BaseRedis.sismember?(Redis::RedisKeys::PORTAL_SCRIPTING_WHITELISTED_ACCOUNTS, account_id)
  end

  def feedback_widget_enabled?
    account_additional_settings_from_cache.additional_settings[:feedback_widget_enabled].in?([nil, true])
  end

  def skip_delegate_eob_eof?
    account_additional_settings_from_cache.additional_settings[:skip_delegate_eob_eof]
  end

  def msp_ws_multi_select?
    super && (!Current.native_mobile? || msp_ws_multi_select_mbl?)
  end

  def freddy_migration_enterprise_addon?
    account_addons.dig(:freddy_freshservice_enterprise).present?
  end

  def freddy_copilot_addon?
    defined?(@freddy_copilot_addon) ? @freddy_copilot_addon : @freddy_copilot_addon = Account.current.freddy_copilot_exception? || account_addons.dig(:freddy_copilot).present?
  end

  def copilot_sidebar_enabled?
    return ai_copilot_sts_geo_slider? && FreddyConfigs.similar_incident_suggester_enabled? && FreddyConfigs.geo_limitation_consent? && FreddyConfigs.sts_onboarded?
  end

  def show_freddy_copilot_notifications?
    total_licenses = co_pilot_lic_count
    return false if total_licenses.zero?

    available = available_co_pilot_count
    available_licenses_above_threshold?(available) || available_percentage_above_threshold?(available, total_licenses)
  end

  def admin_eligible_for_copilot_banner?
    return false unless User.current
    return false unless subscription_from_cache
    freddy_copilot_addon? && User.current.is_account_admin? && subscription_from_cache.active?
  end

  def available_licenses_above_threshold?(available)
    available > Freddy::CopilotConstants::AVAILABLE_LICENSE_THRESHOLD
  end

  def available_percentage_above_threshold?(available, total_licenses)
    (available.to_f / total_licenses.to_f) > Freddy::CopilotConstants::USAGE_PERCENTAGE_THRESHOLD
  end

  def pro_enterprise_migration_addon?
    defined?(@freddy_migration_addon) ? @freddy_migration_addon : @freddy_migration_addon = account_addons.dig(:freddy_freshservice_enterprise) || account_addons.dig(:freddy_freshservice_pro)
  end

  def freddy_configs_enabled?
    freddy_copilot_addon? && freddy_config?
  end

  def copilot_with_insights?
    (freddy_copilot_addon? || ::Account.current.freddy_copilot_exception?) && freddy_insights_enabled?
  end

  def kbase_insights_beta_tag_disabled?
    BaseRedis.key_exists?(Redis::RedisKeys::KBASE_INSIGHTS_BETA_TAG_DISABLED % {region: PodConfig['CURRENT_POD']})
  end

  def prompts_visibility_enabled?
    key = Redis::RedisKeys::PROMPTS_VISIBILITY_ENABLED % {region: PodConfig['CURRENT_POD']}
    BaseRedis.get_key(key).present?
  end

  def tfs_unification?
    key = Redis::RedisKeys::EX_COPILOT_TFS_UNIFICATION % { region: PodConfig['CURRENT_POD'] }
    BaseRedis.get_key(key).present?
  end

  def tfs_predict?
    key = Redis::RedisKeys::EX_COPILOT_TFS_PREDICT % { region: PodConfig['CURRENT_POD'] }
    BaseRedis.get_key(key).present? && tfs_unification?
  end

  def prompts_enabled_account?
    prompts_visibility_enabled? ? freddy_insights_enabled? : (copilot_with_insights? || BaseRedis.sismember?(Redis::RedisKeys::PROMPTS_ENABLED_ACCOUNT, id))
  end

  def freddy_insights_feature?
    features_included?(:freddy_insights)
   end

  def freddy_insights_enabled?
    freddy_insights_feature? && ::FreddyConfigs.freddy_insights?
  end

  def show_kbase_insights?
    legacy_kb_insights? || freddy_insights_enabled?
  end

  def can_show_insights?
    return false if er_unified_analytics? && ::User.current&.user_workspaces(:view_itil_advanced_reports).blank?
    freddy_insights_popup_enabled? ? show_insights_if_popup_enabled? : show_insights?
  end

  def show_insights?
    freddy_insights_enabled? && ::User.current&.user_workspaces(:ai_freddy_insights).present?
  end

  def show_insights_if_popup_enabled?
    enterprise_or_try_higher_plan? && (User.current&.is_account_admin? || freddy_insights_enabled?) && User.current&.user_workspaces(:ai_freddy_insights).present?
  end

  def enterprise_or_try_higher_plan?
    Account.current.subscription.enterprise_plan? || try_higher_enterprise_plan?
  end

  def try_higher_enterprise_plan?
    try_higher_plan_enabled? && current_trial_plan_is_enterprise?
  end

  def current_trial_plan_is_enterprise?
    Account.current.trial_subscriptions.last&.trial_plan == SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:enterprise]
  end

  def freddy_addons_enabled?
    pro_enterprise_migration_addon? || freddy_insights_feature? || freddy_copilot_addon?
  end

  def enable_display_alert_intelligence?
    ::Account.current.freddy_copilot_exception? || pro_enterprise_migration_addon? || freddy_insights_feature?
  end

  def co_pilot_lic_count
    subscribed_freddy_addon_licenses(:freddy_copilot)
  end

=begin
  This method is used to get the available co-pilot licenses for the account.
  @return [Integer] available co-pilot licenses
=end
  def available_co_pilot_count
    co_pilot_lic_count - used_co_pilot_count
  end

  def used_co_pilot_count
    BaseRedis.get_key(copilot_license_key).to_i
  end

  def recalculate_used_co_pilot_count
    BaseRedis.set_key(copilot_license_key, copilot_enabled_users.count)
  end

  def agent_skills_configured?
    return false unless Account.current.itsm_irp_agent_skills? && skill_based_routing_enabled?
    return false if BaseRedis.sismember?(Redis::RedisKeys::SKILL_ROUTING_MIGRATED_ACCOUNT_IDS, Account.current.id)

    skill_config = FreddyConfigs::agent_skills_config
    skill_config[:enabled] && skill_config[:is_computation_done]
  end

  def total_portals
    portals.count
  end

=begin
  This method is used to increment the co-pilot license usage count.
  @return [Integer] incremented co-pilot license usage count
=end
  def incr_co_pilot_usage
    result = true
    Rails.logger.tagged("COPILOT-REDIS-INCREMENT-#{id}") { Rails.logger.info("#{co_pilot_lic_count} :: #{used_co_pilot_count}") }
    if available_co_pilot_count > 0
      redis_value = BaseRedis.incr_key(copilot_license_key)
      if redis_value > co_pilot_lic_count
        BaseRedis.decr_key(copilot_license_key)
        Rails.logger.tagged("REVERT-COPILOT-REDIS-INCREMENT-#{id}") { Rails.logger.info("co_pilot_lic_count: #{co_pilot_lic_count} :: redis_value: #{redis_value}") }
        result = false
      end
    else
      Rails.logger.tagged("SKIP-COPILOT-REDIS-INCREMENT-#{id}") { Rails.logger.info("co_pilot_lic_count: #{co_pilot_lic_count} :: available_co_pilot_count: #{available_co_pilot_count}") }
      result = false
    end
    result
  end

=begin
  This method is used to decrement the co-pilot license usage count.
  @return [Integer] decremented co-pilot license usage count
=end
  def decr_co_pilot_usage
    Rails.logger.tagged("COPILOT-REDIS-DECREMENT-#{id}") { Rails.logger.info("#{co_pilot_lic_count} :: #{used_co_pilot_count}") }
    BaseRedis.decr_key(copilot_license_key) if used_co_pilot_count > 0
  end

  def freddy_translations_enabled?
    freddy_copilot_addon? && FreddyConfigs.translations?
  end

  def sa_generator_enabled?
    freddy_copilot_addon? && solution_article_generator? && FreddyConfigs.sa_generator_enabled?
  end

  def writing_assistant_enabled?
    freddy_copilot_addon? && FreddyConfigs.writing_assistant_enabled?
  end

  def va_summarize_enabled?
    features_included?(:virtual_agent) && servicebot_chatgpt? && FreddyConfigs.va_summary_enabled?
  end

  def slack_group_streaming?
    (mee_slack_streaming? && mee_slack_group_streaming?) || chat_ai_agent_studio_enabled?
  end

  def va_portal_permitted?
    support_v2_enabled? && features_included?(:virtual_agent) && mee_virtual_agent_portal?
  end

  def virtual_agent_portal_enabled?
    va_portal_permitted? && FreddyConfigs.virtual_agent_portal_enabled?
  end

  def va_controlled_rollout_permitted?
    va_portal_permitted? && mee_va_controlled_rollout?
  end

  def response_suggester_enabled?
    freddy_copilot_addon? && response_suggester? && FreddyConfigs.response_suggester_enabled?
  end

  def ticket_summary_enabled?
    freddy_copilot_addon? && ticket_summary? && FreddyConfigs.ticket_summary_enabled?
  end

  def test_case_generator_enabled?
    (Account.current.freddy_copilot_exception? || account_addons.dig(:freddy_copilot).present?) && FreddyConfigs.test_case_generator_enabled?
  end

  def ticket_resolution_notes_enabled?
    freddy_copilot_addon? && FreddyConfigs.ticket_resolution_notes_enabled?
  end

  def survey_assist_enabled?
    freddy_copilot_addon? && FreddyConfigs.survey_assist_enabled?
  end

  def can_install_conversation_summary?
    plan_name.in?([:enterprise, :pro])
  end

  def change_sla_policy_enabled?
    return @change_sla_policy_enabled if defined? @change_sla_policy_enabled
    @change_sla_policy_enabled = mod_sla_policy_enabled?(:change)
  end

  def problem_sla_policy_enabled?
    return @problem_sla_policy_enabled if defined? @problem_sla_policy_enabled
    @problem_sla_policy_enabled = mod_sla_policy_enabled?(:problem)
  end

  def mod_sla_policy_enabled?(mod)
    (::Config.sla_policy_config || {}).dig(mod, :enabled) || false
  end

  def channel_installation_disabled?(channel_type)
    BaseRedis::key_exists?(Redis::RedisKeys::SERVICEBOT_CHANNEL_DELETED % { channel_type: channel_type, account_id: id })
  end

  def copilot_license_key
    Itil::RedisKeys::USED_CO_PILOT_LICENSE_COUNT % {account_id: id}
  end

  def copilot_enabled_roles
    roles.select { |role| role.co_pilot_abilities? }.map(&:id)
  end

  def copilot_enabled_users
    users.joins(:user_roles).where('user_roles.role_id in (?) and user_roles.workspace_id in (?)', copilot_enabled_roles, workspaces.visible.map(&:display_id)).group('users.id').ids
  end

  def skip_subscription_schedule_email?
    BaseRedis.key_exists?(Itil::RedisKeys::SKIP_SUBSCRIPTION_SCHEDULE_EMAIL % {account_id: id})
  end

  def invite_agents_v2_enabled?
    @invite_agents_v2_enabled ||= BaseRedis.key_exists?(Redis::RedisKeys::ENABLE_INVITE_AGENTS_V2) && invite_agents_v2?
  end

  def journeys_enabled?
    @journeys_enabled ||= features_included?(:journeys)
  end

  def checklist_enabled?
    @checklist_enabled ||= esm_agent_checklist? && service_catalog_enabled?
  end

  def journeys_configured?
    journey_statuses = JourneyService::Constants::JOURNEY_STATUSES.join(",")
    response = ::Journeys::ApiHelper.fetch_data(:journey_configs, { statuses: journey_statuses })
    response_data = response.present? ? response['response_data'] || [] : []
    journey_configs = response_data['journeyConfigs'] if response_data.present?
    journey_configs.present?
  end

  def get_journey_erm_flags
    @journey_erm_flags ||= ::Journeys::ErmFlagHelper.get_masked_erm_flags(self)
  end

  def segment
    return ACCOUNT_SEGMENT_TYPES[:default] unless Rails.env.production?
    value = fetch_segment_from_cache
    return value if value.present?
    populate_customer_info_from_interstellar
    fetch_segment_from_cache || ACCOUNT_SEGMENT_TYPES[:default]
  end

  def ticket_sharing_department_search?
    account_additional_settings_from_cache.ticket_sharing_configs[:ticket_sharing_for_requester_option] == 'department_users'
  end

  def max_workspaces_limit
    account_additional_settings_from_cache.additional_settings[:max_workspaces_limit] || Workspace::WORKSPACE_LIMIT
  end

  # PLG Experiments
  def primary_trial_account?
    !cloned_account? && !is_sandbox_account? && subscription_from_cache.trial?
  end

  def limit_bundle_requests_enabled?
    BaseRedis.key_exists?('LIMIT_BUNDLE_REQUESTS')
  end

  def custom_lookup_supported_for?(module_name)
    LookupFields::Constants::CUSTOM_LOOKUP_SUPPORTED_MODULES_MAPPING.fetch(module_name.to_s, -> { false }).call
  end

  def logging_for_approval_workflow?
    MemoizeUntil.min(:logging_for_approval_workflow_enabled) do
      $redis_others.get(Redis::RedisKeys::APPROVAL_WORKFLOW_LOG)
    end
  end

  def aurora_search_enabled?
    itsm_aurora_search?
  end

  def eligible_for_nudge?
    freddy_copilot_addon? && copilot_nudges_enabled?
  end

  def copilot_nudges_enabled?
    BaseRedis.key_exists?(Redis::RedisKeys::COPILOT_NUDGES_ENABLED) && !mee_stop_copilot_nudges?
  end

  def msp_client
    @msp_client ||= clients.find_by(display_id: Client::MSP_CLIENT_DISPLAY_ID)
  end

  def change_request_group_ids
    account_additional_settings_from_cache.additional_settings[:change_request_group_ids]
  end

  def freddy_insights_popup_enabled?
    key = Itil::RedisKeys::FREDDY_INSIGHT_POPUP % {region: PodConfig['CURRENT_POD']}
    BaseRedis.get_key(key).present?
  end

  def workspace_level_app_installation_enabled?
    BaseRedis.key_exists?(Redis::RedisKeys::WORKSPACE_LEVEL_APP_INSTALLATION_FOR_ALL) || workspace_level_app_installation?
  end

  def should_show_hierarchy?
    Account.current.itsm_category_hierarchy? && !portal_category_customization_enabled? && Account.current.support_v2?
  end

  def portal_category_customization_enabled?
    BaseRedis.get_key(Itil::RedisKeys::PORTAL_CUSTOMIZATION_KEY % { account_id: id, key_name:'tmpl_category_list' })
  end

  def plan_product_display_name
    ::SubscriptionPlan.product_display_name(subscription_from_cache.subscription_plan_id)
  end

  def msp_account_with_client_acl?
    msp_client_acl? && WorkspaceStrategies::Helpers::AccountSignup.fetch('msp_account?')
  end

  def similar_ticket_suggester_enabled?
    mee_sts_improvements? && FreddyConfigs.similar_incident_suggester_enabled?
  end

  def initiating_change_suggester_enabled?
    mee_sts_improvements? && FreddyConfigs.initiating_change_suggester_enabled?
  end

  def onboard_to_ai_agent_studio
    SidekiqWorker.enqueue(AgentStudioAccountUpdateWorker, { account_id: id })
  end

  def chat_ai_agent_studio_enabled?
    !msp_account? && features_included?(:chat_ai_agent) && allow_ai_agent_studio? && mee_chat_ai_agent_studio?
  end

  def chat_ai_agent_deployed_channels
    return chat_ai_agent_deployed_channels_default unless chat_ai_agent_studio_enabled?

    chat_ai_agent_deployed_channels_from_cache
  end

  def chat_ai_agent_deployed_channels_from_cache
    AiAgentChannelMapping::ACCOUNT_LEVEL_CHANNELS.transform_values do |channel_type|
      AiAgentChannelMapping.active_mapping_exists_for_account_channel?(id, channel_type)
    end
  end

  def chat_ai_agent_deployed_channels_default
    AiAgentChannelMapping::ACCOUNT_LEVEL_CHANNELS.transform_values { false }
  end

  def sts_in_default_region?
    region_code = CommonConstants::POD_REGION_MAPPINGS[PodConfig['CURRENT_REGION'].to_s]
    Freddy::CopilotConstants::STS_DEFAULT_REGIONS.include?(region_code.to_s.downcase)
  end

  def accessible_solution_categories
    solution_categories
  end

  # For backward compatibility, we need to track if the modern text editor was enabled previously for the account
  def modern_text_editor_enabled_previously?
    @modern_text_editor_enabled_previously ||= BaseRedis.sismember?(Redis::RedisKeys::MODERN_TEXT_EDITOR_ENABLED_ACCOUNTS, id)
  end

  def mee_csp_revamp_enabled?
    MemoizeUntil.min(:mee_csp_revamp_enabled) { BaseRedis.get_key(Itil::RedisKeys::MEE_CSP_REVAMP_ENABLED).present? } || mee_csp_revamp?
  end

  protected

    def external_url_is_valid?(url) 
      uri = URI.parse(url) 
      response = Net::HTTP.start(uri.host, uri.port) {|http| http.head(uri.path)} 
      response.is_a?(Net::HTTPSuccess) || response.is_a?(Net::HTTPRedirection) 
    rescue  ArgumentError
      false
    rescue Errno::ECONNREFUSED
      false
    rescue Errno::ETIMEDOUT
      false
    end

  private

    def subscription_created_before_cutoff?
      subscription.active? && subscription.created_at < Date.parse(Ubx::Constants::COPILOT_MIGRATION_ADDON_CUT_OFF_DATE)
    end

    def legacy_configs_enabled?
      FreddyConfigs.ticket_field_suggester_enabled? || FreddyConfigs.similar_incident_suggester_enabled?
    end

    def explore_plan_enabled_account? # used for test accounts BaseRedis.sadd('EXPLORE_PLAN_ENABLED_ACCOUNTS', <ACCOUNT_ID>)
      BaseRedis.sismember?('EXPLORE_PLAN_ENABLED_ACCOUNTS', id)
    end

    def freshrelease_enabled?
      Account.current.installed_app_data('freshrelease')
    end

    def allow_ai_agent_studio?
      BaseRedis.key_exists?(Redis::RedisKeys::AI_AGENT_STUDIO)
    end

    def acct_admin
      self.users.find_by(email: self.admin_email)
    end

    def signup_to_fluffy
      SidekiqWorker.enqueue(UpdateFluffy, { account_id: self.id, action: "create_account", granularity: "HOUR"})
    end

    # Removing stale domain mapping entries from global shard when the account creation is rolled back.
    def remove_stale_domain_mapping
      domain_mapping = DomainMapping.find_by(account_id: id) if id
      return unless domain_mapping
      shard = domain_mapping.shard
      shard&.destroy
      remove_global_shard_mapping
    end

    # rubocop:disable Style/RedundantSelf
    # rubocop:disable Style/GuardClause
    def handle_sandbox_data(args)
      return unless args.key?(:restore)
      expiry_date = args[:restore] ? DateTime.now + SANDBOX_EXPIRY_DAYS.days : 1.month.from_now
      dq_sandbox_destroy(self)
      nq_sandbox_destroy(self, expiry_date.iso8601, {create_tag: false})
    end

    def signup_to_citadel
      SidekiqWorker.enqueue(UpdateCitadel, {action: :create_account})
    end

    # rubocop:enable Style/RedundantSelf
    # rubocop:enable Style/GuardClause

    def execute_on_prod_account(shard_key, &block)
      Sharding.select_shard_of(shard_key) do
        Sharding.run_on_replica { yield }
      end
    end

    def handle_im_cloned_account(detached_clone)
      enable_fmp_relevant_sandbox_flags_in_fmp
      update_subscription_im_cloned_account
      return unless detached_clone
      account_additional_settings.additional_settings.delete(:cloned_account)
      account_additional_settings.save
    end

    def update_subscription_im_cloned_account
      subscription.set_billing_params(Subscription::Currencies::Constants::DEFAULT_CURRENCY)
      subscription.update_columns(subscription_currency_id: subscription.subscription_currency_id, state: Subscription::TRIAL)
    end

    def enable_fmp_relevant_sandbox_flags_in_fmp
      FeatureManagement::AccountSyncService.new({ action: :sync_sandbox }).call
    end

    def fetch_segment_from_cache
      segment_info_key = Redis::RedisKeys::ACCOUNT_SEGMENT_INFO % {account_id: id}
      BaseRedis.get_key(segment_info_key)
    end

    def populate_customer_info_from_interstellar
      response = Interstellar::Integration.new.fetch_customer_info
      segment_type = Interstellar::Integration.new.extract_segment_type(response)
      update_redis_with_customer_info(segment_type)
    end

    def update_redis_with_customer_info(segment_type)
      account_segment_cache_key = Redis::RedisKeys::ACCOUNT_SEGMENT_INFO % { account_id: id }
      if segment_type == ACCOUNT_SEGMENT_TYPES[:default] && created_at > 1.hour.ago
        BaseRedis.set_key_and_expiry(account_segment_cache_key, segment_type, 1200)
        # 20 minutes expiry(Data enrichment(clay) process will take max of 20 minutes to update source and size range of an account)
      else
        BaseRedis.set_key(account_segment_cache_key, segment_type)
      end
    end

  # should be removed after new-gen project migration
  def non_default_projects_exists?
    ActiveRecord::Base.execute('select title from projects where account_id = ? and display_id != 1', id ).count > 0
  end
end
