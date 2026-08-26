# frozen_string_literal: true
module Users
  module WorkloadConfigUtility
    class << self
      def assign_workload_configs(user:, params: )
        return unless user.agent?
        routeiq_feature_enabled = route_iq_feature_enabled?(user.account)
        if routeiq_feature_enabled && workload_configs_present?(params)
          assign_custom_load_configs(user, params[:workload_configs_attributes])
        elsif seed_default_workload_config? || routeiq_feature_enabled
          assign_default_load_configs(user: user)
        end
      end

      def assign_default_load_configs(user:)
        ::UserLoadConfig::MODULE_TYPES_SUPPORTED.each do |module_name|
          build_workload_config(user, module_name, ::UserLoadConfig::DEFAULT_LOAD_LIMIT)
        end
      end

      def assign_default_load_configs_with_account(user:, account:)
        return unless seed_default_workload_config?
        assign_default_load_configs(user: user)
        user.workload_configs.each { |config| config.account = account }
      end

      def seed_default_workload_config?
        MemoizeUntil.min(:workload_config_enabled) do
          $redis_others.get(Redis::RedisKeys::AGENT_WORKLOAD_CONFIG_ENABLED)
        end
      end

      def modify_workload_configs_params(user:, params:)
        if update_workload_configs?(account: user.account, user: user, params: params)
          params[:workload_configs_attributes] = params[:workload_configs_attributes].map do |config_attrs|
            existing_config = user.workload_configs.find_by(module_name: config_attrs[:module_name])
            existing_config ? config_attrs.merge(id: existing_config.id) : config_attrs
          end
        elsif workload_configs_present?(params)
          params.delete(:workload_configs_attributes)
        end
      end

      private

      def assign_custom_load_configs(user, workload_configs_attributes)
        workload_configs_attributes.each do |config|
          build_workload_config(user, config[:module_name], config[:load_limit])
        end
      end

      def build_workload_config(user, module_name, load_limit)
        user.workload_configs.build(
          module_name: module_name,
          load_limit: load_limit
        )
      end

      def update_workload_configs?(account:, user:, params:)
        workload_configs_present?(params) && route_iq_feature_enabled?(account) && user.agent?
      end

      def route_iq_feature_enabled?(account)
        account.route_iq_enabled?
      end

      def workload_configs_present?(params)
        params[:workload_configs_attributes].present?
      end
    end
  end
end
