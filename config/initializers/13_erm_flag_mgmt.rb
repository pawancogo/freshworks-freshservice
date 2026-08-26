# frozen_string_literal: true

# ERM Configuration initialize
Rails.application.reloader.to_prepare do
Erm.config = {
  store: $redis_others,
  # Migration file paths
  migration_file_paths: ["#{Rails.root}/lib/erm/migrate/*"]
}

# extending the erm enablement for new signups to control enabling flags depending on account type
# when checking if the flag/feature is enabled for a new signup,
# it will now check the account type defined in erm.yml and config/erm/**.yml against the flag/feature
module Freshservice
  module ErmExtensionForAccountType
    def enable_for_new_signups?(feature_name, account_mode, default = false, account_plan: nil)
      account_plan = resolve_account_plan(feature_name, account_plan)
      super && check_account_type?(feature_name, account_mode) && check_account_plan(feature_name, account_plan)
    end

    def resolve_account_plan(feature_name, account_plan)
      return nil if MemoizeUntil.hour(:plan_based_erm_disabled) { !$redis_others.get('plan_based_erm_enabled').to_s.to_bool }
      return account_plan if account_plan.present?

      fallback = Account.current&.subscription_from_cache&.plan_canon_name
      Rails.logger.info("Account plan not passed for flag #{feature_name} nor current account plan is set. caller: #{caller(1, 3).join("\n")}. ") if fallback.blank?
      fallback
    end

    # enable_for_new_signups? is called for non-erm featuresa as well
    # requiring mil safety checks
    # check if the account type is valid for the flag/feature
    # account_mode is the mode of the account (itsm, msp)
    # returns true if the account type from erm.yml is all or the account type matches the account mode passed
    def check_account_type?(feature_name, account_mode)
      account_type = Erm.config.features.dig(feature_name, 'account_type')&.to_s
      return true if account_type.blank?

      account_type.eql?('all') || account_type.eql?(account_mode)
    end

    def check_account_plan(feature_name, account_plan)
      return true if MemoizeUntil.hour(:plan_based_erm_disabled) { !$redis_others.get('plan_based_erm_enabled').to_s.to_bool }

      available_for = Erm.config.features.dig(feature_name, 'available_for')
      # If not configured or no plan context is provided, do not restrict
      return true if available_for.blank? || account_plan.blank?
      available_for_plans = Array(available_for).compact.map(&:to_s)
      available_for_plans.include?(account_plan.to_s)
    end
  end

  module ErmValidationForAccountType
    def validate_feature(feature_name)
      super
      validate_account_type(feature_name)
    end

    # validating plans args
    # to ensure that we don't mix msp and itsm plans in the same request
    # would impact analytics enablement as we expect all features to be valid before enabling
    def eval_args(args)
      super
      return if args[:plans].blank?

      itsm_plans = false
      msp_plans = false
      args[:plans].each do |plan|
        plan_id = SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[plan]
        raise Erm::Errors::ValidationError, 'Invalid plan name' if plan_id.blank?

        if plan_id.in?(SubscriptionPlan::MSP_PLAN_IDS)
          msp_plans = true
        elsif plan_id.in?(SubscriptionPlan::ITSM_PLAN_IDS)
          itsm_plans = true
        end
      end
      raise Erm::Errors::ValidationError, 'Run separate enable/disable for msp & itsm plans' if itsm_plans && msp_plans
    end

    private

    def validate_account_type(feature_name)
      account_type = Erm.config.features[feature_name]['account_type'].to_s
      return true if account_type.eql?('all')
      return true if Account.modes.key?(account_type)

      raise Erm::Errors::ValidationError, "Invalid account type for flag: #{feature_name}"
    end
  end
end
Erm.singleton_class.prepend(Freshservice::ErmExtensionForAccountType)
Erm::Base.prepend(Freshservice::ErmValidationForAccountType)

