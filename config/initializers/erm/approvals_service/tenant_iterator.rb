# frozen_string_literal: true
Rails.application.reloader.to_prepare do
module Erm
  module ApprovalsService
    class TenantIterator < Erm::Freshservice::TenantIterator
      class << self
        def load_accounts_by_plan(args, &block)
          enabled_features = get_enabled_features(args, :approvals_service)
          Rails.logger.error 'Given feature is not applicable for approvals_service' unless enabled_features.any?(&:present?)
          Thread.current[:approvals_service_erm_plans] = args[:plans]
          Thread.current[:approvals_service_erm_feature] = enabled_features
          Sharding.run_on_all_shards do |shard_name|
            Erm.config.logger.info "Running on shard #{shard_name}... Iterating accounts in plans - #{args[:plans].inspect}"
            get_local_scoper(scoper, args[:plans]).find_each(batch_size: Erm.config.batch_size) do |tenant|
              run_for_tenant(tenant, &block)
            end
          end
        ensure
          reset_thread_variables
        end

        def load_account_by_id(args, &block)
          enabled_features = get_enabled_features(args, :approvals_service)
          raise 'Given feature is not applicable for approvals_service' unless enabled_features.any?(&:present?)
          Thread.current[:approvals_service_erm_feature] = enabled_features
          Sharding.select_shard_of(args[:account_id]) do
            run_for_tenant(scoper.find(args[:account_id]), &block)
          end
        ensure
          reset_thread_variables
        end

        # Overridden
        def run_for_tenant(tenant)
          if tenant.nil?
            yield tenant if block_given?
          else
            super
          end
        ensure
          Account.reset_current
        end

        def reset_thread_variables
          Thread.current[:approvals_service_erm_plans] = nil
          Thread.current[:approvals_service_erm_feature] = nil
          Thread.current[:approvals_service_erm_is_started] = nil
        end
      end
    end
  end
end
end
