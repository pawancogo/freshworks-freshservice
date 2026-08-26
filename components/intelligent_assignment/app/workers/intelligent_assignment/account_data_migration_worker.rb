# frozen_string_literal: true
# This worker is used to migrate the account data to the RouteIq service

module IntelligentAssignment
  class AccountDataMigrationWorker < BaseWorker
    sidekiq_options queue: :route_iq_migration, retry: 3

    def perform(args = {})
      begin
        # Use the RouteIq migration service to handle business calendar migration
        IntelligentAssignment::RouteIq::MigrationService.new.migrate_business_calendars

        # Chain to agent migration worker
        SidekiqWorker.enqueue(IntelligentAssignment::AgentDataMigrationWorker, args)
      rescue => e
        Rails.logger.error("Business calendar migration failed, e: #{e.message}")
        raise e
      end
    end
  end
end