module Erm
  module Freshservice
    class PermanentFeature < Erm::FeatureTemplate
      # Overridden
      def feature_defined?
        tenant.features.respond_to?(feature_name)
      end

      # Overridden
      # checking in enabled? to avoid running premigrations
      def enabled?
        raise_error "Invalid account type for #{feature_name} for account #{tenant.id} of type #{tenant.mode}" unless Erm.check_account_type?(feature_name, tenant.mode)
        raise_error "Invalid account plan for #{feature_name} for account #{tenant.id} of cloud_type #{tenant.cloud_type}" unless Erm.check_account_plan(feature_name, tenant&.subscription_from_cache&.plan_canon_name)
        tenant.features_included?(feature_name.to_sym)
      end

      # Overridden
      def enable!
        tenant.features.public_send(feature_name).create
      end

      # Overridden
      def disable!
        tenant.features.public_send(feature_name).destroy
      end
    end

    class TemporaryFeature < Erm::FeatureTemplate
      # Overridden
      def feature_defined?
        AccountAdditionalSettings::Flags::FLAGS.include?(feature_name.to_s)
      end

      # Overridden
      # checking in enabled? to avoid running premigrations
      def enabled?
        raise_error "Invalid account type for #{feature_name} for account #{tenant.id} of type #{tenant.mode}" unless Erm.check_account_type?(feature_name, tenant.mode)
        raise_error "Invalid account plan for #{feature_name} for account #{tenant.id} of cloud_type #{tenant.cloud_type}" unless Erm.check_account_plan(feature_name, tenant&.subscription_from_cache&.plan_canon_name)
        tenant.public_send("#{feature_name}?")
      end

      # Overridden
      def enable!
        tenant.public_send("enable_#{feature_name}!")
      end

      # Overridden
      def disable!
        tenant.public_send("clear_#{feature_name}!")
      end
    end

    class TenantIterator < Erm::TenantIterator
      PLAN_ID_BY_NAME = SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN.deep_dup
      private_constant :PLAN_ID_BY_NAME

      class << self

        # Handling DomainNotReady exception
        def load_account_by_id(args, &block)
          super(args, &block)
        rescue DomainNotReady, ActiveRecord::RecordNotFound => e
          Rails.logger.warn "Account##{args[:account_id]} -> #{e.message}"
        end

        # Overridden - local scoper for Plan based Tenant loading
        def get_local_scoper(l_scoper, plan_names)
          plan_ids = plan_names.each_with_object([]) { |name, arr| arr << PLAN_ID_BY_NAME[name.downcase.to_sym] }.flatten
          raise 'Plan names should be valid' if plan_ids.blank?
          l_scoper.joins(:subscription).where('subscriptions.subscription_plan_id IN (?)', plan_ids)
        end

        # Overridden
        def run_for_tenant(tenant, &block)
          tenant.make_current
          ActsAsTenant.current_tenant = tenant
          super
        ensure
          Account.reset_current
        end

        def get_enabled_features(args, feature_owner)
          features_list = Erm.config.features.select { |_, value| value['owners'].include?(feature_owner) }.keys
          feature_array = (args.key?(:features) && args[:features].is_a?(Array)) ? args[:features].map(&:to_s) : Array(args[:feature].to_s)
          feature_array & features_list
        end
      end
    end
  end
  module Freshrelease
    class TemporaryFeature < Erm::FeatureTemplate
      # Overridden
      # Since we don't know the flag is enabled in Freshrelease, we will hit FR enable ERM API irrespective of flag is enabled or not.
      def enabled?
        raise_error "Invalid account type for #{feature_name} for account #{tenant.id} of type #{tenant.mode}" unless Erm.check_account_type?(feature_name, tenant.mode)
        raise_error "Invalid account plan for #{feature_name} for account #{tenant.id} of cloud_type #{tenant.cloud_type}" unless Erm.check_account_plan(feature_name, tenant&.subscription_from_cache&.plan_canon_name)

        false
      end

      # Overridden
      def enable!
        if tenant.new_gen_pm_enabled?
          params = { feature: self.feature_name, level: :account, account_id: tenant.fr_app.configs[:inputs][:fr_account_id] }
          response = extend(FreshreleaseConfig).make_api(:enable_erm, nil, { 'setting' => params }, {})
          raise "Enable feature '#{self.feature_name}' failed in Freshrelease for account #{tenant.id}" unless response[:status] == Rack::Utils::SYMBOL_TO_STATUS_CODE[:accepted]
        end
        true
      end

      # Overridden
      def disable!
        if tenant.new_gen_pm_enabled?
          params = { feature: self.feature_name, level: :account, account_id: tenant.fr_app.configs[:inputs][:fr_account_id] }
          response = extend(FreshreleaseConfig).make_api(:disable_erm, nil, { 'setting' =>  params }, {})
          raise "Disable feature '#{self.feature_name}' failed in Freshrelease for account #{tenant.id}" unless response[:status] == Rack::Utils::SYMBOL_TO_STATUS_CODE[:accepted]
        end
        false
      end
    end

    class TenantIterator < Erm::Freshservice::TenantIterator
    end
  end
  module Freshanalytics

    class TemporaryFeature < Erm::FeatureTemplate
      include Reports::Freshvisuals::ConfigErmApi
      include Reports::Constants

      def feature_defined?
        AccountAdditionalSettings::Flags::FLAGS.include?(feature_name.to_s)
      end

      #As we are running the this via worker we don't need this
      def enabled?
        false
      end

      #As we are sending the account as nil we need to override this.
      def initialize(args)
        @args = args
        args.each { |k, v| instance_variable_set("@#{k}", v) }
      end

      # Overridden
      def enable!
        enqueue_worker({ enable: true })
      end

      # Overridden
      def disable!
        enqueue_worker({ enable: false })
      end

      private

      def enqueue_worker(params)
        feature_names = Thread.current[:analytics_erm_feature]
        return false unless feature_names
        params.merge!(features: feature_names)
        validate_reports_erm(feature_names)
        if tenant.nil?
          return true if Thread.current[:analytics_erm_is_started]
          Thread.current[:analytics_erm_is_started] = true #If the worker is started we can skip for next set of accounts. As we are enabling for plan wise.
          plans = Thread.current[:analytics_erm_plans]
          ga = ga?(feature_names) if params[:enable]
          params.merge!(level: :plan, plans: plans, ga: ga)
          GlobalSidekiqWorker.enqueue(Reports::FreshvisualErmConfigWorker, params)
        else
          params.merge!(level: :account, plans: [Account.current.plan_name])
          SidekiqWorker.enqueue(Reports::FreshvisualErmConfigWorker, params)
        end
      end

      def ga?(feature_names)
        SubscriptionPlan::SUBSCRIPTION_PLANS.keys.any? { |plan| feature_names.any? { |feature_name| Erm.enabled_for_plan?(feature_name, plan, false) } }
      end

      def validate_reports_erm(feature_names)
        feature_names.each do |feature|
          if ERM_CONFIG[feature]['featureConfig'].present?
            raise "applicable_analytics_plan is not present in reports_erm.yml file for feature: #{feature}" unless ERM_CONFIG[feature]['applicable_analytics_plan']
          elsif %w[attributeRestrictions resourceRestrictions curatedRestrictions].any? { |restriction_type| ERM_CONFIG[feature][restriction_type].present? }
            raise "applicable_fs_features is not present in reports_erm.yml file for feature: #{feature}" unless ERM_CONFIG[feature]['applicable_fs_features'].present?
          end
        end
      end
    end

    class TenantIterator < Erm::Freshservice::TenantIterator
      class << self
        include Reports::Constants

        def load_accounts_by_plan(args, &block)
          features_list = Erm.config.features.select { |_, value| value['owners'].include?(:freshanalytics) }.keys
          selected_features = args[:feature].select { |feature| features_list.include?(feature) }
          raise 'Given feature is not ERM_CONFIG in reports erm file' unless selected_features.all? { |feature| ERM_CONFIG[feature].present? }
          Thread.current[:analytics_erm_plans] = args[:plans]
          Thread.current[:analytics_erm_feature] = selected_features
          run_for_tenant(nil, &block)
        end

        def load_account_by_id(args, &block)
          features_list = Erm.config.features.select { |_, value| value['owners'].include?(:freshanalytics) }.keys
          feature_array = args[:feature].is_a?(Array) ? args[:feature].map(&:to_s) : [args[:feature].to_s]
          selected_features = feature_array.select { |feature| features_list.include?(feature) }
          raise 'Given feature is not present in reports erm file' unless selected_features.all? { |feature| ERM_CONFIG[feature].present? }
          Thread.current[:analytics_erm_feature] = selected_features
          super(args, &block)
        rescue DomainNotReady, ActiveRecord::RecordNotFound => e
          Rails.logger.warn "Account##{args[:account_id]} -> #{e.message}"
        end

        # Overridden
        def run_for_tenant(tenant, &block)
          if tenant.nil?
            block.call(tenant)
          else
            super
          end
        ensure
          Account.reset_current
          Thread.current[:analytics_erm_feature] = nil
          Thread.current[:analytics_erm_plans] = nil
          Thread.current[:analytics_erm_is_started] = nil
        end
      end
    end
  end
end
end
