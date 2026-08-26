# frozen_string_literal: true
module Seeds
  module Account
    module Itsm
      class UserEmailNotifications < Seeds::BaseFixture
        def seed
          seed_user_email_notifications
        end

        private

        def seed_user_email_notifications
          account = ::Account.current

          email_helper_obj = Object.new
          email_helper_obj.extend(EmailHelper)

          if account.cloned_instance_sync_completed?
            Itil::EmailNotification.seed_many(
              :account_id, :workspace_id, :notification_type,
              email_helper_obj.workspace_notifications
            )
          end
          return unless account.freshid_integration_enabled? && account.cloned_instance_sync_completed?
          Itil::EmailNotification.seed(:account_id, :workspace_id, :notification_type) do |s|
            s.notification_type = EmailNotification::USER_INVITATION_FRESHID
            s.account_id = account.id
            s.requester_notification = false
            s.agent_notification = true
            s.agent_template = Itil::EmailNotificationConstants::AGENT_INVITE_NOTIFICATION[:agent_template]
            s.agent_subject_template = Itil::EmailNotificationConstants::AGENT_INVITE_NOTIFICATION[:agent_subject_template]
            if account.freshid_org_v2_enabled?
              s.requester_notification = true
              s.requester_template = Itil::EmailNotificationConstants::REQUESTER_INVITE_NOTIFICATION[:requester_template]
              s.requester_subject_template = Itil::EmailNotificationConstants::REQUESTER_INVITE_NOTIFICATION[:requester_subject_template]
            end
            s.workspace_id = account.er_invitation_email? ? ::Workspace::GLOBAL_WORKSPACE_DISPLAY_ID : ::Workspace::PRIMARY_WORKSPACE_DISPLAY_ID
          end
        end
      end
    end
  end
end
