# frozen_string_literal: true

module Workload
  class NotifyFrMigrationWorker < BaseWorker
    sidekiq_options queue: :workload_migration

    def perform(args)
      response_data = Integrations::Freshrelease::Client.new.export_planning_data
      Rails.logger.info "Notified FR for planning data export => #{response_data.inspect}"
    end
  end
end
