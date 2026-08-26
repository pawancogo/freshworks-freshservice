# frozen_string_literal: true
class ServiceBot::VaNotification
  class << self
    def enable!(account_id)
      Thread.current["disable_va_notification_#{account_id}"] = nil
    end

    def disable!(account_id)
      Thread.current["disable_va_notification_#{account_id}"] = true
    end

    # disable va notifications for admin import cases and bulk reply
    def enabled?(account_id)
      !(Thread.current["zenimport_#{account_id}"] || Thread.current["disable_va_notification_#{account_id}"])
    end
  end
end
