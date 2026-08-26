# frozen_string_literal: true

# Use class Account; module Callbacks to ensure Account class exists
# This is safer than module Account::Callbacks for autoloading
class Account
  module Callbacks
    extend ActiveSupport::Concern

    included do 
    before_create :set_default_values, :set_shard_mapping
    before_create :enable_support_v2, if: :enable_support_v2_on_signup?
    before_create :create_freshid_v2_org, if: -> { freshid_org_v2_enabled? && !aloha_signup? }
    before_update :check_default_values, :update_users_time_zone, :backup_changes
    before_destroy :backup_changes, :make_shard_mapping_inactive
    before_destroy :destroy_org_acct_mapping, if: :destroy_org_acct_mapping?

    after_create :change_shard_status, :make_current
    after_create_for_account :mark_signup_in_progress, mode: :msp
    after_create :create_bundle_and_update_account
    after_create_for_account :seed_workspace_form, mode: :msp
    after_create :create_global_workspace, :populate_features, :enable_csp_strict_mode
    after_commit_for_account :seed_clients, unless: :skip_seed_populate?, mode: :msp, on: :create
    after_commit_for_account :enqueue_seed_data, unless: :skip_seed_populate?, mode: :itsm, on: :create # BG fixture seeding
    after_commit_for_account :clear_user_cache, :seed_fixtures, unless: :skip_seed_populate?, mode: :msp, on: :create
    after_commit :trigger_fixtures_callback, :trigger_feature_callbacks, :enable_portal_designer_for_main_portal, on: :create
    after_create :create_freshid_account, if: [:freshid_signup_allowed?, :freshid_enabled?], unless: [:org_create]
    after_create :create_org_mapping_and_enable_freshid_v2, if: :freshid_org_v2_enabled?
    after_create :sync_default_roles_to_fid, if: -> { er_rbac_platform_integration? && organisation.present? && !aloha_signup? }
    after_update :change_shard_mapping, :update_default_business_hours_time_zone, :update_google_domain
    before_update :update_global_pod_domain
    after_destroy :remove_global_shard_mapping, :remove_shard_mapping
    after_destroy :destroy_freshid_account, if: -> { freshid_integration_enabled? || freshid_v2_sso_migration? }

    after_commit :sync_freshid_account_id, if: :freshid_org_v2_enabled?, on: :update
    after_commit :enable_elastic_search, :onboard_aurora_service, :set_up_chatbot, on: :create
    after_commit :enqueue_background_jobs_for_sandbox, on: :create
    after_commit_for_account :enable_analytics, mode: :msp, on: :create
    after_commit :clear_api_limit_cache, :update_redis_display_id, on: :update

    after_commit :clear_cache, on: [:create, :update, :destroy]
    after_commit :disable_searchv2, :offboard_aurora_service, on: :destroy
    after_commit :update_account_details_in_freshid, on: :update, if: :update_freshid?
    after_commit :update_domain_to_service_bot_consumers, :update_domain_to_survey_serv, on: :update, if: :account_full_domain_modified?
    after_commit :update_account_details_in_oncall, on: :update, if: :account_full_domain_modified?
    after_commit :update_fs_devops, on: :update, if: :account_full_domain_modified?
    after_commit :update_account_details_in_ams, on: :update, if: :update_ams?
    after_commit :sync_account_in_feature_management_portal, on: %i[create destroy]
    after_rollback :destroy_freshid_account, on: :create, if: :destroy_freshid_account_on_rollback?
    after_rollback :destroy_org_acct_mapping, on: :create, if: :destroy_org_acct_mapping_on_rollback?
    after_rollback :disable_support_v2, on: :create, if: :enable_support_v2_on_signup?
    after_commit :handle_domain_change, on: :update
    after_commit :set_account_sign_up_params, :freddy_sync_bots, :set_copilot_license_key, on: :create
    after_commit :enqueue_workflow_service_seeder, on: :create, if: :alert_automator?
    after_commit :update_copilot_license, on: :create, if: :is_sandbox_account?
    after_commit :set_orchestration_trans, on: :create, if: :im_sandbox?
    after_commit :sync_flag_to_approval_service, on: :create
    after_commit :onboard_to_ai_agent_studio, on: :update, if: -> { allow_ai_agent_studio? && ai_agent_studio_fields_modified? }
    central_publishable central_target: :account, blueprint: ::AccountBlueprint, on: %i[create update]
    after_commit_for_account :mark_signup_complete, mode: :msp, on: :create
  end
  
  def set_freshid_account_id(f_id_account_id)
    update_column(:freshid_account_id, f_id_account_id)
    sync_freshid_account_id
  end

  def check_default_values

    dis_max_id = get_max_display_id
    if self.ticket_display_id.blank? or (self.ticket_display_id < dis_max_id)
       self.ticket_display_id = dis_max_id
    end
  end

  def seed_workspace_form
    Seeds::FixtureHandler.seed(:account, %w[workspace_form])
  end

  def create_global_workspace
    return if sandbox_account? || Thread.current[:account_clone]
    workspace = WorkspaceService::Manager.get_service.scoper.create(name: 'Global', account_id: Account.current.id, state: Workspace::WORKSPACE_STATE[:active],
      template_type: Workspace::TEMPLATE_TYPE[:global])
    workspace.make_current
  end

  # Creates default and MSP clients for MSP
  def seed_clients
    Seeds::FixtureHandler.seed(:account, %w[clients])
  end

  def update_redis_display_id
    if features_included?(:redis_display_id) && @all_changes.key?(:ticket_display_id) 
      key = Redis::RedisKeys.key(:ticket_display_id, self.id)
      display_id_increment = @all_changes[:ticket_display_id][1] - RedisDisplayId.get(key).to_i - 1
      success = newrelic_begin_rescue { RedisDisplayId.increment(key, display_id_increment) }
      newrelic_begin_rescue { RedisDisplayId.reset(key) } unless success
    end
  end

  def update_users_time_zone #Ideally this should be called in after_update
    if time_zone_changed? && !features.multi_timezone?
      all_users.update_all(:time_zone => time_zone)
    end
  end

  def enable_elastic_search
    SidekiqWorker.enqueue(Search::CreateAliasSidekiq, { account_id: self.id, sign_up: true, is_sandbox: self.sandbox_account? })
  end

  def populate_features
    # esm check, features will be seeded after primary workspace creation -> Account::SignupHelper#ws_signup.
    return if esm_cloud_type? || cloned_account? || sandbox_account? || Thread.current[:account_clone]
    seed_fs_features
  end

  def trigger_feature_callbacks
    return if current_account.sandbox_account? || Thread.current[:account_clone] || current_account.cloned_account?
    SidekiqWorker.enqueue(AccountSignup::FeatureCallbacksWorker, { account_id: id })
  end

  # Freshvisuals feature is not part of MSP(Core plan) and hence newly created accounts doesn't have
  # the corresponding mapping in analytics platform. Hence we need to sync account details to analytics manually.
  # TODO: Can be cleaned up after enabling freshvisual feature for MSP(Advanced plan)
  def enable_analytics
    sync_to_freshvisuals
  end

  def enqueue_background_jobs_for_sandbox
    setup_downstream_features if current_account.sandbox_account? || Thread.current[:account_clone] || current_account.cloned_account?
  end

  def collect_properties_v2(options = {})
    options[:meta] = fv_config_mode_flag_enabled? ? "enable_fv_mode_labels" : "disable_fv_mode_labels"
    params = super(options)
    # added for auditlog global filter in workspaces
    params[:central_properties][:workspace_filter] = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
    params[:accept] = should_hypertrail_consume?(params[:central_operation], params[:central_changes][:model_changes])
    params
  end
  def populate_main_portal_settings
    return if features_included?(:multiple_portals) || !mee_multiple_portals_erm?
    # Update this for only ITSM, Old MSP offerings
    main_portal.configs = {
      request_for_change: true,
      change_request_group_ids: current_account.account_additional_settings.additional_settings[:change_request_group_ids]
    }
    main_portal.save
  end

  protected
    def set_default_values
     self.time_zone = Time.zone.name if time_zone.nil? #by Shan temp.. to_s is kinda hack.
     self.helpdesk_name = name if helpdesk_name.nil?
     self.ssl_enabled = true
    end

    def backup_changes
      @old_object = Account.fetch_by_id(id)
      @all_changes = changes_to_save
      self.org_domain = organisation_domain
    end

  def mark_signup_in_progress
    BaseRedis.set_key_and_expiry( Itil::RedisKeys::SIGNUP_IN_PROGRESS % { account_id: id }, true,  600)
  end

  def mark_signup_complete
    BaseRedis.set_key( Itil::RedisKeys::SIGNUP_IN_PROGRESS % { account_id: id }, false)
    BaseRedis.set_key_and_expiry(SIGNUP_COMPLETED_AT % { account_id: id }, Time.now.utc.to_i, 600)
  end

  private

    def set_orchestration_trans
      metering_method(:orchestration, :update_trans_count, :total_transaction, 0 , -1)
      metering_method(:orchestration, :update_trans_count, :used_transaction_count, 0 , 0)
    end

    def sync_freshid_account_id
      OrgAccount.find_by(account_id: id)&.update_column(:freshid_account_id, freshid_account_id)
    end

    def enable_csp_strict_mode
      enable_csp if Account.current.csp_toggle?
    end

    def enable_support_v2_on_signup?
      !is_sandbox_account? && (Rails.env.production? || exists?(::Redis::RedisKeys::NEW_SIGNUP_SUPPORT_V2))
    end

    def create_shard_mapping
      if Fdadmin::ApiCalls.non_global_pods? && domain_mapping = DomainMapping.find_by(domain: full_domain)
        self.id = domain_mapping.account_id
        populate_google_domain(domain_mapping.shard) if google_account?
      else
        shard_name = self.sandbox_account? ? ShardMapping.sandbox_shard : ShardMapping.latest_shard
        shard_mapping = ShardMapping.new({:shard_name => shard_name,:status => ShardMapping::STATUS_CODE[:not_found],
                                               :pod_info => PodConfig['CURRENT_POD']})
        shard_mapping.domains.build({domain: full_domain})
        populate_google_domain(shard_mapping) if google_account? #remove this when the new google marketplace is stable.
        if AccountSignup::SignupHelper.account_id_from_redis?
          shard_mapping.id = ShardMapping.acc_id_from_redis
          shard_mapping.save_with_retry!
        else
          shard_mapping.save!
        end
        self.id = shard_mapping.id
      end
    end

    def set_shard_mapping
      begin
        create_shard_mapping
       rescue => e
        errors.add(:base, "Domain is not available!")
        throw(:abort)
      end
    end

    def update_global_pod_domain
      return unless Fdadmin::ApiCalls.non_global_pods? and full_domain_changed?

      request_parameters = {
        account_id: id,
        target_method: :change_domain_mapping_for_pod,
        old_domain: @old_object.full_domain,
        new_domain: full_domain
      }
      # async call to update global shard mapping if local signup is enabled
      GlobalSidekiqWorker.enqueue(PodShardMappingUpdate, request_parameters) and return if AccountSignup::SignupHelper.local_signup_enabled?

      response = Fdadmin::ApiCalls.connect_main_pod(request_parameters)
      raise ActiveRecord::Rollback, "Domain Already Taken" unless response && response["account_id"]
    end

    def populate_google_domain(shard_mapping)
      shard_mapping.build_google_domain({:domain => google_domain})
    end

    def change_shard_mapping
      return unless saved_change_to_full_domain?
      domain_mapping = DomainMapping.find_by(account_id: id, domain: @old_object.full_domain)
      domain_mapping.update_attribute(:domain, full_domain)
    end

    def update_google_domain
      if saved_change_to_google_domain? and google_domain.present?
        gd = GoogleDomain.find_by(account_id: id)
        if gd.nil?
          gd = GoogleDomain.new
          gd.account_id = id
          gd.domain = google_domain
          gd.save
        else
          gd.update_attribute(:domain, google_domain)
        end
      end
    end

    def change_shard_status
      shard_mapping = ShardMapping.find_by(account_id: id)
      shard_mapping.status = ShardMapping::STATUS_CODE[:ok]
      shard_mapping.save
    end

    def remove_shard_mapping
      shard_mapping = ShardMapping.find_by(account_id: id)
      shard_mapping.destroy
    end

    def remove_global_shard_mapping
      return unless Fdadmin::ApiCalls.non_global_pods?
      request_parameters = {account_id: id, target_method: :remove_shard_mapping_for_pod }
      GlobalSidekiqWorker.enqueue(PodDnsUpdate, request_parameters)
    end

    def make_shard_mapping_inactive
      shard_mapping = ShardMapping.find_by(account_id: id)
      shard_mapping.status = ShardMapping::STATUS_CODE[:not_found]
      shard_mapping.save
    end

    def update_default_business_hours_time_zone
      return if business_calendar.default.first.nil?
      return unless saved_change_to_time_zone?
      default_business_calender = business_calendar.default.first
      default_business_calender.time_zone = time_zone
      default_business_calender.save
    end

  def push_to_central_v2(params = collect_properties_v2)
    if transaction_include_any_action?([:destroy])
      params[:event_uuid] = self.event_uuid || self.generate_event_id
      GlobalSidekiqWorker.enqueue(FreshPipe,{
        params: params,
        version: 2
      })
    else
      super(params)
    end
  end

  def push_to_central_v2?
    @central_changes.present? || central_v2_operation.eql?(:destroy)
  end

  def check_model_changes?
    true
  end

  def disable_searchv2
    GlobalSidekiqWorker.enqueue(SearchV2::DisableSearch, { account_id: id })
  end

  def onboard_aurora_service
    SidekiqWorker.enqueue(Aurora::OnboardAuroraService, {})
  end

  def offboard_aurora_service
    GlobalSidekiqWorker.enqueue(Aurora::OffboardAuroraService, { account_id: id })
  end

  def account_name_modified?
    @all_changes.key?("name")
  end

  def destroy_org_acct_mapping
    OrgAccount.find_by(account_id: id)&.destroy
  end

  def account_full_domain_modified?
    @all_changes.key?("full_domain")
  end

  def ai_agent_studio_fields_modified?
    Account::AI_AGENT_STUDIO_FIELDS.any? { |field| @all_changes.key?(field) }
  end

  def update_domain_to_service_bot_consumers
    return unless Account.current.installed_app_data(:service_bot_slack)
    SidekiqWorker.enqueue(ServiceBot::PublishToConsumers, consumers: ['freshchannel'], channel_type: :slack)
  end

  def update_domain_to_survey_serv
    return unless Account.current.csat_survey_serv?
    SidekiqWorker.enqueue(Csat::TenantWorker, action: :account_domain_update)
  end

  # need to update alert management service?
  def update_ams?
    (account_full_domain_modified?) && Ams.account_config.present?
  end

  # update account_details in alert management service
  def update_account_details_in_ams
    Ams::AccountUpdater.enqueue
  end

  def update_account_details_in_oncall
    Ocs::Worker::UpdateAccount.enqueue
  end

  def update_fs_devops
    return unless features_included?(:devops_platform)
    DevopsPlatform::Public::AccountService.update({ product_domain: full_domain })
  end

  # Update fluffy, freshrelease and inline attachments for url change
  def handle_domain_change
    old_url, new_url = previous_changes["full_domain"]
    return if old_url == new_url
    SidekiqWorker.enqueue(RefreshInlineAttachments, { account_id: id, old_domain: old_url })
    SidekiqWorker.enqueue(UpdateFluffy, { account_id: id, action: "change_domain", old_domain: old_url, new_domain: new_url, granularity: "HOUR"})
    SidekiqWorker.enqueue(UpdateCitadel, { action: :update_account, domain: new_url })
    # notify freshrelease of the domain change
    dispatch_url_change(:domain_changed, 'domain_changed', new_url, old_url)
    # update domain change in workato platform
    SidekiqWorker.enqueue(Workato::AccountUpdater, {action: 'tenant_update', frame_origin: full_url, update_tenant_name: true}) if Account.current.features_included?(:connector_apps)
    # update account in intelligent assignment service
    begin
      IntelligentAssignment::Public::AccountService.execute(operation: 'update', payload: { domain_name: new_url }) if Account.current.route_iq_enabled?
    rescue => e
      IntelligentAssignment::Logger.log_error(exception: e, description: "Route-IQ data sync failed update account", current_account_id: id)
      raise e
    end
  end

  def set_account_sign_up_params
    return unless @signup_details
    key = Redis::RedisKeys.key(:account_sign_up_params, id)
    BaseRedis::SpamWatcher.set_key_and_expiry(key, @signup_details.to_json, 259200) # 3 days
  end

  def fv_config_mode_flag_enabled?
    NewFeature.greater_than?(:FV_config_mode_labels, id) || fv_mode_labels?
  end

  def trigger_fixtures_callback
    return if current_account.sandbox_account? || Thread.current[:account_clone] || current_account.cloned_account?
    SidekiqWorker.enqueue(AccountSignup::FixturesCallbackWorker, { account_id: id })
  end

  def should_seed_inline?
    Rails.env.development? || current_account.sandbox_account? || Rails.env.test? || Thread.current[:account_clone] || current_account.cloned_account?
  end

  def enqueue_seed_data
    if should_seed_inline?
      SeedFu::PopulateSeed.populate(Itil::FeatureConstants::FIXTURE_PATHS, signup_filter)
      populate_main_portal_settings
    else
      seed_params = { current_account_id: current_account.id, fixture_path: Itil::FeatureConstants::FIXTURE_PATHS, filter: signup_filter }
      seed_params[:workspace_id] = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
      GlobalSidekiqWorker.enqueue(PopulateSeedData, seed_params)
    end
  end

  def clear_user_cache
    User.current.clear_cache
  end

  def seed_fixtures
    if should_seed_inline?
      Seeds::FixtureHandler.seed_all(:account)
    else
      seed_params = { entity: :account, current_account_id: current_account.id }
      GlobalSidekiqWorker.enqueue(SeedFixtureWorker, seed_params)
    end
  end

  def update_copilot_license
    prod_used_licenses = BaseRedis.get_key(Itil::RedisKeys::USED_CO_PILOT_LICENSE_COUNT % { account_id: fetch_prod_account_id }).to_i
    BaseRedis.set_key(copilot_license_key, prod_used_licenses)
  end

  # todo - change this to support retries from within the worker, in case system_user isn't available even after 60 secs
  def enqueue_workflow_service_seeder
    WorkflowService::AccountCreator.enqueue
  end

  def set_copilot_license_key
    BaseRedis.set_key(copilot_license_key, -1) unless current_account.sandbox_account? || Thread.current[:account_clone] || current_account.cloned_account?
  end

  def sync_account_in_feature_management_portal
    if transaction_include_any_action?([:create])
      SidekiqWorker.enqueue(FeatureManagement::AccountSyncWorker, { action: :create })
    elsif transaction_include_any_action?([:destroy])
      FeatureManagement::AccountSyncWorker.global_enqueue({ account_id: id, action: :destroy })
    end
  end

  def sync_flag_to_approval_service
    return unless Erm.enable_for_new_signups?(:parallel_approvals, Account.current.mode)
    SidekiqWorker.enqueue(ApprovalsService::ApprovalFlagSyncWorker, {})
  end

  def should_hypertrail_consume?(action, model_changes)
      return false if action == :update && ( model_changes.blank? || model_changes.keys.any? { |key| [:ticket_display_id, :time_zone, :session_timeout, :ssl_enabled, :helpdesk_name].include?(key) } )
    true
  end

  def sync_default_roles_to_fid
    begin
      roles.each(&:create_freshid_role)
    rescue => e
      Rails.logger.error("Error occurred while syncing default roles to FID: Acc ID: #{id}, Msg: #{e.message}")
    end
  end
  end
end
