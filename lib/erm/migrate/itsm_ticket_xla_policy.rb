# frozen_string_literal: true

# Runs when ERM enables +itsm_ticket_xla_policy+ for an account (see config/erm/itsm.yml).
# Seeds the XLA breach email notification for every non-global, visible workspace (XLA is account-level;
# ticket breach mail is stored per workspace row). Idempotent per workspace.
module Erm
  module Migrate
    class ItsmTicketXlaPolicy
      def self.post_execute!(args = {})
        account = Account.current
        return true unless account

        account.workspaces.visible.find_each do |workspace|
          workspace.make_current

          begin
            next if workspace.email_notifications.find_by(notification_type: EmailNotification::TICKET_XLA_SCORE_BREACHED).present?

            row = Seeds::Workspace::Itsm::EmailNotifications.xla_score_breached_notification_row(
              account_id: account.id,
              workspace_id: workspace.display_id
            )
            Itil::EmailNotification.seed_many(:account_id, :notification_type, :workspace_id, [row])
          ensure
            Workspace.reset_current
          end
        end

        Rails.logger.info("[ItsmTicketXlaPolicy] XLA breach email notification seeded for account #{account.id}")
        true
      rescue StandardError => e
        Rails.logger.error("[ItsmTicketXlaPolicy] ERM post_execute failed for account #{Account.current&.id}: #{e.message}")
        false
      end
    end
  end
end
