# frozen_string_literal: true

module AccountSignup
  module SignupHelper
    def self.local_signup_enabled?
      RequestStore.store[:local_signup_enabled] ||= BaseRedis.key_exists?(Redis::RedisKeys::LOCAL_SIGNUP_ENABLED)
    end

    def self.account_id_from_redis?
      RequestStore.store[:account_id_from_redis] ||= BaseRedis.key_exists?(Redis::RedisKeys::ACCOUNT_ID_FROM_REDIS)
    end

    private

    def skip_seed_populate?
      current_account.sandbox_account? || Thread.current[:account_clone]
    end

    def ws_filter
      Itil::FeatureConstants::ALL_FIXTURES.reject do |f|
        f =~ /^#{Workspace::WORKSPACE_SKIP_LIST.join('_|')}_/
      end
    end

    def signup_filter
      filter = (non_asset_plan_filter | ws_filter)
      filter.reject! { |f| essential_plan_filter(f) } if esm_cloud_type?
      filter
    end

    def non_asset_plan_filter
      return [] if ::Subscription::CloudTypes.esm? || !current_account.subscription.non_asset_plan?
      Itil::FeatureConstants::FS_FIXTURES.reject do |f|
        f =~ /^#{(Itil::FeatureConstants::ASSETS_FIXTURE + Itil::FeatureConstants::SAMPLE_FIXTURE).join('_|')}_/
      end
    end

    def essential_plan_filter(filter)
      filter =~ /^#{::Signup::SKIPPED_FIXTURES_ESM_SIGNUP.join('|')}_/
    end

    def memoized_redis_keys
      @memoized_redis_keys ||= Hash[AccountSignup::Constants::REDIS_KEYS.zip(BaseRedis.connection.pipelined do |client|
        AccountSignup::Constants::REDIS_KEYS.each { |key| client.get(key) }
      end)]
    end

    def na_signup?
      @na_signup ||= country && country_exists_in_region?(country, 'SUPPORTED_REGIONS') # This will be removed once Personalization and Empty States is enabled in all regions.
    end

    def questionnaire_setup_mandatory_redis_enabled?
      BaseRedis.key_exists?(Redis::RedisKeys::ENABLE_QUESTIONNAIRE_SETUP_MANDATORY)
    end

    def rbac_platform_integration_redis_enabled?
      BaseRedis.key_exists?(Redis::RedisKeys::NEW_SIGNUP_RBAC_PLATFORM_INTEGRATION)
    end

    def country_exists_in_region?(country, region)
      countries = REGION_COUNTRY_MAPPING_CONFIG[region]
      return false unless countries # Return false if region doesn't exist
      countries.include?(country)
    end

    def ws_bg_fixtures_filter
      fixtures = empty_states_filter
      fixtures = fixtures - Workspace::FIRST_IT_WS_FIXTURES if Account.current.esm_cloud_type?
      fixtures
    end

    def empty_states_filter
      return Workspace::WORKSPACE_FIXTURES - Workspace::EMPTY_STATES_FIXTURES if empty_states_criteria_met?
      Workspace::WORKSPACE_FIXTURES
    end

    def empty_states_criteria_met?
      current_account.na_region_signup? && current_account.subscription_from_cache.trial? && current_account.workspaces.single_workspace_mode && Workspace.current.try(:default_workspace?)
    end

    def current_account
      Account.current
    end
  end
end
