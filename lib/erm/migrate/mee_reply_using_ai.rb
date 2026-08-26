# frozen_string_literal: true

module Erm
  module Migrate
    class MeeReplyUsingAi
      def self.post_execute!(args = {})
        migrate_reply_templates
        true
      rescue => ex
        Rails.logger.error("Mee Reply Using Ai cursor position migration failed for account #{Account.current.id}: #{ex.message}")
        false
      end

      private

      def self.migrate_reply_templates
        default_agent_reply_templates.each do |email_template|
          Workspace.find_by(display_id: email_template.workspace_id).make_current
          email_template.requester_template = Itil::EmailNotificationConstants::TEMPLATE_WITH_CURSOR
          email_template.save!
        end
      end

      def self.default_agent_reply_templates
        Account.current.email_notifications.where(
          notification_type: EmailNotification::DEFAULT_REPLY_TEMPLATE,
          workspace_id: active_workspace_display_ids,
          requester_template: Itil::EmailNotificationConstants::DEFAULT_AGENT_REPLY_TEMPLATES
        ).where("created_at = updated_at")
      end

      def self.active_workspace_display_ids
        Account.current.workspaces.active_workspaces.map(&:display_id)
      end
    end
  end
end
