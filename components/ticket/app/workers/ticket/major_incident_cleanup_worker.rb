# frozen_string_literal: true

module Ticket
  class MajorIncidentCleanupWorker < BaseWorker
    sidekiq_options queue: :mi_downgrade_cleanup, retry: 1

    def perform(args)
      MajorIncident::MiCleanupService.call
    end
  end
end
