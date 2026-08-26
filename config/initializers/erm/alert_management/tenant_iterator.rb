# frozen_string_literal: true
Rails.application.reloader.to_prepare do
module Erm
  module AlertManagement
    class TenantIterator < Erm::Freshservice::TenantIterator
      class << self
        def load_accounts_by_plan(args, &block)
          features_list = Ams.temp_flags
          feature_array = args[:feature].is_a?(Array) ? args[:feature].map(&:to_s) : Array(args[:feature].to_s)
          raise 'Given feature is not applicable for alert management' unless (feature_array & features_list) == feature_array
          Thread.current[:alert_management_erm_plans] = args[:plans]
          Thread.current[:alert_management_erm_feature] = feature_array
          run_for_tenant(nil, &block)
        end

        def load_account_by_id(args, &block)
          features_list = Erm.config.features.select { |_, value| value['owners'].include?(:alert_management) }.keys
          feature_array = args[:feature].is_a?(Array) ? args[:feature].map(&:to_s) : [args[:feature].to_s]
          raise 'Given feature is not applicable for alert management' unless feature_array.all? { |feature| features_list.include?(feature) }
          Thread.current[:alert_management_erm_feature] = feature_array
          Sharding.select_shard_of(args[:account_id]) do
            run_for_tenant(scoper.find(args[:account_id]), &block)
          end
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
          Thread.current[:alert_management_erm_plans] = nil
          Thread.current[:alert_management_erm_feature] = nil
          Thread.current[:alert_management_erm_is_started] = nil
        end
      end
    end
  end
end
end
