class Account
  module ItilAccount
    extend ActiveSupport::Concern

  included do
    include Cache::Memcache::Itil::Account
    include Cmdb::CmdbHelper
    include DiscoveryAuthenticationConcern
    include Redis::OthersRedis
    include Redis::TicketsRedis
    include Itil::SaveModelChanges
    include Cache::Memcache::Itil::DepartmentForm

    include Redis::PortalRedis
    include Phone::ConfigHelper
    include Integration::ConfigHelper
  end

  DOWNGRADE_FEATURE_LIST = [:forums, :surveys, :timesheets, :multiple_emails, :enterprise_reporting,
    :msp_enable, :freshplug_plugin, :scheduler, :customer_slas, :customer_olas, :whitelisted_ips, :problem_module, :change_module,
    :release_module, :custom_roles, :layout_customization, :multiple_business_hours, 
    :multi_language, :service_catalog, :contract, :gamification, :round_robin,
    :priority_matrix, :mailbox, :collision, :delegate_approvals,
    :cmdb , :project, :dynamic_sections, :helpdesk_restriction_toggle, :collaboration, 
    :freshvisuals, :employee_onboarding, :sandbox_display, :freshrelease, :agent_assignability, :cab_meeting, :request_for_change,
    :advanced_access_control, :business_rules, :fr_project, :purchase_order, :workflow_orchestration, :virtual_agent,
    :display_alert_management, :service_awareness, :business_object, :secret_groups, :oncall_scheduling
  ]


  def find_ci_field_types(ci_type, field_types)
    ci_type_fields.visible.where(field_type: field_types, ci_type_id: ci_type.path_ids).all
  end

  def system_user_email
    "system-noreply@#{full_domain}"
  end

  #redis key set only for existing accounts. Slowly Service Request(ticket with type SR) will be deprecated
  def is_service_request_visible?
    get_others_redis_key((Itil::RedisKeys::SHOW_SERVICE_REQUEST % {:account_id => self.id}))
  end

  def has_alert_ticket_type?
    true if self.ticket_types_from_cache.find_index{ |t| t.value == 'Alert'}
  end

  def analytic_reports_migrated?  
    metadata = self.account_additional_settings_from_cache.additional_settings
    metadata.key?(:freshvisuals_sync_progres) ? false : true
  end

  def add_feature(feature_name)
    features.send(feature_name).create
  end

  def disable_msp
    if multiple_portals_feature_enabled?
      AccountMode::MspToEsm.new(self).call
    else
      delete_portals
    end
    remove_feature(:msp_plugin)
    disable_integrations
    delete_email_configs
    process_msp_to_freshid_v2_migration(false) unless freshid_phase3_enabled?
  end

  def session_timeout_enabled?
    session_timeout.present?
  end

  def us_pod?
    shard = ShardMapping.fetch_by_account_id(self.id)
    shard.try(:pod_info).eql?("poduseast1".freeze)
  end

  def currency_symbol
    account_additional_settings_from_cache.currency_symbol
  end

  def dateformat_type(format)
    @account_date_format ||= account_additional_settings_from_cache.date_format
    ::AccountConstants::DATA_DATEFORMATS[::AccountConstants::DATEFORMATS[@account_date_format]][format]
  end
  
  def show_footer? 
      #Hide "Powered By/ Service Desk Software" footer for active accounts except Sprout or if the redis key is set
    (!subscription_from_cache.active? || subscription_from_cache.sprout?) && !exists?(::Itil::RedisKeys::SKIP_FOOTER % {:account_id => self.id})
  end

  def paid?
    subscription_from_cache.paid_account?
  end

  def paying?
    subscription_from_cache.itil_paying_account?
  end

  def urgency_impact_present?
    account_id = cloned_account? ? fetch_source_account_id : id
    return true if account_id && account_id > AppConfig['priority_matrix_default_starting_account']
    defined?(@fields_present) ? @fields_present : @fields_present = exists?(::Itil::RedisKeys::URGENCY_IMPACT_KEY % {account_id: id})
  end
  
  def attachment_secret
    self.account_additional_settings_from_cache.secret_keys[:attachment_secret]
  end

  def registration_key(discovery_type, os_type = nil)
    payload = {}
    if os_type.eql?('windows')
      payload[:portal_url] = "https://discovery-#{::CommonConstants::POD_NAME_REGION_MAP[PodConfig['CURRENT_POD']]}.#{AppConfig[:base_domain][Rails.env]}"
      payload[:account_full_domain] = "https://#{full_domain}"
      payload[:account_id] = id
      merge_registration_key_regenerated_epoch(payload, discovery_type)
    else
      payload[:portal_url] = "https://#{full_domain}"
    end
    secret = discovery_register_secret_cache(discovery_type.to_s)
    JWT.encode(payload, secret)
  end

  def registration_key_secret(discovery_type)
    configs.asset_discovery_config&.dig("#{discovery_type}_secret".to_sym) || "#{::Cmdb::Discovery::Constants::REGISTRATION_KEY_SECRET[discovery_type]}_#{id}"
  end

  def clear_account_features_cache
    key = MemcacheKeys.key(:features_list, self.id)
    MemcacheKeys.delete_from_cache key
    self.reset_feature_from_cache_variable
  end

  def department_form_from_cache
    @department_form ||= form_from_cache
  end

  def employee_onboarding_groups
    @onboarding_groups ||= self.employee_onboarding_form.present? ? onboarding_groups_from_cache : []  
    @onboarding_groups.kind_of?(Array) ? {"requester" => @onboarding_groups, "agent" => []} : @onboarding_groups
  end

  def employee_offboarding_groups
    @offboarding_groups ||= employee_offboarding_form.present? ? offboarding_groups_from_cache : {}
  end

  def incr_portal_cache_version
    key = ::Redis::RedisKeys.key(:portal_cache_version, self.id)
    increment_portal_redis_version key
  end

  def get_max_onboarding_request_display_id
    self.employee_onboardings.maximum('display_id').to_i + 1
  end
  
  def emp_onboarding_enabled?
    @onb_enabled ||= begin 
      self.employee_onboarding_form.blank? ? false : self.employee_onboarding_form.active?
    end
  end
  
  #@Abhi: need to meta
  def service_catalog_enabled?
    defined?(@sc_enabled) ? @sc_enabled : @sc_enabled = features_included?(:service_catalog)
  end
  
  def set_data_drop_key(feature_name)
    redis_key = Itil::RedisKeys.const_get("#{feature_name.upcase}_DATA_DROP") 
    date = CommonConstants.data_retention_date.to_time.to_i
    BaseRedis.set_others_sorted_key(redis_key,date,self.id)
  end

  def new_signup?
    saved_changes.include?(:name) && name_before_last_save.nil?
  end

  def block_account
    self.subscription_from_cache.update!(state: Subscription::SUSPENDED)
    ShardMapping.fetch_by_account_id(self.id).update!(status: ShardMapping::STATUS_CODE[:not_found])
    block_sandbox_account! if self.has_sandbox?
  end

  def agent_field_visible?
    return @_agent_field_visible if defined?(@_agent_field_visible)
    @_agent_field_visible = ticket_fields_from_cache.find { |field| field.name.eql?('agent') }.visible_in_portal
  end

  # If custom_cc_limit updated via script, also update cache version for this account
  # DataVersion::Account.set(account_id: id, entity: Helpdesk::TicketField.name)
  def custom_cc_limit
    return unless Account.current&.custom_cc_limit?
    return @custom_cc_limit if defined?(@custom_cc_limit)
    key = Redis::RedisKeys.key(:custom_cc_limit, Account.current.id)
    @custom_cc_limit = BaseRedis.get_key(key).to_i
  end

  def ticket_custom_field_names
    ::Helpdesk::TicketField.all_custom_fields.select(:id, :name).includes(:nested_ticket_fields).each_with_object([]) do |f, arr|
      arr << f.name.to_sym
      f.nested_ticket_fields.each { |n| arr << n.name.to_sym }
    end
  end

  private

  def merge_registration_key_regenerated_epoch(payload, discovery_type)
    payload[:reg_key_regenerated_epoch] = registration_token_regenerated_epoch(discovery_type) if registration_token_regenerated?(discovery_type)
  end

  def delete_portals
    self.portals.exclude_main_portal.each do |portal|
      begin
        portal.destroy
      rescue Exception => e
        NewRelic::Agent.notice_error(e)
      end
    end
  end

  def delete_email_configs
    all_email_configs.where.not(department_id: nil).includes(:imap_mailbox, :smtp_mailbox).find_each(&:destroy)
  end

  def disable_integrations
    self.installed_applications.where(["applications.name IN ('sugarcrm')"])
      .joins("INNER JOIN applications ON applications.id=installed_applications.application_id").map(&:destroy)
  end

  def block_sandbox_account!
    sandbox_account_id = self.sandbox_account_id
    Sharding.select_sandbox_shard do
      sb_account = Account.fetch_by_id(sandbox_account_id).make_current
      sb_account.subscription_from_cache.update!(state: Subscription::SUSPENDED)
      self.make_current
    end
    ShardMapping.fetch_by_account_id(sandbox_account_id).update!(status: ShardMapping::STATUS_CODE[:not_found])
  end
  end
end
