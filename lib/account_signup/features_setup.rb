# frozen_string_literal: true
module AccountSignup
  module FeaturesSetup
    include AccountSignup::Constants

    def seed_fs_features
      seed_features_for(features_list)
    end

    def seed_itam_features
      seed_features_for(Account::ITAM_SELECTABLE_FEATURES.keys)
    end

    def setup_downstream_features
      return if Rails.env.test?
      set_up_collaboration
      sync_to_freshvisuals
    end

    def set_up_chatbot
      # Rts::AccountCreator is responsible for rts socket creation which helps in agent collision
      SidekiqWorker.enqueue(RtsAccountCreator, account_id: id)
    end

    def set_up_collaboration
      SidekiqWorker.enqueue(CollabPreEnableWorker, { account_id: id }) unless PodConfig['CURRENT_POD'] == 'podapsouth1'
    end

    def sync_to_freshvisuals
      SidekiqWorker.enqueue_at(10.seconds.from_now, Reports::FreshvisualConfigWorker, { account_id: id, new_account: true })
    end

    #This should be part of seed_fs_features, Since we have exception cases adding as separate action.
    # Once all accounts are migrated to D42, this should be removed
    def seed_itim_features(itim_plan)
      # We are include_plan_name as false, since dependency validation check failing on ITIM plan name inclusion, this wont happen when moved to seed_fs_features
      seed_features_for(plan_features_list(itim_plan, include_plan_name: false))
    end

    private

    def seed_features_for(features_list)
      Features::Feature.import! FEATURES_TABLE_COLUMNS, construct_signup_features_list(features_list), validate: false, on_duplicate_key_update: [:type]
      clear_account_features_cache
      # an explicit reload is required as we are skipping reload in gem during signup. If reload is not there, then in the same request if recently added feature is accessed, it will return false
      features.reload
    end

    # we need to construct rows to insert into features table like [type, account_id].
    # Feature names should be capitalized and 'Feature' should be added (ex: itil_modules -> ItilModulesFeature)
    def construct_signup_features_list(features_list)
      features_list.uniq.map { |feature| [Features::Feature.sym_to_name(feature), id] }
    end

    def features_list
      f_list = plan_features_list(subscription_from_cache.subscription_plan.canon_name)
      f_list.concat(WorkspaceStrategies::Helpers::AccountSignup.fetch('selectable_features_list'))
      f_list.reject! { |f_name| signup_not_supported_features.include?(f_name) }
      WorkspaceStrategies::Helpers::AccountSignup.fetch('features_with_constraints', f_list: f_list, msp_website_signup: msp_website_signup?, freshid_org_v2_enabled: freshid_org_v2_enabled?)
      add_custom_features(f_list)
      f_list
    end

    def add_custom_features(f_list)
      RequestStore.store[:account_custom_features].each do |feature|
        feature_sym = feature.to_sym
        f_list << feature_sym if Account::SELECTABLE_FEATURES[feature_sym] == false
      end
    end

    def signup_not_supported_features
      @signup_not_supported_features ||= begin
                                          f_list = TRIAL_NOT_SUPPORTED_FEATURES.dup
                                          f_list.concat(pod_not_supported_features)
                                          f_list.concat(deletable_features_list)
                                        end
    end

    def pod_not_supported_features
      POD_NOT_SUPPORTED_FEATURES[PodConfig['CURRENT_POD'].to_sym] || []
    end

    def deletable_features_list
      deletable_list = []
      deletable_list << :secret_groups unless WorkspaceStrategies::Helpers::AccountSignup.fetch('secret_groups_feature_supported', secret_groups_enabled: secret_groups_feature_enabled?)
      deletable_list << :collaboration if deprecated_team_huddle?
      deletable_list << :employee_onboarding
      deletable_list << :custom_domain << :custom_ssl if can_remove_custom_domain?
      deletable_list
    end

    def plan_features_list(s_plan, feature_list = [], include_plan_name: true)
      p_features = Account::PLANS_AND_FEATURES[s_plan]
      Rails.logger.info("plan_features_list for plan #{s_plan}")
      return feature_list if p_features.blank?
      feature_list.push(*p_features[:features].select { |f_name| supported_feature?(f_name) })
      feature_list << s_plan if include_plan_name
      p_features[:inherits].each { |p_name| plan_features_list(p_name, feature_list, include_plan_name: include_plan_name) } unless p_features[:inherits].nil?
      feature_list
    end

    def supported_feature?(f_name)
      Erm.enable_for_new_signups?(f_name, mode, true) && features.available?(f_name)
    end

    def secret_groups_feature_enabled?
      return true if Thread.current[:sandbox_creation] && ActiveRecord::Base.current_shard_selection.shard.to_s == 'sandbox_shard' && account_additional_settings.blank?
      (restricted_groups_for_secondary_workspaces? || msp_enabled? || multi_account_msp_enabled? || cloned_account?)
    end
  end
end
