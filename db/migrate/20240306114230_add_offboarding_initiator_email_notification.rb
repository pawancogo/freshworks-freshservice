class AddOffboardingInitiatorEmailNotification < ActiveRecord::Migration[5.2]
  shard :all

  TEMPLATE = {
    notification_type: Itil::EmailNotificationConstants::OFFBOARDING_MAIL_NOTIFICATION_ACTOR_Y,
    requester_notification: true,
    agent_notification: false,
    requester_template: '<p>Hi, <br><br>This is to inform you that an offboarding request form is pending for your action. Please mark the assets used by the employee to be retrieved or transferred to a different employee from <a href = "{{stakeholder_form_url}}" > here</a>.<br><br> Regards,<br> Support Team</p>',
    requester_subject_template:  'Action needed - Employee Offboarding Request for {{cf_employee_name}}',
    version: 1,
    options: nil
  }

  def self.up
    AccountIterator.each(joins: :subscription) do |account|
      if account.features_included?(:offboarding)
        seed_email_notification(account, Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
      end
    end
  end

  def self.seed_email_notification(account, workspace_id)
    Itil::EmailNotification.seed(:account_id, :workspace_id, :notification_type) do |eml|
      TEMPLATE.each { |k, v| eml.send("#{k}=", v) }
      eml.account_id = account.id
      eml.workspace_id = workspace_id
    end
  end

  def self.down
    AccountIterator.each(joins: :subscription) do |account|
      account.email_notifications.where(notification_type: Itil::EmailNotificationConstants::OFFBOARDING_MAIL_NOTIFICATION_ACTOR_Y).destroy_all
    end
  end
end
