# frozen_string_literal: true
module Ocs
  module Activity
    module Constants
      OCS_PAYLOAD_TYPES = %w[notification_cycle_create notification_cycle_update notification_cycle_destroy notification_log_create notification_log_update].freeze

      OCS_CHANNEL_TYPE_BY_NAME = { phone: 0, sms: 1, email: 2, slack: 3, web: 4, push_notification: 5, teams: 6, whatsapp: 7 }.freeze

      OCS_CHANNEL_TYPE_BY_ID = OCS_CHANNEL_TYPE_BY_NAME.invert.freeze

      OCS_NOTIFICATION_STATUS_BY_NAME = {
        started: 1, acknowledge: 2, resolve: 4, escalate: 6, delivered: 11, failed: 12, assigned: 13, completed: 14,
        stopped: 15, in_progress: 16
      }.freeze

      OCS_NOTIFICATION_BLOCK_REASON_BY_NAME = {
        whatsapp_fup: 701
      }.freeze
    end
  end
end
