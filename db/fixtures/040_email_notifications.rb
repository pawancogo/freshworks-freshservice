account = Account.current

user_activation_notification = {
  notification_type: EmailNotification::USER_ACTIVATION,
  account_id: account.id,
  requester_notification: true,
  agent_notification: true
}

user_activation_notification.merge!(WorkspaceStrategies::Helpers::User.fetch('user_activation_params'))

eml_notifications = [
  user_activation_notification,
  {
    :notification_type => EmailNotification::PASSWORD_RESET,
    :account_id => account.id,
    :requester_notification => true,
    :agent_notification => !account.freshid_enabled?,
    agent_template: 'Hey {{agent.name_for_email}},<br /><br />
              A request to change your password has been made.<br /><br />
              To reset your password, click on the link below:<br />
              <a href="{{password_reset_url}}">Click here to reset the password.</a> <br /><br />
              If the above URL does not work, try copying and pasting it into your browser. Please feel free to contact us, if you continue to face any problems.<br /><br />
              Regards,<br />{{service_desk_name}}<br /><br />{{mobile_url}}',
    requester_template: 'Hey {{contact.name_for_email}},<br /><br />
              A request to change your password has been made.<br /><br />
              To reset your password, click on the link below:<br />
              <a href="{{password_reset_url}}">Click here to reset the password.</a> <br /><br />
              If the above URL does not work, try copying and pasting it into your browser. Please feel free to contact us,if you continue to face any problems.<br /><br />
              Regards,<br />{{service_desk_name}}<br /><br />{{mobile_url}}',
    :requester_subject_template => "{{portal_name}} password reset instructions",
    :agent_subject_template => "{{portal_name}} password reset instructions"
  },
  {
    :notification_type => EmailNotification::NEW_TICKET,
    :account_id => account.id, :requester_notification => true,
    :agent_notification => false,
    :agent_template => '<p>Hi,<br /><br />A new ticket has been created. <br />You may view and respond to the ticket here {{ticket.url}}<br /><br />Regards,<br />{{service_desk_name}}<br /><br />{{mobile_url}}</p>',
    :requester_template => '<p>Dear {{ticket.requester.name}},<br /><br />We would like to acknowledge that we have received your request and a ticket has been created.<br />A support representative will be reviewing your request and will send you a personal response.(usually within 24 hours).<br />{{ticket.request_summary}}<br />To view the status of the ticket or add comments, please visit <br />{{ticket.url}}<br /><br />Thank you for your patience.<br /><br />Sincerely,<br />{{service_desk_name}} Support Team<br /><br />{{mobile_url}}</p>',
    requester_subject_template: 'Ticket Received - {{ticket.subject}} {{ticket.id}}',
    :agent_subject_template => "New ticket has been created - {{ticket.subject}}"
  },
  { :notification_type => EmailNotification::TICKET_ASSIGNED_TO_GROUP,
    :account_id => account.id, :requester_notification => false,
    :agent_notification => true,
    :agent_template => '<p>Hi<br /><br />A new ticket has been assigned to your group "{{ticket.group.name}}". Please follow the link below to view the ticket.<br /><br />{{ticket.subject}}<br />{{ticket.description}}<br />{{ticket.url}}</p>',
    :agent_subject_template => "Assigned to Group - {{ticket.subject}}"
  },
  {
    :notification_type => EmailNotification::TICKET_UNATTENDED_IN_GROUP,
    :account_id => account.id,
    :requester_notification => false,
    :agent_notification => true,
    :agent_template => '<p>Hi {{agent.name}},<br /><br />A new ticket in group {{ticket.group.name}} is currently unassigned for more than {{ticket.group.assign_time_mins}} minutes.<br /><br />Ticket Details: <br /><br />Subject - {{ticket.subject}}<br /><br />Description  - {{ticket.description}}<br /><br />This is an escalation email for the {{ticket.group.name}} group in {{service_desk_name}}<br />{{ticket.url}}</p>',
    :agent_subject_template => "Unattended ticket - {{ticket.subject}}"
  },
  { :notification_type => EmailNotification::TICKET_ASSIGNED_TO_AGENT,
    :account_id => account.id, :requester_notification => false,
    :agent_notification => true,
    :agent_template => '<p>Hi {{ticket.agent.name}},<br /><br />A new ticket has been assigned to you. Please follow the link below to view the ticket.<br /><br />{{ticket.subject}}<br />{{ticket.description}}<br />{{ticket.url}}</p>',
    :agent_subject_template => "Ticket Assigned - {{ticket.subject}}"
  },
  { :notification_type => EmailNotification::COMMENTED_BY_AGENT,
    :account_id => account.id, :requester_notification => true,
    :agent_notification => false,
    :requester_template => '<p>Dear {{ticket.requester.name}},<br/><br/>There is a new comment on your ticket. You can view your ticket by visiting {{ticket.url}}<br /><br/>You can also reply to this email to add your comment.<br/><br/><b>{{comment.commenter.name}} added a note: </b>&#8211; <br/>{{comment.body}}<br/>Sincerely,<br />{{service_desk_name}} Support Team</p>',
    :requester_subject_template => "Ticket Updated - {{ticket.subject}}"
  },
  { :notification_type => EmailNotification::REPLIED_BY_REQUESTER,
    :account_id => account.id, :requester_notification => false,
    :agent_notification => true,
    :agent_template => '<p>Hi {{ticket.agent.name}},<br /><br />The customer has responded to the ticket.<br /><br />{{ticket.subject}}<br /><br />Ticket comment<br />{{comment.body}}<br /><br />{{ticket.url}}</p>',
    :agent_subject_template => "New Reply Received - {{ticket.subject}}"
  },
  { :notification_type => EmailNotification::TICKET_RESOLVED,
    :account_id => account.id, :requester_notification => true, :agent_notification => false,
    :requester_template => '<p>Dear {{ticket.requester.name}},<br /><br />Our Support Rep has indicated that your ticket has been Resolved. <br /><br />If you believe that the ticket has not been resolved, please reply to this email to automatically reopen the ticket.<br />If there is no response from you, we will assume that the ticket has been resolved and the ticket will be automatically closed after 48 hours.<br /><br />Sincerely,<br />{{service_desk_name}}Support Team<br />{{ticket.url}}</p>',
    :requester_subject_template => "Ticket Resolved - {{ticket.subject}}"
  },
  { :notification_type => EmailNotification::TICKET_CLOSED,
    :account_id => account.id, :requester_notification => true, :agent_notification => false,
    :requester_template => '<p>Dear {{ticket.requester.name}},<br /><br />Your ticket - {{ticket.subject}} -  has been closed.<br /><br />We hope that the ticket was resolved to your satisfaction. If you feel that the ticket should not be closed or if the ticket has not been resolved, please reply to this email.<br /><br />Sincerely,<br />{{service_desk_name}} Support Team<br />{{ticket.url}}</p>',
    :requester_subject_template => "Ticket Closed - {{ticket.subject}}"
  },
  { :notification_type => EmailNotification::DEFAULT_REPLY_TEMPLATE,
    :account_id => account.id, :requester_notification => true, :agent_notification => false,
    requester_template: account.mee_reply_using_ai? ? Itil::EmailNotificationConstants::TEMPLATE_WITH_CURSOR : Itil::EmailNotificationConstants::DEFAULT_AGENT_REPLY_TEMPLATES.first,
    :requester_subject_template => "{{ticket.subject}}"
  }
]

eml_notifications.map! { |eml_notification| eml_notification.merge({ workspace_id: 2 }) }
Itil::EmailNotification.seed_many(:account_id, :notification_type, eml_notifications) if account.cloned_instance_sync_completed?
if account.freshid_integration_enabled? && account.cloned_instance_sync_completed?
  Itil::EmailNotification.seed(:account_id, :workspace_id, :notification_type) do |s|
    s.notification_type = EmailNotification::USER_INVITATION_FRESHID
    s.account_id = account.id
    s.requester_notification = false
    s.agent_notification = true
    s.agent_template = Itil::EmailNotificationConstants::AGENT_INVITE_NOTIFICATION[:agent_template]
    s.agent_subject_template = Itil::EmailNotificationConstants::AGENT_INVITE_NOTIFICATION[:agent_subject_template]
    # Add requester template only for Org V2 signups.
    if account.freshid_org_v2_enabled?
      s.requester_notification = true
      s.requester_template = Itil::EmailNotificationConstants::REQUESTER_INVITE_NOTIFICATION[:requester_template]
      s.requester_subject_template = Itil::EmailNotificationConstants::REQUESTER_INVITE_NOTIFICATION[:requester_subject_template]
    end
    s.workspace_id = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
  end
end
