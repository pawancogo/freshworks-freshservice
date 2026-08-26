account = Account.current
Itil::EmailNotification.seed_many(:account_id, :notification_type, [
  {
    :notification_type => EmailNotification::FIRST_RESPONSE_SLA_VIOLATION, 
    :account_id => account.id, 
    :requester_notification => false, 
    :agent_notification => true,
    :agent_template => '<p>Hi,<br /><br />There has been no response from the service desk for a Ticket ID #{{ticket.id}}. As per SLA, the first response time is by {{ticket.fr_due_by_hrs}}.<br /><br />Ticket Details: <br /><br />Subject - {{ticket.subject}}<br /><br />Requestor - {{ticket.requester.email}}<br /><br />This is an escalation email from {{service_desk_name}}<br />{{ticket.url}}<br /><br />{{mobile_url}}</p>',
    :agent_subject_template => 'Response time SLA notification - Ticket[#{{ticket.id}}] due {{escalation_time}}'
  },
  {
    :notification_type => EmailNotification::RESOLUTION_TIME_SLA_VIOLATION, 
    :account_id => account.id, 
    :requester_notification => false, 
    :agent_notification => true,
    :agent_template => "<p>Hi,<br /><br />Ticket \#{{ticket.id}} has not been resolved yet. As per SLA, the ticket's due by time is {{ticket.due_by_hrs}}.<br /><br />Ticket Details: <br /><br />Subject - {{ticket.subject}}<br /><br />Requestor - {{ticket.requester.email}}<br /><br />This is an escalation email from {{service_desk_name}}<br />{{ticket.url}}<br /><br />{{mobile_url}}</p>",
    :agent_subject_template => 'Resolution time SLA notification - Ticket[#{{ticket.id}}] due {{escalation_time}}'
  },
  {
    notification_type: EmailNotification::TASK_RESOLUTION_TIME_OLA_VIOLATION,
    account_id: account.id,
    requester_notification: false,
    agent_notification: true,
    agent_template: "<p>Hi,<br /><br />Task \#{{task.id}} has not been resolved yet. As per OLA, the task's due by time is {{task.due_date}}.<br /><br />Task Details: <br /><br />Title - {{task.title}}<br /><br />This is an escalation email from {{service_desk_name}}<br />{{task.url}}</p>",
    agent_subject_template: 'Resolution time OLA notification - Task[#{{task.id}}] due {{task.due_date}}'
  },
  {
    :notification_type => EmailNotification::ADDITIONAL_EMAIL_VERIFICATION,
    :account_id => account.id, :requester_notification => true, :agent_notification => false,
    :requester_template => '<p>Hi {{contact.name}},<br/><br/>This email address ({{email}}) has been added to your 
      {{service_desk_name}} account. Please click on the link below to verify it.
      <br/><br/>Verification link: {{activation_url}}<br/><br/>If the link above does not work, 
      try copy-pasting the URL into your browser. Please get in touch with us if you need any help. 
      <br/><br/>Thanks, <br/>{{service_desk_name}} <br/></p>',
    :requester_subject_template => '{{service_desk_name}} Email Activation'
  }
])
