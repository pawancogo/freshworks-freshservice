# frozen_string_literal: true
class BusinessCalendarTimescoreMigrationWorker < BaseWorker
  sidekiq_options queue: :adhoc_backend_migration

  def perform(args)
    ::BusinessHour::TimescoreMigrator.new(args: args).migrate_timescores
  end
end
