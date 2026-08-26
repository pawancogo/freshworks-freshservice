# frozen_string_literal: true

module StatusPage
  module Migrations
    class SyncWorker < BaseWorker
      include StatusPage::Migrations::Logging

      sidekiq_options queue: :freshstatus_migration

      def self.enqueue(args = {})
        SidekiqWorker.enqueue(self, args)
      end

      def perform(args)
        log_info("Syncing for FST Account ID: #{args[:fst_account_id]} | Freshservice Account ID: #{Account.current.id}")
        StatusPage::Migrations::Sync::ImportService.call(fst_account_id: args[:fst_account_id], workspace_id: args[:workspace_id])
        StatusPage::Migrations::AccountActivationService.call if args[:new_account]
        log_info("Synced for FST Account ID: #{args[:fst_account_id]} | Freshservice Account ID: #{Account.current.id}")
      rescue => e
        log_error("Failed to sync for FST Account ID: #{args[:fst_account_id]} | Freshservice Account ID: #{Account.current.id} with error: #{e.message} | Backtrace: #{e.backtrace.join("\n")}")
      end
    end
  end
end
