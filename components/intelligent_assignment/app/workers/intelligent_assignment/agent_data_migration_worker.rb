# frozen_string_literal: true
# This worker is used to migrate agent data to the RouteIq service

module IntelligentAssignment
  class AgentDataMigrationWorker < BaseWorker
    sidekiq_options queue: :route_iq_migration, retry: 3

    def perform(args = {})
      begin
        # Use the RouteIq migration service to handle agent migration
        IntelligentAssignment::RouteIq::MigrationService.new.migrate_agents

        # Chain to ticket migration worker
        SidekiqWorker.enqueue(IntelligentAssignment::TicketDataMigrationWorker, args)
      rescue => e
        Rails.logger.error("Agent migration failed, e: #{e.message}")
        raise e
      end
    end
  end
end
