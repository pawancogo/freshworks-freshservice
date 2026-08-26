# frozen_string_literal: true
module Ocs
  module Worker
    class UpdateAccount < BaseWorker
      sidekiq_options queue: :ocs_sync, retry: 1

      def perform(args)
        args.delete(:current_user_id)
        Oncall::Api::Account.update(args)
      end

      def self.enqueue
        return unless Account.current.oncall_scheduling_enabled?

        SidekiqWorker.enqueue(self, {
          product_subdomain: Account.current.full_domain,
          helpdesk_name: Account.current.portal_name,
          product_account_id: Account.current.id,
          product_name: Oncall::Config.product_name,
          system_user_id: Account.current.system_user_from_cache&.id
        })
      end

      def self.update_status(account_id, status)
        GlobalSidekiqWorker.enqueue(self, {
          status: status,
          product_account_id: account_id,
          product_name: Oncall::Config.product_name
        })
      end
    end
  end
end
