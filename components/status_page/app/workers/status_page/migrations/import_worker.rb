# frozen_string_literal: true

module StatusPage
  module Migrations
    class ImportWorker < BaseWorker
      include StatusPage::Migrations::Logging

      sidekiq_options queue: :freshstatus_migration

      def self.enqueue(args = {})
        SidekiqWorker.enqueue(self, args)
      end

      def perform(args)
        begin
          log_info("Started for FST Account ID: #{args[:fst_account_id]} | Freshservice Account ID: #{Account.current.id}")
          import(args)
          log_info("Completed for FST Account ID: #{args[:fst_account_id]} | Freshservice Account ID: #{Account.current.id}")
        rescue => e
          log_error("Failed to import for FST Account ID: #{args[:fst_account_id]} | Freshservice Account ID: #{Account.current.id} with error: #{e.message} | Backtrace: #{e.backtrace.join("\n")}")
          NewRelic::Agent.notice_error(e)
        end
      end

      private

      def import(args)
        StatusPage::Migrations::PreValidationService.call(workspace_id: args[:workspace_id], resync: args[:resync])
        StatusPage::Migrations::ImportService.call(fst_account_id: args[:fst_account_id])
      end
    end
  end
end
