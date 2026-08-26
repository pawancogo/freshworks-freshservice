# frozen_string_literal: true
module Email
  module NotificationHelper
    def arrange_agent_notifications (notifications)
      temp = notifications.select { |i| !i.can_turn_off_for_agent? && i.notification_type != Itil::EmailNotificationConstants::SERVICE_REQUEST_APPROVAL && i.notification_type != Itil::EmailNotificationConstants::ADDED_AS_WATCHER && i.notification_type != Itil::EmailNotificationConstants::NOTE_ADDED_NOTIFICATION_FOR_TICKETS }
      agent_ignore_notifications(notifications)
      (notifications - (temp)).concat(temp)
    end

    def arrange_requester_notifications (notifications)
      temp = notifications.select { |i| !i.can_turn_off_for_requester? }
      (notifications - temp).concat(temp)
    end

    def agent_ignore_notifications(notifications)
      # we have to show TASK_RESOLUTION_TIME_OLA_VIOLATION template in future release
      ignore = [Itil::EmailNotificationConstants::TASK_RESOLUTION_TIME_OLA_VIOLATION]
      ignore << Itil::EmailNotificationConstants::CHANGE_COMPLETION_SLA_VIOLATION unless Account.current.change_sla_policy_enabled?
      ignore << Itil::EmailNotificationConstants::PROBLEM_COMPLETION_SLA_VIOLATION unless Account.current.problem_sla_policy_enabled?
      ignore << Itil::EmailNotificationConstants::PIR_APPROVAL unless Account.current.features_included?(:major_incident) && Workspace.current.non_global_it_like_template?
      ignore << EmailNotification::TICKET_XLA_SCORE_BREACHED unless Account.current.itsm_ticket_xla_policy?
      notifications.reject! { |notification| ignore.include?(notification.notification_type) }
    end

    def ignore_cc_notifications(notifications)
      return notifications if notifications.blank?

      ignore = []
      ignore << Itil::EmailNotificationConstants::PIR_SHARED unless Account.current.features_included?(:major_incident) && Workspace.current.non_global_it_like_template?
      notifications.reject! { |notification| ignore.include?(notification.notification_type) }
      notifications
    end

    def visible_agent_notification?(notification)
      visble_notifications = arrange_agent_notifications(Array.wrap(notification))
      visble_notifications.map(&:notification_type).include?(notification.notification_type)
    end

    def visible_requester_notification?(notification)
      visble_notifications = arrange_requester_notifications(Array.wrap(notification))
      visble_notifications.map(&:notification_type).include?(notification.notification_type)
    end

    def visible_notification?(notification)
      return false if notification.notification_type == EmailNotification::WORKSPACE_DELETED
      return true if notification.workspace_notification? && Workspace.multi_workspace_mode?
      return visible_agent_notification?(notification) if notification.visible_to_agent?
      return visible_requester_notification?(notification) if notification.visible_to_requester?
      notification.reply_template? || notification.cc_notification?
    end
  end
end
