# frozen_string_literal: true
# This worker is used to migrate ticket data to the RouteIq service

module IntelligentAssignment
  class TicketDataMigrationWorker < BaseWorker
    sidekiq_options queue: :route_iq_migration, retry: 3

    def perform(args = {})
      begin
        # Use the RouteIq migration service to handle ticket migration
        IntelligentAssignment::RouteIq::MigrationService.new.migrate_tickets

        Rails.logger.info('Ticket migration initiated')
      rescue => e
        Rails.logger.error("Ticket migration failed, error: #{e.message}")
        raise e
      end
    end
  end
end
