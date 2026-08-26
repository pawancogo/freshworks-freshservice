# frozen_string_literal: true

module Erm
  module Migrate
    class ErInvitationEmail
      INVITATION_EMAIL = EmailNotification::USER_INVITATION_FRESHID

      def self.post_execute!(args = {})
        begin
          Rails.logger.debug("=== Starting invitation email notification migration for account #{Account.current.id} ===")

          unless Account.current.er_invitation_email?
            Rails.logger.debug("er_invitation_email flag is disabled for account #{Account.current.id} - skipping migration")
            return false
          end

          # Check if workspace_id 1 already exists (migration already completed)
          is_global_invitation_email_notification_exists = Account.current.email_notifications
                               .exists?(notification_type: INVITATION_EMAIL, workspace_id: 1)

          if is_global_invitation_email_notification_exists
            # If workspace_id 1 exists: Delete all other workspace level invitation email entries
            delete_non_global_invitation_email_entries = Account.current.email_notifications
                                   .where(notification_type: INVITATION_EMAIL)
                                   .where.not(workspace_id: 1)
                                   .delete_all

            if delete_non_global_invitation_email_entries.positive?
              Rails.logger.debug("Deleted #{delete_non_global_invitation_email_entries} worskspace level email_notification entries for account #{Account.current.id}")
            else
              Rails.logger.debug("Migration already completed - global invitation email notification entry exists for account #{Account.current.id}")
            end
          else
            # If global workspace (1) entry doesn't exist: Delete all except primary workspace (2) entry,
            # then update primary workspace (2) to global workspace (1)
            delete_primary_workspace_invitation_email_entry = Account.current.email_notifications
                                   .where(notification_type: INVITATION_EMAIL)
                                   .where.not(workspace_id: 2)
                                   .delete_all

            Rails.logger.debug("Deleted #{delete_primary_workspace_invitation_email_entry} email_notification entries for account #{Account.current.id}") if delete_primary_workspace_invitation_email_entry.positive?

            # Update workspace_id from 2 to 1
            update_primary_to_global_workspace_invitation_email_entry = Account.current.email_notifications
                             .where(notification_type: INVITATION_EMAIL, workspace_id: 2)
                             .update_all(workspace_id: 1)

            if update_primary_to_global_workspace_invitation_email_entry.positive?
              Rails.logger.debug("Updated primary workpace entry to global workspace entry for account #{Account.current.id}")
            else
              Rails.logger.debug("No invitation email notification entry found to migrate for account #{Account.current.id}")
            end
          end

          Rails.logger.debug("=== Completed invitation email notification migration successfully for account #{Account.current.id} ===")
          true
        rescue StandardError => e
          Rails.logger.error("invitation email notification migration failed for account #{Account.current.id} ===")
          Rails.logger.error("Error: #{e.message}")
          Rails.logger.error("Backtrace:\n#{e.backtrace.join("\n")}")
          false
        end
      end
    end
  end
end
