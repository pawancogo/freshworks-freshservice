# frozen_string_literal: true
module Journeys
  module Util
    EVENT_TO_NOTIFICATION_MAPPING = {
      journey_request_initiated: Itil::EmailNotificationConstants::JRN_INITIATED,
      journey_request_status_changed: Itil::EmailNotificationConstants::JRN_STATUS_CHANGED,
      journey_request_assigned_to_owner_group: Itil::EmailNotificationConstants::JRN_ASSIGNED_TO_OWNER_GROUP,
      journey_request_assigned_to_owner: Itil::EmailNotificationConstants::JRN_ASSIGNED_TO_OWNER,
      journey_request_unattended_in_group: Itil::EmailNotificationConstants::JRN_UNATTENDED_IN_GROUP,
      journey_task_unassigned: Itil::EmailNotificationConstants::JRN_TASK_UNASSIGNED,
      jrn_task_assigned_to_stakeholder: Itil::EmailNotificationConstants::JRN_TASK_ASSINED,
      jrn_task_reassigned_to_stakeholder: Itil::EmailNotificationConstants::JRN_TASK_REASSINED,
      jrn_task_reminder: Itil::EmailNotificationConstants::JRN_TASK_REMINDER,
      jrn_task_status_changed: Itil::EmailNotificationConstants::JRN_TASK_STATUS_CHANGED
    }.freeze

    IRIS_NOTIFICATIONS = [
      :journey_request_assigned,
      :journey_request_status,
      :journey_task_assigned,
      :journey_task_reassigned,
      :journey_task_status,
      :journey_request_unassigned,
      :journey_task_unassigned,
      :journey_task_reminder
    ].freeze

    def self.notification_to_event_mapping
      @notification_to_event_mapping ||= EVENT_TO_NOTIFICATION_MAPPING.invert
    end

    def self.iris_notifications
      IRIS_NOTIFICATIONS
    end

    def self.iris_notifications_for_requesters
      # The excluded notifications are only sent for agents
      IRIS_NOTIFICATIONS - [:journey_request_assigned, :journey_request_unassigned]
    end
  end
end
