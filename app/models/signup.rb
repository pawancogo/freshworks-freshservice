# frozen_string_literal: true

class Signup < ActivePresenter::Base
  include WorkspaceHelper
  include AccountSignup::SignupHelper
  include AccountSignup::Constants
  include AccountSignup::FeaturesSetup

  # skip fixtures for esm/itsm signup and it will be seeded post workspace selection. example: (810_|812_|)
  SKIPPED_FIXTURES_ESM_SIGNUP = %w[001 001a_roles_esm 001b_roles_itsm]
  SIGNUP_VIA_ALOHA_REDIS_TTL = 1.day.to_i
  presents :account, :user

  before_validation :set_esm_cloud_type

  before_validation :build_primary_email, :build_portal, :build_roles, :build_admin,
                    :build_subscription, :build_account_configuration, :set_time_zone, :build_password_policy,
                    :build_account_additional_settings

  before_validation :create_global_shard

  attr_accessor :organisation_id, :join_token, :msp_acct, :org_name, :email_only_signup, :msp_freshid_signup, :org_domain, :skip_itim, :ws_signup_params, :esm_essentials_signup, :cloud_type_params, :signup_mode, :cloned_instance_id, :account_details, :account_lang, :ubx_pc_version, :custom_features, :temp_features, :source_account_id, :aloha_signup, :freshid_account_id, :freshid_bundle_id, :freshid_user_id
  before_save :skip_freshid_user_create, :set_freshid_v2_aloha_signup_params, if: -> { aloha_signup }
  before_save :set_freshid_v2_params_to_account, :set_custom_features
  after_save :entity_signup
  after_save :set_ubx_pc_version
  after_save :set_cloned_instance_status, if: -> { cloned_instance_id.present? }
  after_save :enable_freshid_msp_signup, if: :msp_freshid_signup?
  after_save :make_user_current, :set_feature_account_id
  after_save :populate_seed_data, if: -> { account_mode.eql?(AccountConstants::ITSM_ACCOUNT_MODE) }
  after_save :seed_fixtures, if: -> { account_mode.eql?(AccountConstants::FRESHSERVICE_FOR_MSP_ACCOUNT_MODE) }
  after_save :create_freshid_org_and_account, if: :create_freshid_org?
  after_save :enable_multi_account_feature, if: -> { allowed_to_add_multi_account_feature? && !account.cloned_account? }
  after_save :apply_itam_policy
  after_save :workspace_signup, if: -> { !esm_essentials_signup && account_mode.eql?(AccountConstants::ITSM_ACCOUNT_MODE) }
  after_save :esm_essentials_ws_signup, if: :esm_essentials_signup
  after_save :sync_global_workspace_mapping_to_freshid
  after_save :update_more_sso_configured_in_portal
  after_save :signup_addon_mappings, if: -> { Rails.env.development? }
  after_save :sync_default_admin_user_role_to_fid, if: -> { account.er_rbac_platform_integration? && !aloha_signup }
  after_save :set_signup_via_aloha_redis_key, if: -> { aloha_signup }

  def skip_freshid_user_create
    user.skip_freshid = true
    fid_user = Freshid::V2::Models::User.find_by_email(user.email, org_domain)
    Rails.logger.info("sync_signup_user_to_freshid #{fid_user.inspect}")
    if fid_user.present?
      user.sync_profile_from_freshid(fid_user)
      user.freshid_user_id = freshid_user_id
      Rails.logger.info("sync_signup_user_to_freshid #{user.inspect}")
    end
  end

  def locale=(language)
    @locale = (language.blank? ? I18n.default_locale : language).to_s
  end

  def time_zone=(utc_offset)
    utc_offset = utc_offset.blank? ? "Eastern Time (US & Canada)" : utc_offset.to_f
    t_z = ActiveSupport::TimeZone[utc_offset]
    @time_zone = t_z ? t_z.name : "Eastern Time (US & Canada)"
  end

  def metrics=(metrics_obj)
    account.conversion_metric_attributes = metrics_obj if metrics_obj
  end

  def sandbox_account=(value)
    account.sandbox_account = true
  end

  def prod_account_id=(value)
    account.prod_account_id = value
  end

  def create_freshid_org_and_account
    # FreshID v1
    make_user_current
    org_details = {organisation_id: organisation_id, join_token: join_token, msp_acct: msp_acct, org_name: org_name }
    raise OrgCreateError unless account.create_freshid_org_and_account(org_details)
  end

  def enable_freshid_msp_signup
    return if account.sandbox_account? || Thread.current[:account_clone]
    account.enable_freshid_phase3!
  end

  def create_freshid_v2_org_and_org_account_mapping
    raise OrgCreateError unless account.create_freshid_v2_org_and_org_account_mapping(@account_creator.organisation, @account_creator.account.id)
  end

  private

    def set_signup_via_aloha_redis_key
      key = Redis::RedisKeys::SIGNUP_VIA_ALOHA % { account_id: account.id }
      # This key will used in account level to identify aloha signup and will be cleared once BG FID sync is done
      BaseRedis.set_key_and_expiry(key, '1', SIGNUP_VIA_ALOHA_REDIS_TTL)
      complete_key = Redis::RedisKeys::SIGNUP_VIA_ALOHA_COMPLETE % { account_id: account.id }
      # This key will used in signup_complete and cleared after the first signup
      BaseRedis.set_key_and_expiry(complete_key, '1', SIGNUP_VIA_ALOHA_REDIS_TTL)
    end

    def set_esm_cloud_type
      ::Subscription::CloudTypes.set_current_as(:esm) if esm_essentials_signup
    end

    def set_custom_features
      return if custom_features.blank?
      RequestStore.store[:account_custom_features] = custom_features
    end

    def build_primary_email
      if account.msp?
        email_name = MailboxConstants::MSP_DEFAULT_MAILBOX_NAME
      else
        email_name = ::Subscription::CloudTypes.esm? ? essentials_template : "#{Workspace::TEMPLATE_TYPE_BY_ID[1]}"
      end
      populate_primary_email("#{email_name}@#{account.full_domain}")
      account.primary_email_config.workspace_id = account.msp? ? Workspace::GLOBAL_WORKSPACE_DISPLAY_ID : Workspace::PRIMARY_WORKSPACE_DISPLAY_ID
    end

    def essentials_template
      template_type = @cloud_type_params&.dig('template_type').to_s.downcase
      return MailboxConstants::ESM_DEFAULT_MAILBOX_NAME if %w[all_purpose blank_template].include?(template_type)
      return MailboxConstants::ESM_ACTIVATION_MAILBOX_NAME if template_type.blank?
      template_type
    end

    def build_portal
      account.build_main_portal(
        name: account.name,
        preferences: default_preferences,
        language: @locale,
        main_portal: true,
        account: account,
        skip_sync: true,
        configs: default_portal_configs
      )
    end

    def default_portal_configs
      multiple_portals_erm_for_signups? ? Portal::DEFAULT_ATTRIBUTES[:configs] : {}
    end
    def multiple_portals_erm_for_signups?
      Erm.enable_for_new_signups?('mee_multiple_portals_erm', account.mode, account_plan: signup_plan_name)
    end

    def get_scopes(privileges)
      scopes = {}
      Helpdesk::Roles::ALL_SCOPE_PERMISSION_MAP.each do |permission, scope_id|
        scopes[permission] = scope_id if privileges.include?(permission)
      end
      scopes
    end

    def build_roles
      # Thread.current[:new_gen_pm] is new gen pm related changes, will be removed once migration is done
      Thread.current[:new_gen_pm] = account_freshid_version.eql?("V2") || account.freshid_v2_signup_allowed?
      default_roles = Helpdesk::Roles::GENERIC_SIGNUP_ROLES if ::Subscription::CloudTypes.esm?
      default_roles ||=  Helpdesk::Roles::ESM_CORE_ROLES
      default_roles.each do |role|
        account.roles.build(
          name: role[0],
          default: true,
          # If :view_itil_advanced_reports permission is available in existing role,
          # then give full access for analytics
          privilege_list: role[1],
          description: role[2],
          role_type: (role[4] || Role::ROLE_TYPES[:admin_and_data]),
          modules_scope: get_scopes(role[1]),
          api_name: Role.api_name_formator(role[0]) )
      end
      ensure
        # Thread.current[:synergy_signup] is new gen pm related changes, will be removed once migration is done
        Thread.current[:new_gen_pm] = nil
    end

    def build_admin
      user_role = UserRole.new(scope: 0, group_id: nil)
      user_role.role = account.roles.first
      user_role.workspace_id = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
      user.association(:user_roles).add_to_target(user_role)
      build_global_agent_role if account.msp?
      user.active = true
      user.account = account
      user.time_format = account.time_format
      user.helpdesk_agent = true
      user.build_agent()
      user.agent.account = account
      user.build_primary_email({ email: user.email, primary_role: true, verified: false }) # user_email key sets after creation of account
      user.primary_email.account = account
      # account#language is delegated to main_portal_from_cache which will get set to nil if accessed from here.
      user.language = account.main_portal.language
      Users::WorkloadConfigUtility.assign_default_load_configs_with_account(user: user, account: account)
    end

    # For MSP account, agent role needs to be granted in global WS
    # Since account wont be created yet, we wont be able to use callbacks with the account mode
    def build_global_agent_role
      user_role = UserRole.new(scope: 0, group_id: nil)
      user_role.role = account.roles.detect { |r| r.name == Itil::RolesConstants::IT_SUPERVISOR_ROLE_NAME }
      user_role.workspace_id = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
      user.association(:user_roles).add_to_target(user_role)
    end

    def build_subscription
      # temp subscription plan for esm accounts.
      subscription_plan_id = account_mode.eql?(AccountConstants::FRESHSERVICE_FOR_MSP_ACCOUNT_MODE) ? SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:core] : itsm_default_plan

      account.plan = SubscriptionPlan.from_cache.find { |p| p.id == subscription_plan_id }
    end

  def itsm_default_plan
    return SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:businessteampro] if cloud_type_params&.dig('name')&.upcase == Subscription::CLOUD_TYPES[:esm]
    SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:enterprise]
  end

  def signup_plan_name
    return :core  if account_mode.eql?(AccountConstants::FRESHSERVICE_FOR_MSP_ACCOUNT_MODE)
    return :businessteampro if cloud_type_params&.dig('name')&.upcase == Subscription::CLOUD_TYPES[:esm]
    :enterprise
  end

    def build_account_configuration
      account.build_account_configuration(admin_contact_info)
    end

    def set_time_zone
      account.time_zone = @time_zone
    end

    def build_password_policy
      return if account.sandbox_account? || Thread.current[:account_clone]
      account.build_default_password_policy(PasswordPolicy::USER_TYPE[:agent]) unless account.freshid_integration_signup_allowed?
      account.build_default_password_policy(PasswordPolicy::USER_TYPE[:contact]) unless account.freshid_v2_signup_allowed?
   end

    def default_preferences
      HashWithIndifferentAccess.new(
        {
         bg_color: "#ebeef0",
         header_color: "#ffffff",
         tab_color: "#12344D",
         modern_tab_color: "#2362D9",
         apply_dew_color: true
        }
      )
    end

    def admin_contact_info
      {
        contact_info: {
          first_name: user.first_name,
          last_name: user.last_name,
          email: user.email,
          phone: user.phone
        },

        billing_emails: { invoice_emails: [ user.email ] }
      }
    end

    def make_user_current
      User.current = user
    end

    def set_feature_account_id
      NewFeature.set_id(:new_survey, account.id)
      NewFeature.set_id(:restrict_public_url, account.id)
      NewFeature.set_id(:problem_activities, account.id)
      NewFeature.set_id(:disable_user_pass_api_auth, account.id) if memoized_redis_keys[Redis::RedisKeys::DISABLE_USER_PASS_API_AUTH]
      NewFeature.set_id(:restrict_update_for_verified, account.id)
      NewFeature.set_id(:service_catalog_seed_v2, account.id) if memoized_redis_keys[Redis::RedisKeys::NEW_SIGNUP_SERVICE_CATALOG_SEED_V2]
    end

    def populate_seed_data
      account.make_current
      return if skip_seed_populate?
      ENV["FIXTURE_PATH"] = nil
      SeedFu::PopulateSeed.populate(nil, ws_filter)
    end

    def seed_fixtures
      return if skip_seed_populate?
      # Common behaviour
      Seeds::FixtureHandler.seed(:account, %w[system_user ticket_sla_policy ticket_fields ticket_statuses])
      # Mode specific behaviour
      Seeds::FixtureHandler.seed(:account, %w[contact_fields map_global_fields priority_matrix])
    end

    def build_account_additional_settings
      Rails.logger.info("Building account additional settings for account: #{account.cloned_account?} :: #{account.sandbox_account?} :: #{Thread.current[:account_clone]} :: #{account.detached_clone_account?}")
      return if account.sandbox_account? || Thread.current[:account_clone]
      cloned_account = account.cloned_account?
      detached_clone_account = account.detached_clone_account?
      account_additional_settings = {
        email_cmds_delimeter: '@Simonsays',
        ticket_id_delimiter: "#",
        flags: {}
      }
      account_additional_settings[:additional_settings] ||= {}
      account_additional_settings[:additional_settings][:cloned_account] = true if cloned_account
      account_additional_settings[:additional_settings][:detached_clone_account] = true if detached_clone_account
      account_additional_settings[:additional_settings][:im_apiname_repopulation] = 'completed' unless cloned_account
      account_additional_settings[:additional_settings][:email_only_signup] = true if email_only_signup
      account.build_account_additional_settings(account_additional_settings)
      additional_flags = []
      additional_flags.push("custom_mailbox_enhancements", "invite_agents_v2")
      additional_flags.push('questionnaire_setup_mandatory') if questionnaire_setup_mandatory_redis_enabled?
      additional_flags.push('er_rbac_platform_integration') if rbac_platform_integration_redis_enabled?
      additional_flags.push(*temp_features) if temp_features.present?
      BaseRedis.set_key(account.copilot_license_key, -1)
      account.append_flags(additional_flags) and return if cloned_account
      additional_flags.push("freshid_phase3") if msp_freshid_signup?
      additional_flags.push(*%w[na_region_signup personalized_onboarding])
      additional_flags.push("api_v1_restricted") if api_v1_restricted_erm_enabled_for_new_signup?
      additional_flags.push('native_discovery_cloud_recon_v2', 'itam_hide_assets_report')
      additional_flags.push('itam_dynamic_dropdown')
      additional_flags.push('esm_ws_email_collab_v1') unless WorkspaceStrategies::Helpers::AccountSignup.fetch('msp_account?', account_mode: account.mode)
      additional_flags.push('ams_product_group_sync')
      FLAGS_BY_REDIS_KEY.each { |key, value| additional_flags.push(key) if memoized_redis_keys[value] }
      # Check ERM temporary flags and enable them
      Erm.config.temporary_features.each do |temp_flag, feature_template|
        # temporary - to be removed after alert automator is enabled for all
        next if (feature_template['owners'] & %i[freshservice alert_management status_page approvals_service]).blank?
        additional_flags.push(temp_flag) if Erm.enable_for_new_signups?(temp_flag, account.mode, false, account_plan: signup_plan_name)
      end
      account.append_flags(additional_flags)
    end

    def support_email
      "helpdesk@#{account.full_domain}"
    end

    # * * * POD Operation Methods Begin * * *
    def create_global_shard
      return unless Fdadmin::ApiCalls.non_global_pods? && account.valid?

      shard_record = construct_shard_parameters

      # If local signup is enabled and cloudflare record creation fails
      # due to any reason (other than domain already exists),
      # then connect to global pod via api.
      unless AccountSignup::SignupHelper.local_signup_enabled? && RequestStore.store[:clouflare_record_created]
        begin
          shard_record[:shard][:account_id] = ShardMapping.acc_id_from_redis if AccountSignup::SignupHelper.account_id_from_redis?
          global_pod_response = Fdadmin::ApiCalls.connect_main_pod(shard_record)

          acc_id = global_pod_response&.dig("account_id")

          if acc_id
            create_nonglobal_shard(acc_id, shard_record[:shard])
          else
            account.errors.add(:Sorry, message: 'Domain is not available!')
            throw(:abort)
          end
        rescue
          account.errors.add(:Sorry, message: 'Unable to create your domain, Please contact support or try again later')
          throw(:abort)
        end
      else
        shard_record[:shard][:account_id] = create_nonglobal_shard(ShardMapping.acc_id_from_redis, shard_record[:shard])
        GlobalSidekiqWorker.enqueue(PodShardMappingUpdate, shard_record)
      end
    end

    def construct_shard_parameters
      return {
        domain: account.full_domain,
        target_method: :set_shard_mapping_for_pods,
        shard: build_shard
        }
    end

    def build_shard
      shard_name = account.sandbox_account? ? ShardMapping.sandbox_shard : ShardMapping.latest_shard
      {
        shard_name: shard_name,
        status: ShardMapping::STATUS_CODE[:ok],
        pod_info: PodConfig['CURRENT_POD'],
        region: PodConfig['CURRENT_REGION']
      }
    end

    def create_nonglobal_shard(shard_mapping_id, shard_record)
      shard_mapping = ShardMapping.new(shard_record.merge(status: 404))
      shard_mapping.domains.build({domain: account.full_domain})
      shard_mapping.id = shard_mapping_id
      AccountSignup::SignupHelper.local_signup_enabled? ? shard_mapping.save_with_retry! : shard_mapping.save!
      shard_mapping.id
    end
    # * * * POD Operation Methods Ends * * *

    def create_freshid_org?
      account.org_create && !freshid_v2_signup?
    end

    def set_freshid_v2_params_to_account
      account.org_domain = org_domain
      account.set_freshid_v2_signup_params(user, join_token)
    end

    def set_freshid_v2_aloha_signup_params
      account.freshid_account_id = freshid_account_id
      account.freshid_bundle_id = freshid_bundle_id
      account.set_freshid_v2_aloha_signup_params(organisation_id, org_name, org_domain, freshid_account_id)
    end

    def set_ubx_pc_version
      account.subscription.ubx_pc_version = ubx_pc_version
    end

    def freshid_v2_signup?
      account.freshid_org_v2_enabled?
    end

    def msp_freshid_signup?
      account.freshid_v2_signup_allowed? && (memoized_redis_keys[Redis::RedisKeys::MSP_FRESHID_V2_SIGNUP_ENABLED] || memoized_redis_keys[Redis::RedisKeys::MULTI_ACC_MSP_FRESHID_V2_SIGNUP_ENABLED])
    end

    def multi_account_msp_v2_signup?
      account.freshid_org_v2_enabled? && (account.multi_account_msp_signup? || account.org_accounts_has_multi_account_msp_enabled?(account.organisation.domain))
    end

    def enable_multi_account_feature
      account.add_feature(:multi_account_msp)
      account.block_org_transfer(account.organisation_domain)
    end

    def itim_signup?
      account.itam_powered_from_device42?
    end

    def allowed_to_add_multi_account_feature?
      !esm_essentials_signup && multi_account_msp_v2_signup?
    end

    def apply_itam_policy
      Rails.logger.info("apply_itam_policy status: #{itim_enabled?}")
      if itim_enabled?
        Rails.logger.info("apply_itam_policy response: #{account.cloned_account? || account.sandbox_account? || Thread.current[:account_clone]}")
        enable_itim_features unless account.cloned_account? || account.sandbox_account? || Thread.current[:account_clone]
        #Since D42 API is using the user details for generating the AUTH Key this delay is required.
        # Should be removed once D42 changes the service API accordingly
        SidekiqWorker.enqueue_in(2.seconds, Device42::AccountCreateWorker, { account_id: account.id, current_user_id: User.current.id, source_account_id: source_account_id, sandbox_account: (account.cloned_account? || account.sandbox_account? || Thread.current[:account_clone]) })
      else
        #Clearing the itam_powered_from_device42 ERM flag when we do signup with native itam
        disable_itim_flag if itim_signup?
        #Adding the native itam features since its removed from the ITSM plan features
        # Since ITAM is applicable only for Ent plans checking this.
        # Needs to be removed and move to ERM flag,
        pouplate_native_itam_features if signup_plan_name == :enterprise
      end
    end

    def itim_enabled?
      itim_signup? && !skip_itim && !blocked_itim_in_mamsp?
    end

    def pouplate_native_itam_features
      return if account.cloned_account? || account.sandbox_account? || Thread.current[:account_clone]
      account.seed_itam_features
    end

    def blocked_itim_in_mamsp?
      #Exceptional Case: In MaMSP, if all accounts in the org are in D42 then new signup also created with D42 else it should be in old ITAM.
      return false unless account.organisation
      allowed_to_add_multi_account_feature? && !account.itim_enabled_for_all_org_multi_account_msp?(account.organisation.domain)
    end

    def disable_itim_flag
      account.clear_itam_powered_from_device42!
      #TODO: Remove this clear cache and reset the memoized instance value FR id: FS-359197
      account.clear_account_additional_settings_from_cache
    end

    #This should be part of seed_fs_features, Since we have exception cases adding as separate action.
    # Once all accounts are migrated to D42, this should be removed
    def enable_itim_features
      #Extend the selectable features in this method, if we are releasing new features as part of ERM before migration
      account.seed_itim_features(:it_infra_mgmt_enterprise)
    end

    def workflow_orchestration_enabled?
      account.workflow_orchestration?
    end

    def workspace_signup
      return if account.cloned_account? || account.sandbox_account? || Thread.current[:account_clone]
      ws_signup_params.symbolize_keys!
      esm_msp_signup = ws_signup_params[:msp] || account.msp_website_signup?
      ws_signup(esm_msp_signup, ws_signup_params[:template_type])
    end

    # TODO: [FS-376018] - Move this handling to account callbacks
    def entity_signup
      return if account.cloned_account? || account.sandbox_account? || Thread.current[:account_clone] ||
                account_mode.eql?(AccountConstants::FRESHSERVICE_FOR_MSP_ACCOUNT_MODE)

      single_entity_mode!
      seed_entity_form
      reset_entity_display_id
      create_global_entity
      create_primary_entity
    end

    def single_entity_mode!
      account.update_account_additional_settings_entity_mode(true)
    end

    def seed_entity_form
      Seeds::FixtureHandler.seed(:account, ['entity_form'])
    end

    def reset_entity_display_id
      # Test: Redis survives db:bootstrap schema loads; clear stale counter so Global (1) and Primary (2) entities seed correctly.
      # Skip if entities already exist so a re-save does not wipe the counter and risk reusing display_id 1 for a later entity.
      return unless Rails.env.test?
      return if account.entities.exists?

      BaseRedis.remove_key(Redis::RedisKeys.key(:entity_display_id, account.id))
    end

    def create_global_entity
      account.entities.find_or_create_by!(name: 'Global Entity', account_id: account.id) do |entity|
        entity.status = Entity::Constants::STATUSES[:active]
        entity.created_by = user.id
      end
    end

    def create_primary_entity
      account.entities.find_or_create_by!(name: account.name, account_id: account.id) do |entity|
        entity.status = Entity::Constants::STATUSES[:active]
        entity.primary = true
        entity.created_by = user.id
      end
    end

    def esm_essentials_ws_signup
      return if account.cloned_account? || account.sandbox_account? || Thread.current[:account_clone]
      cloud_type_params.symbolize_keys!

      AccountSignup::Executor.new(params: {cloud_type: cloud_type_params, ma_msp: multi_account_msp_v2_signup?, signup_mode: signup_mode}).execute
    end

    def sync_global_workspace_mapping_to_freshid
      WorkspacePrivilege.sync_workspace_mappings_for_user(user)
    end

    def populate_primary_email(email_name = support_email)
      account.build_primary_email_config(
        to_email: email_name,
        reply_email: email_name,
        name: account.name,
        primary_role: true,
        active: true,
        workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID
      )
    end

    def api_v1_restricted_erm_enabled_for_new_signup?
      Erm.enable_for_new_signups?("api_v1_deprecated_wf_feature", account.mode, account_plan: signup_plan_name) || Erm.enable_for_new_signups?("api_v1_deprecated_pc_feature", account.mode, account_plan: signup_plan_name)
    end

    def set_cloned_instance_status
      cloned_instance = InstanceManagement::ClonedInstance.find(cloned_instance_id)
      cloned_instance.cloned_account_id = account.id
      cloned_instance.status = :created
      cloned_instance.save!
    end

    def update_more_sso_configured_in_portal
      account.main_portal.check_and_update_more_sso_configured unless aloha_signup
    end

    def signup_addon_mappings
      Subscription::Addon.where(name: SIGNUP_ADDONS).find_each do |addon|
        addon_mapping = Subscription::AddonMapping.new({ subscription_addon_id: addon.id, quantity: 10, account_id: account.id, subscription_id: account.subscription.id })
        addon_mapping.save!
        addon.features.each do |feature_name|
          begin
            account.features.send(feature_name.to_sym).create
          rescue => e
            Rails.logger.error("Exception in addon feature create: #{feature_name} #{addon.name} #{e}")
          end
        end
      end
      account.clear_addons_from_cache
      account.clear_account_features_cache
    end

  def country
    account.conversion_metric&.session_json.dig(:simpleGeoLocation, :countryName) if account.conversion_metric&.session_json.is_a?(Hash)
  end

  # This method sync the default admin user roles mapping to Freshid.
  def sync_default_admin_user_role_to_fid
    begin
      user.user_roles.each(&:create_freshid_user_role_mapping)
    rescue => e
      Rails.logger.error("Error occurred while syncing default admin user role to FID, Acc ID: #{account.id}, Msg: #{e.message}")
    end
  end
end
