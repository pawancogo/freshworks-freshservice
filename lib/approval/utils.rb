# frozen_string_literal: true

module Approval
  module Utils
    # Determines the appropriate notification type for a given approvable object
    def self.get_approval_notification_type(approvable)
      case approvable
      when Itil::Change
        Itil::EmailNotificationConstants::CAB_MEMBER_NOTIFICATION
      when Helpdesk::PostIncidentReport
        Itil::EmailNotificationConstants::PIR_APPROVAL
      else
        Itil::EmailNotificationConstants::SERVICE_REQUEST_APPROVAL
      end
    end
  end
end
