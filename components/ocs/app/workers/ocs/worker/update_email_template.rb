# frozen_string_literal: true

module Ocs
  module Worker
    class UpdateEmailTemplate < BaseWorker
      sidekiq_options queue: :ocs_sync, retry: 3

      def perform(args)
        update_email_template(args[:workspace_id], args[:notification_type])
      end

      def self.enqueue(workspace_id, notification_type)
        SidekiqWorker.enqueue(self, workspace_id: workspace_id, notification_type: notification_type)
      end

      private

      def update_email_template(workspace_id, notification_type)
        Oncall::Api::EmailTemplate.update(Account.current.id, workspace_id, notification_type, build_body(workspace_id, notification_type))
      end

      def build_body(workspace_id, notification_type)
        workspace = Account.current.workspaces.find_by(display_id: workspace_id)
        email_template = workspace.email_notifications.find_by(notification_type: notification_type)
        EmailNotificationBlueprint.render(email_template, view: :ocs_template_export)
      end
    end
  end
end
