# frozen_string_literal: true
Rails.application.reloader.to_prepare do
module Erm
  module FeatureManagement
    class TenantIterator < Erm::Freshservice::TenantIterator
      class << self
        def load_accounts_by_plan(args, &block)
          feature_array = args[:feature].is_a?(Array) ? args[:feature].map(&:to_s) : Array(args[:feature].to_s)
          Thread.current[:feature_management_portal_plans] = args[:plans]
          Thread.current[:feature_management_portal_feature] = feature_array
          run_for_tenant(nil, &block)
        end

        def load_account_by_id(args, &block)
          feature_array = args[:feature].is_a?(Array) ? args[:feature].map(&:to_s) : [args[:feature].to_s]
          Thread.current[:feature_management_portal_feature] = feature_array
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
          Thread.current[:feature_management_portal_plans] = nil
          Thread.current[:feature_management_portal_feature] = nil
        end
      end
    end
  end
end
end
