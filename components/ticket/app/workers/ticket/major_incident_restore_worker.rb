# frozen_string_literal: true

module Ticket
  class MajorIncidentRestoreWorker < BaseWorker
    sidekiq_options queue: :mi_downgrade_cleanup, retry: 1

    def perform(args)
      MajorIncident::MiRestoreService.call
    end
  end
end
