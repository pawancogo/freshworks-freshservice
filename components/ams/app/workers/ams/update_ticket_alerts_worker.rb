# frozen_string_literal: true

module Ams
  class UpdateTicketAlertsWorker < BaseWorker
    include Constants
    sidekiq_options queue: :ams_ticket_sync, retry: 3

    def self.enqueue(display_id, action)
      SidekiqWorker.enqueue(self, display_id: display_id, action: action)
    end

    def perform(args)
      # Since this is a bulk_action, we pass all the workspace_ids in the payload
      ProxyService.new(send(args[:action], args[:display_id]), CHANNEL_ENDPOINTS[:bulk_update], :PUT).perform
    end

    private

    def current_account
      @account ||= Account.current
    end

    def close_alerts(display_id)
      {
        update_field: 'state',
        incident_id: display_id,
        alerts: {
          state: ALERT_STATE[:resolved]
        }
      }
    end

    def unlink_ticket(display_id)
      {
        update_field: 'incident_id',
        incident_id: display_id,
        alerts: {
          incident_id: nil,
          incident_ref_id: nil
        }
      }
    end
  end
end
