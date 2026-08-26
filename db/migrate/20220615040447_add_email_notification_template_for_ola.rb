# frozen_string_literal: true

class AddEmailNotificationTemplateForOla < ActiveRecord::Migration[5.2]
  shard :all

  class << self
    def up
      ola_template = {
        notification_type: EmailNotification::TASK_RESOLUTION_TIME_OLA_VIOLATION,
        requester_notification: false,
        agent_notification: true,
        agent_template: "<p>Hi,<br /><br />Task \#{{task.id}} has not been resolved yet. As per OLA, the task's due by time is {{task.due_date}}.<br /><br />Task Details: <br /><br />Title - {{task.title}}<br /><br />This is an escalation email from {{service_desk_name}}<br />{{task.url}}</p>",
        agent_subject_template: 'Resolution time OLA notification - Task[#{{task.id}}] due {{task.due_date}}'
      }
      AccountIterator.each do |account|
        next unless account.active?
        EmailNotification.create(ola_template)
      end
    end

    def down
      AccountIterator.each do |account|
        account.email_notifications
               .where(notification_type: EmailNotification::TASK_RESOLUTION_TIME_OLA_VIOLATION)
               .destroy_all
      end
    end
  end
end
