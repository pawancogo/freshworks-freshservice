# frozen_string_literal: true

module Ticket
  class MajorIncidentDowngradeWorker < BaseWorker
    sidekiq_options queue: :mi_downgrade_cleanup, retry: 1

    def perform(args)
      MajorIncident::MiDowngradeService.call
    end
  end
end
