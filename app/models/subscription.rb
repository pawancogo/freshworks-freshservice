class Subscription < ApplicationRecord

  include ::UtilityConcerns::CentralService
  include SubscriptionsHelper
  include ::FreshidConcerns::Syncable

  self.primary_key = :id
  
  AGENTS_FOR_FREE_PLAN = 3

  SUBSCRIPTION_ATTRIBUTES = { 
    account_id: :account_id,
    amount: :amount,
    state: :state,
    subscription_plan_id: :subscription_plan_id,
    agent_limit: :agent_limit,
    free_agents: :free_agents,
    renewal_period: :renewal_period,
    subscription_discount_id: :subscription_discount_id,
    usd_equivalent: :usd_equivalent 
  }

  CLOUD_TYPES = {
    itsm: 'ITSM',
    esm: 'ESM',
    msp: 'MSP'
  }.deep_freeze

  ADDRESS_INFO = [:first_name, :last_name, :line1, :line2, :city, :state, :country, :zip, :phone, :state_code]

  ADDITIONAL_INFO_ATTRIBUTES = [:amount_without_tax, :transaction_limit, :requester_pm_total_licenses, :trialed_saas_management, :saas_user_limit, :customer_id, :non_renewing, :resync_bundle_id, :cloud_type, :unified_billing_enabled, :sandbox_addon_max_limit, :max_cloned_instances_limit]
  AUTOPILOT_FIELDS = ["state", "next_renewal_at", "renewal_period", "amount", "subscription_plan_id", "agent_limit"]

  ACTIVE = "active"
  TRIAL = "trial"
  FREE = "free"
  SUSPENDED = "suspended"
  RESTRICTED = "restricted"
  ACTIVE_FREE = [ACTIVE, FREE]
  private_constant :ACTIVE_FREE
  
  #Order should not be changed, since index based selection is used in many places
  SUBSCRIPTION_TYPES = [ACTIVE, TRIAL, FREE, SUSPENDED, RESTRICTED].deep_freeze

  AUDIT_LOG_FIELDS = [:subscription_plan_id, :subscription_currency_id, :state, :renewal_period, :agent_limit, :asset_size, :amount]
  
  UBX_MIGRATION_STATUSES = {
    not_migrated: 0,
    migrated: 1,
    invoice_migrated: 2,
  }.freeze

  CHARGEBEE_SUBDOMAIN = Billing::UBX_CONFIG['subscription_currencies'].invert.deep_freeze

  belongs_to_account
  belongs_to :subscription_plan
  has_many :subscription_payments
  has_one :billing_address,class_name: 'Address',as: :addressable,dependent: :destroy

  has_many :subscription_addon_mappings, class_name: "Subscription::AddonMapping"
  
  has_many :addons, class_name: "Subscription::Addon", through: :subscription_addon_mappings, source: :subscription_addon, 
    foreign_key: :subscription_addon_id, after_add: :addon_added, before_remove: :addon_removed

  belongs_to :currency, class_name: "Subscription::Currency", foreign_key: :subscription_currency_id

  delegate :name,:canon_name, to: :subscription_plan, prefix: :plan
  
  before_create :set_renewal_at
  before_save :update_amount, unless: :is_sandbox?
  before_save :validate_cloud_type
  
  before_update :cache_old_model, :update_cancelled_at
  before_update :check_suspicious_change
  # after_update :update_features 

  after_update :update_bundle_details

  after_commit :soft_delete_instances, on: :update, if: -> { saved_change_to_state? && subscription_suspended? }
  after_commit :handle_sandbox_on_reactivate, on: :update, if: -> { saved_change_to_state? && status_changed_from_suspended? && subscription_activated? && account.instance_management_enabled? }
  after_commit :update_crm, :destroy_nuo_flags, :update_fluffy, :update_citadel, on: :update
  after_commit :clear_ubx_vendor_id_cache, on: :update, if: -> { ubx_subscription_id_previously_changed? }
  after_commit :clear_account_susbcription_cache
  after_commit :remove_daypass_discount
  after_commit :create_deleted_customers_info, if: -> { subscription_suspended? }
  after_commit :create_churn_ticket, if: -> { subscription_suspended? && !status_changed_from_trial? }
  after_commit :update_connector_apps, on: :update, if: :can_update_connector_apps?

  after_update_commit :agent_limit_im_reverse_sync, if: -> { Account.current.reverse_sync_for_im_sandbox_accounts? }
  central_publishable central_target: :subscription, blueprint: SubscriptionBlueprint, on: %i[update]

  attr_accessor :creditcard, :address, :billing_cycle, :ubx_pc_version, :addons_changed
  attr_reader :response
  
  scope :paying_subscriptions, -> { where(["state = '#{ACTIVE}' AND amount > 0.00"]).includes(:currency) }
  
  scope :free_subscriptions, -> { where(state: ACTIVE_FREE, amount: '0.00') }
  
  scope :filter_with_currency, lambda { |currency|
    where(subscription_currency_id: currency.id)
  }
  
  scope :filter_with_state, lambda { |state|
    where(state: state)
  }


  delegate :contact_info, :admin_first_name, :admin_last_name, :admin_email, :admin_phone, 
            :invoice_emails, to: "account.account_configuration"
  delegate :name, :full_domain, to: "account", prefix: true
  
  concerned_with :itil_subscription
  include ::Subscription::ItilSubscription

  delegate :name, :billing_site, :billing_api_key, :exchange_rate, to: :currency, prefix: true

  # renewal_period is the number of months to bill at a time
  # default is 1
  validates_numericality_of :renewal_period, only_integer: true, greater_than: 0
  # validates_numericality_of :amount, greater_than_or_equal_to: 0
  # validate_on_create :card_storage
  validates_inclusion_of :state, in: SUBSCRIPTION_TYPES
  # validates_numericality_of :amount, if: :free?, equal_to: 0.00, message: I18n.t('not_eligible_for_free_plan')
  validates_numericality_of :agent_limit, if: :free?, less_than_or_equal_to: AGENTS_FOR_FREE_PLAN, message: I18n.t('not_eligible_for_free_plan')

  validate :chk_change_agents, on: :update, unless: lambda { |r| r.trial? or r.suspended? }

  after_commit :push_to_ubx, on: :create, if: Proc.new { Account.current.ubx_enabled_for_signup? && !Account.current.aloha_signup? }

  after_commit :push_to_central_with_routing_key, on: :update

  after_commit :update_devops_account, on: :update, if: Proc.new { |s| Account.current.devops_platform_enabled? && (s.state_previously_changed? || s.subscription_plan_id_previously_changed?) }

   # These codes are mandated by edge manager
   CITADEL_SUBSCRIPTION_TYPES = {
    ACTIVE => 1,
    FREE => 2,
    TRIAL => 3,
    SUSPENDED => 4
  }.freeze

  def addon_added(addon)
    (@added_addons ||= []) << addon
  end

  def addon_removed(addon)
    (@removed_addons ||= []) << addon
  end

  def added_addons
    @added_addons || []
  end

  def removed_addons
    @removed_addons || []
  end

  def self.customer_count
   where(state: ACTIVE_FREE).count
  end

  def self.free_customers
   where(state: ACTIVE_FREE, amount: 0.00).count
  end

  def self.paid_agent_count
    where(" state = '#{ACTIVE}' and amount > 0.00").sum('agent_limit - free_agents').to_i
  end

  #Total monthly revenue in USD
  def self.monthly_revenue    
    paying_subscriptions().inject(0) { |sum, subscription| sum + subscription.cmrr }
  end

  #Monthly revenue in local currency
  def self.fetch_monthly_revenue(currency)
    subscriptions = paying_subscriptions.filter_with_currency(currency)
    subscriptions.inject(0) { |sum, subscription| sum + subscription.cmrr_in_local_currency }
  end

  def self.free_agent_count
    where(state: ACTIVE_FREE).sum(:free_agents).to_i
  end

  def self.fetch_by_account_id(account_id)
    key = MemcacheKeys.key(:account_subscription, account_id)
    cache_data = MemcacheKeys.get_from_cache(key)
    if cache_data.nil? || cache_data.is_a?(NullObject)
      cache_data = Subscription.find_by(account_id: account_id)
      Rails.logger.info("Subscription data is nil from DB for account #{account_id}, UUID - #{Thread.current[:message_uuid]}. So setting NullObject to cache") if cache_data.nil?
	  cache_data, modified_expiry = MemcacheKeys.set_null(cache_data)
	  MemcacheKeys.cache(key, cache_data, modified_expiry)
    end
    MemcacheKeys.unset_null(cache_data)
  end

  def self.product_trial_days
    (Time.now.utc + no_of_trial_days.days).to_i
  end

  def self.no_of_trial_days
    MemoizeUntil.hour(:no_of_trial_days) do
      (BaseRedis.get_key(Redis::RedisKeys::PRODUCT_TRIAL_DAYS) || Billing::Constants::DEFAULT_TRIAL_DAYS).to_i
    end
  end

  def self.business_agents_addon_plan?(plan_name)
    !!::SubscriptionPlan::BUSINESS_AGENT_ADDON_PLANS[::SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[plan_name.to_sym]]
  end

  def self.itim_plan?(plan_name)
    !!::SubscriptionPlan::ITIM_SUPPORTED_PLANS[::SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[plan_name.to_sym]]
  end

  def free_assets
    SubscriptionPlan::PLAN_FREE_ASSETS[SubscriptionPlan::SUBSCRIPTION_PLAN_IDS[self.plan_id].downcase.to_sym]
  end

  def cmrr
    (usd_equivalent/renewal_period).to_f
  end

  def usd_equivalent
    (sub_total * currency_exchange_rate).to_f
  end

  def cmrr_in_local_currency
    (sub_total/renewal_period).to_f
  end
  
  # This hash is used for validating the subscription when a plan
  # is changed.  It includes both the validation rules and the error
  # message for each limit to be checked.
