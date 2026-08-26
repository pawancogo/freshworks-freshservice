# frozen_string_literal: true
class AddEmailNotificationForChangeSla < ActiveRecord::Migration[5.2]
  shard :all

  class << self
    def up
      change_sla_template = {
        notification_type: EmailNotification::CHANGE_COMPLETION_SLA_VIOLATION,
        requester_notification: false,
        agent_notification: true,
        agent_template: '<p>Hi,<br /><br />Change {{change.id}} has not been completed yet. As per SLA, the change is due by  {{change.due_by_hrs}}.<br /><br />Change Details: <br /><br />Subject - {{change.subject}}<br /><br />{{change.url}}<br /><br />{{service_desk_name}}</p>',
        agent_subject_template: 'Completion SLA notification - Change[#{{change.id}}] due {{escalation_time}}'
      }
      AccountIterator.each(joins: :subscription) do |account|
        account.workspaces.visible.each do |workspace|
          EmailNotification.create(change_sla_template.merge(workspace_id: workspace.display_id))
        end
      end
    end

    def down
      AccountIterator.each(joins: :subscription) do |account|
        account.email_notifications
          .where(notification_type: EmailNotification::CHANGE_COMPLETION_SLA_VIOLATION)
          .destroy_all
      end
    end
  end
end
