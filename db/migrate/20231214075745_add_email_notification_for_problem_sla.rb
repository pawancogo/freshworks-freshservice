class AddEmailNotificationForProblemSla < ActiveRecord::Migration[5.2]
  shard :all

  TEMPLATE = {
    notification_type: Itil::EmailNotificationConstants::PROBLEM_COMPLETION_SLA_VIOLATION,
    requester_notification: false,
    agent_notification: true,
    agent_template: '<p>Hi,<br><br>Problem {{problem.id}} has not been completed yet. As per SLA, the problem is due by  {{problem.due_by_hrs}}.<br><br>Problem Details: <br><br>Subject - {{problem.subject}}<br><br>{{problem.url}}<br><br>{{service_desk_name}}</p>',
    agent_subject_template: 'Completion SLA notification - Problem[#{{problem.id}}] due {{escalation_time}}',
  }

  def self.up
    AccountIterator.each(joins: :subscription) do |account|
      account.workspaces.visible.each do |workspace|
        seed_email_notification(account, workspace)
      end
    end
  end

  def self.seed_email_notification(account, workspace)
    Itil::EmailNotification.seed(:account_id, :workspace_id, :notification_type) do |eml|
      TEMPLATE.each { |k, v| eml.send("#{k}=", v) }
      eml.account_id = account.id
      eml.workspace_id = workspace ? workspace.display_id : Workspace::PRIMARY_WORKSPACE_DISPLAY_ID
    end
  end

  def self.down
    AccountIterator.each(joins: :subscription) do |account|
      account.email_notifications.where(notification_type: Itil::EmailNotificationConstants::PROBLEM_COMPLETION_SLA_VIOLATION).destroy_all
    end
  end
end
