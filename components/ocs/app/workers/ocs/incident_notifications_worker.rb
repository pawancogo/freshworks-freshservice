# frozen_string_literal: true

module Ocs
  class IncidentNotificationsWorker < BaseWorker
    sidekiq_options queue: :ocs_notifications, retry: 1

    def perform(args)
      IncidentNotificationsService.new(args).trigger_ep
    end
  end
end