#  Limits = {
#    Proc.new {|account, plan| !plan.user_limit || plan.user_limit >= Account::Limits['user_limit'].call(account) } => 
#      'User limit for new plan would be exceeded.  Please delete some users and try again.'
#  }
  
  # Changes the subscription plan, and assigns various properties, 
  # such as limits, etc., to the subscription from the assigned 
  # plan.  When adding new limits that are specified in 
  # SubscriptionPlan, don't forget to add those new fields to the 
  # assignments in this method.
  def plan=(plan)
    #On new sign ups consider the renewal period from the plan eg. 12 for forestfeb2018
    self.renewal_period = billing_cycle || plan.renewal_period
    self.subscription_plan = plan
    self.free_agents = plan.free_agents if free_agents.nil?
    self.day_pass_amount = plan.day_pass_amount
  end

  # The plan_id and plan_id= methods are convenience methods for the
  # administration interface.
  def plan_id
    subscription_plan_id
  end
  
  def plan_id=(a_plan_id)
    self.plan = SubscriptionPlan.find(a_plan_id) if a_plan_id.to_i != subscription_plan_id
  end
  
  def trial_days
    # previous implementation "((self.next_renewal_at.to_i - Time.now.to_i) / 86400).to_i" was giving "n - 1" days
    # since it is calculated in integer floor. new implementation calculates with decimal and ceil
    next_renewal_at ? ((next_renewal_at.to_i - Time.now.utc.to_i) / 86400.00).ceil : 0
  end
  
  def paid_agents
    (agent_limit - free_agents)
  end
  
  def suspended?
    state.eql?(SUSPENDED)
  end

  def active?
    state.eql?(ACTIVE)
  end
  
  def trial?
    state.eql?(TRIAL)
  end

  def free?
    state.eql?(FREE)
  end

  def restricted?
    state.eql?(RESTRICTED)
  end

  def sprout?
    subscription_plan.name == SubscriptionPlan::SUBSCRIPTION_PLANS[:sprout]
  end

  def starter?
    subscription_plan.name == SubscriptionPlan::SUBSCRIPTION_PLANS[:starter]
  end

  def core?
    SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:core] == account.subscription_from_cache.subscription_plan_id
  end

  def premium?
    SubscriptionPlan.premium?(plan_id)
  end

  def classic?
    subscription_plan.classic
  end

  def convert_to_free
    self.state = Subscription::FREE if self.card_number.blank?
    self.agent_limit = Subscription::AGENTS_FOR_FREE_PLAN
    self.day_pass_amount = subscription_plan.day_pass_amount
    self.asset_size = 0
    self.next_renewal_at = Time.now.advance(:months => self.renewal_period)
    self.free_assets = subscription_plan.free_assets
    self.requester_limit = Subscription::REQUESTERS_FOR_FREE_PLAN
  end

  def not_editable_plan?
    return true if Account.current.reseller_paid_account?
    auto_collection_off_or_non_renewing?
  end

  def applicable_addons(addons, plan)
    addons.to_a.compact.select { |addon| addon if addon.allowed_in_plan?(plan) }
  end

  def set_billing_params(currency)
    currency_object = Subscription::Currency.find_by(name: currency)
    self.currency = currency_object unless self.currency&.id == currency_object.id
  end

  def set_cloud_type(cloud_type, template_type_id = nil)
    self.cloud_type ||= {}
    self.cloud_type[:name] = cloud_type
    set_template_type_id(template_type_id) if template_type_id
  end

  def set_contract_end_date(contract_end_millis = nil)
    self.contract_end_date = contract_end_millis && Time.at(contract_end_millis).to_datetime.utc
  end

  def set_template_type_id(template_type_id)
    self.cloud_type[:template_type_id] = template_type_id
  end

  def retrieve_addon_price(addon)
    Billing::Service::AddonService.addon_amount(addon_mapping[addon]) / 100.0
  end

  def trial_expired?
    suspended? and card_number.blank? and subscription_payments.empty?
  end

  def chk_change_agents
    return if skip_entity_limit_validation
    errors.add(:base, I18n.t("subscription.error.lesser_agents", agent_count: account.full_time_agents.count)) if agent_limit && agent_limit < account.full_time_agents.count
  end

  def available_free_agents
    agents = agent_limit || account.full_time_agents.count
    if (free_agents >= agents) 
      available_free_slots = (free_agents - agents).to_s + " available"
    else
      available_free_slots = free_agents
    end
    available_free_slots
  end
  
  def set_billing_info(card)
    self.card_number = card.masked_number
    self.card_expiration = "%02d-%d" % [card.expiry_month, card.expiry_year]
  end

  def clear_billing_info
    self.card_number = nil
    self.card_expiration = nil
    self.billing_id = nil
  end

  def paid_account?
    active?
  end
  alias :is_paid_account :paid_account?

  def renewal_in?(time_period)
    (Time.zone.now + time_period) >= next_renewal_at
  end

  def billing_cycle_start_date
    next_renewal_at - renewal_period.months
  end

  def can_downgrade_now?
    !active?
  end

  def daypass_addon_id
    WorkspaceStrategies::Helpers::AccountSubscription.fetch('daypass_addon_id', day_pass_discounted: day_pass_discounted?, subscription_plan: subscription_plan.display_name.downcase, product_name: product_daypass_addon_name)
  end

  def product_daypass_addon_name
    SubscriptionPlan::SUBSCRIPTION_PLANS_PRODUCT_BY_ID[subscription_plan_id]
  end

  def payment_status
    self.card_number.blank? ? :offline : :online
  end

  def billing_period
    Billing::Subscription::BILLING_PERIOD[self.renewal_period]
  end

  ADDITIONAL_INFO_ATTRIBUTES.each do|key|
    define_method "#{key}" do
      additional_info["#{key}"]
    end

    define_method "#{key}=" do |value|
      data = additional_info
      data["#{key}"]= value
      self.additional_info = data
    end
  end

  def sub_total
    self.amount_without_tax || self.amount
  end

  def deal_amount
    (cmrr - @old_subscription&.cmrr.to_f).round(2)
  end

  def valid_predictive_intelligence_forest_plan?
    SubscriptionPlan::ML_TFS_PLANS.key?(subscription_plan_id)
  end

  def clear_saas_info_key(key)
    add_info = additional_info
    add_info.delete(key)
    self.additional_info = add_info
  end

  def enterprise_plan?
    SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:enterprise] == account.subscription.subscription_plan_id
  end

  def sneaky_save_and_clear_cache
    update_columns(changed.index_with { |attr| send(attr) }) if changed?
    clear_account_susbcription_cache
  end

  def billing_site
    return @billing_url if defined?(@billing_url)
    @billing_url = billing_url(account.ubx_vendor_id_from_cache)
  end

  def freddy_addon_id(name, addon_currency, period = Billing::Subscription::BILLING_PERIOD[1])
    addon_currency = currency_name.downcase unless addon_currency
    %{#{SubscriptionPlan::FREDDY_ADDONS[name]}_#{addon_currency}_#{period}}
  end

  def fsitim_addon_id(addon_name, addon_currency , renewal_period = Billing::Subscription::BILLING_PERIOD[1])
    addon_currency = currency_name.downcase unless addon_currency
    %{fsitim_#{addon_name.to_s.downcase}_#{addon_currency}_#{renewal_period}}
  end

  protected
    
    def set_renewal_at
      return if self.subscription_plan.nil? || self.next_renewal_at
      renewal_period_hash = trial? ? { days: self.class.no_of_trial_days } : { months: renewal_period }
      self.next_renewal_at = Time.now.advance(renewal_period_hash)
    end
    
    # If the discount is changed, set the amount to the discounted
    # plan amount with the new discount.
    def update_amount
      # if account is in suspended state then don't update the amount in DB
      return if suspended?
      self.amount = subscription_plan.amount if amount.blank? or Rails.env.test? or ENV['RSPEC'] or account.cloned_account?
    end

    # Validates that only the expected cloud type names are getting stored.
    def validate_cloud_type
      new_cloud_type_value = changes.dig("additional_info", 1, "cloud_type", "name")&.downcase&.to_sym
      raise "Invalid cloud type: #{new_cloud_type_value}" if new_cloud_type_value.present? && !::Subscription::CLOUD_TYPES.key?(new_cloud_type_value)
    end
    
    def cache_old_model
      @old_subscription = Subscription.find id
    end

    def finished_trial?
      next_renewal_at < Time.zone.now
    end

    def free_plan?
      self.subscription_plan.name == SubscriptionPlan::SUBSCRIPTION_PLANS[:free]
    end

    def set_free_plan_agnt_limit
      self.agent_limit = AppConfig['free_plan_agts'] if free_plan?
    end

    def is_sandbox?
      self.account.is_sandbox?
    end

    def additional_info
      read_attribute(:additional_info) || {}
    end

  private

    def agent_limit_im_reverse_sync
       SidekiqWorker.enqueue(InstanceManagement::ReverseSyncWorker,
        {
          account_id: Account.current.id,
          model_name: 'Subscription',
          entity_api_name: 'agent_limit', # dummy api_name
          operation: :update,
          entity_hash: { agent_limit: agent_limit }
        }
      )
    end

    def im_reverse_sync(operation = nil, entity_api_name = nil, options = {})
      Rails.logger.info("subscription operation:: #{operation.inspect}")
      Rails.logger.info("subscription options:: #{options.inspect}")
      acc_subscription = Account.current.subscription
      acc_subscription.update_columns(agent_limit: options['agent_limit'])
      Rails.logger.info("clear_subscription_from_cache options")
      Account.current.clear_subscription_from_cache
    end
    alias_method :import_agent_limit, :im_reverse_sync

    def auto_collection_off_or_non_renewing?
      !auto_collection? || non_renewing
    end

    def check_suspicious_change
			BaseRedis.set_key_and_expiry(Redis::RedisKeys.key(:subscription_state_spam_watcher, account.id), true, 24.hours.to_i) if state_changed? && active? && account.created_at > 5.days.ago
		end

    def auto_collection?
        account_additional_settings[:auto_collection] == Billing::Constants::ONLINE
    end

     def push_to_ubx
       SidekiqWorker.enqueue(Billing::FreshPipeSubscriptionCreate,  {ubx_pc_version: ubx_pc_version})
    end

    def account_additional_settings
      account.account_additional_settings_from_cache.additional_settings
    end

    def push_to_central_with_routing_key
      return if @central_changes.blank?
      payload = construct_routing_key_payload
      LoadBalancedSidekiqWorker.enqueue(FreshPipe,  { params: payload, version: 2 })
      Rails.logger.tagged("CENTRAL-WITH-ROUTING_KEY-#{account.id}") { Rails.logger.info("params: #{payload.inspect}") }
    end

    def construct_routing_key_payload
      params = collect_properties_v2
      params[:routing_key] = 'subscription_update'
      params
    end

    def collect_properties_v2(options = {})
      @collect_properties_v2 ||= begin
        params = super(options)
        # added for auditlog global filter in workspaces
        params[:central_properties][:workspace_filter] = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
        params
      end
    end

    def collect_model_changes
      begin
        change_to_collect = saved_changes
        if (change_to_collect.symbolize_keys.keys & AUDIT_LOG_FIELDS).empty?
          @central_changes = nil
        else
          super()
          # filtering only the valid fields.
          @central_changes = @central_changes.extract!(*AUDIT_LOG_FIELDS)

          if @central_changes.has_key?(:subscription_plan_id)
            @central_changes[:subscription_plan_name] = [SubscriptionPlan::SUBSCRIPTION_PLAN_NAME_BY_ID[@central_changes[:subscription_plan_id].first], SubscriptionPlan::SUBSCRIPTION_PLAN_NAME_BY_ID[@central_changes[:subscription_plan_id].last]]
            if self.non_asset_plan?
              old_asset_size = self.asset_size
              new_asset_size = self.asset_limit-SubscriptionPlan::PLAN_FREE_ASSETS[:blossomfeb2018]
              @central_changes[:asset_size] = [old_asset_size, new_asset_size] if old_asset_size != new_asset_size
            end
          end
          if @central_changes.has_key?(:renewal_period)
            @central_changes[:renewal_period] = [SubscriptionPlan.billing_cycle_names_by_key[@central_changes[:renewal_period].first],SubscriptionPlan.billing_cycle_names_by_key[@central_changes[:renewal_period].last]]
          end

          # tracking currency changes.
          if @central_changes[:subscription_currency_id]
            @central_changes[:currency_name] = [
              Subscription::Currency.find_by(id: @central_changes[:subscription_currency_id].first)&.name,
              self.currency_name
            ]
            @central_changes.delete(:subscription_currency_id)
          end
        end
      rescue => e
        NewRelic::Agent.notice_error(e)
        @central_changes = nil
      end
      @central_changes
    end

    def push_to_central_v2
      return if @central_changes.blank? && !addons_changed
      shard_status = ShardMapping.fetch_by_account_id(account.id).status
      if shard_status == ShardMapping::STATUS_CODE[:not_found]
        params = collect_properties_v2
        params[:view] = :v2
        central_payload = CentralBlueprint.render_as_hash({}, params)
        central_payload[:skip_payload_building] = true
        Rails.logger.tagged("CENTRAL-WITH-SUBSCRIPTION-UPDATE-#{account.id}") { Rails.logger.info("params: #{central_payload.inspect}") }
        GlobalSidekiqWorker.enqueue(FreshPipe, {params: central_payload, version: 2})
      else
        super()
      end
    end

    [SUSPENDED].each do |status|
      define_method "status_modified_to_#{status}?"  do
        state_changed? and state == status
      end

      define_method "status_modified_from_#{status}?"  do
        state_changed? and state_change[0] == status
      end
    end

    def update_cancelled_at
      if status_modified_to_suspended?
        self.cancelled_at = Time.zone.now
      elsif status_modified_from_suspended?
        self.cancelled_at = nil
      end
    end

    def day_pass_discounted?
      BaseRedis.key_exists?(Itil::RedisKeys::DAY_PASS_DISCOUNTED_ACCS % {account_id: account_id})
    end

    # update from event directly using subscription handler
    def update_connector_apps
      Rails.logger.info("ItilSubscription :: update_connector_apps")
      integration_addon = addons.select { |addon| Subscription::Addon::INTEGRATION_ADDON == addon.name }&.first
      Billing::Handler::Addons::IntegrationCenter.call(addon: integration_addon, subscription: subscription, options: {operation: :updated}) if integration_addon.present?
    end

    def can_update_connector_apps?
      (saved_change_to_renewal_period? || (status_changed_from_suspended? && subscription_activated?))
    end

    def update_crm
      if autopilot_fields_changed? and Rails.env.production?
        SidekiqWorker.enqueue(Interstellar::SubscriptionEventsWorker, { event: :subscription_updated })
      end
    end

    def autopilot_fields_changed?
      AUTOPILOT_FIELDS.each do |field|
        return true if self.send(field) != @old_subscription.send(field)
      end
      nil
    end

    def addon_mapping
      {
        day_pass: daypass_addon_id
      }
    end

    def remove_daypass_discount
      return unless previous_changes.key?('subscription_plan_id') && day_pass_discounted?
      BaseRedis.remove_key(Itil::RedisKeys::DAY_PASS_DISCOUNTED_ACCS % {account_id: account_id})
    end

    def clear_account_susbcription_cache
      account.clear_subscription_from_cache
      ::Subscription::CloudTypes.clear_cached_cloud_type
    end

    def clear_ubx_vendor_id_cache
      account.clear_ubx_vendor_id_from_cache
    end

    def destroy_nuo_flags
      Account.current.clear_demo_request! if @old_subscription.trial? && active?
    end

    def update_fluffy
      SidekiqWorker.enqueue(UpdateFluffy, { account_id: self.account_id, action: "update_account", granularity: "HOUR"}) unless subscription_plan_id == @old_subscription.subscription_plan_id
    end

    def update_citadel
      metadata = citadel_metadata_updates_for_current_save
      plan = CITADEL_SUBSCRIPTION_TYPES[state] unless state == @old_subscription.state
      return if plan.blank? && metadata.blank?
      SidekiqWorker.enqueue(
        UpdateCitadel,
        { action: :update_account, account_id: account.id, plan: plan, metadata: metadata }.compact_blank
      )
    end

    def citadel_metadata_updates_for_current_save
      meta = {}
      meta['subscribed_agents'] = agent_limit unless agent_limit == @old_subscription.agent_limit
      meta['fw-otel-acc-plan'] = subscription_plan_id unless subscription_plan_id == @old_subscription.subscription_plan_id
      meta
    end

    def billing_url(id)
      "https://#{chargebee_subdomain}.chargebee.com/admin-console/subscriptions/#{id}"
    end

    def chargebee_subdomain
      unified_billing_site = Rails.env.production? ? Billing::Constants::BILLING_SITE : Billing::UBX_CONFIG['unified_billing']['tenant_key']
      account.unified_billing_enabled? ? unified_billing_site : CHARGEBEE_SUBDOMAIN[Subscription::Currencies::Constants::ID_CURRENCY_MAPPING[account.subscription_from_cache.subscription_currency_id]]
    end

    def update_bundle_details
      SidekiqWorker.enqueue(Billing::UpdateBundleDetails, {}) if ubx_subscription_id && !resync_bundle_id
    end

    def soft_delete_instances
      return unless account.instance_management_enabled? && account.current_instance&.production? && account.cloned_instances.where.not(cloned_account_id: account.id).where.not(status: [InstanceManagement::ClonedInstance.statuses[:trashed], InstanceManagement::ClonedInstance.statuses[:soft_deleted], InstanceManagement::ClonedInstance.statuses[:detached]]).any?

      # Pass deleted_via to mark the reason for system-initiated deletions
      SidekiqWorker.enqueue(
        InstanceManagement::UpdateClonedInstances,
        {
          action: 'soft_delete',
          account_id: account.id,
          deleted_via: 'suspension'
        }
      )
    end

    def handle_sandbox_on_reactivate
      cloned_instances = account.cloned_instances.where.not(cloned_account_id: account.id)

      return unless account.instance_management_enabled? &&
                    account.current_instance&.production?

      # Only attempt restoration when there is at least one system soft-deleted sandbox
      has_system_soft_deleted_sandbox = cloned_instances
        .where(status: InstanceManagement::ClonedInstance.statuses[:soft_deleted])
        .where("JSON_EXTRACT(additional_data, '$.deleted_via') IS NOT NULL")
        .exists?

      return unless has_system_soft_deleted_sandbox

      return unless enterprise_plan?

      SidekiqWorker.enqueue(
        InstanceManagement::UpdateClonedInstances,
        {
          action: 'restore_deleted',
          account_id: account.id,
        }
      )
    end

  def update_devops_account
    payload = { status: DevopsPlatform::Public::Constants::ACCOUNT_STATUS[state.to_sym], plan: ::SubscriptionPlan::SUBSCRIPTION_PLAN_NAME_BY_ID[subscription_plan_id] }
    DevopsPlatform::Public::AccountService.update(payload)
  end
end
