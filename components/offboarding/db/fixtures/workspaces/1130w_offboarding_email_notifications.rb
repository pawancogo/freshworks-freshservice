# frozen_string_literal: true
account = Account.current
workspace_id = Workspace::PRIMARY_WORKSPACE_DISPLAY_ID

# It's account level fixture and hence to ensure the fixture is seeded once, primary WS check is added here.
def self.primary_ws?
  Current.workspace_creation_seeding[:workspace_id].to_i == Workspace::PRIMARY_WORKSPACE_DISPLAY_ID
end

email_notifications = [{
    notification_type: Itil::EmailNotificationConstants::OFFBOARDING_MAIL_NOTIFICATION_ACTOR_X,
    account_id: account.id,
    requester_notification: true,
    agent_notification: false,
    requester_template: '<p>Hi, <br><br>Please review the <a href = "{{stakeholder_form_url}}" > offboarding form</a> and mark whether the assets used by the employee are to be retrieved or transferred to a different employee.<br><br> Thanks.</p>',
    requester_subject_template:  'Employee Offboarding Request - {{cf_employee_name}}',
    version: 1,
    workspace_id: workspace_id,
    options: nil
  },
  {
    notification_type: Itil::EmailNotificationConstants::OFFBOARDING_MAIL_NOTIFICATION_ACTOR_Y,
    account_id: account.id,
    requester_notification: true,
    agent_notification: false,
    requester_template: '<p>Hi, <br><br>This is to inform you that an offboarding request form is pending for your action. Please mark the assets used by the employee to be retrieved or transferred to a different employee from <a href = "{{stakeholder_form_url}}" > here</a>.<br><br> Regards,<br> Support Team</p>',
    requester_subject_template:  'Action needed - Employee Offboarding Request for {{cf_employee_name}}',
    version: 1,
    workspace_id: workspace_id,
    options: nil
  }]

Itil::EmailNotification.seed_many(:account_id, :workspace_id, :notification_type, email_notifications) if primary_ws? && account.features_included?(:offboarding)
