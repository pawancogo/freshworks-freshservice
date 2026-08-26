if Account.current.oncall_scheduling_enabled?
  workspace_id = Current.workspace_creation_seeding[:workspace_id]
  account = Account.current

  oncall_scheduling_email_notifications = [
    {
      notification_type: Itil::EmailNotificationConstants::OCS_SHIFT_START_NOTIFICATION,
      account_id: account.id,
      requester_notification: false,
      agent_notification: true,
      agent_template: '<p><span>Hi,</span></p><p>This is a reminder to let you know that your on-call shift starts at: <b>{{oncall_schedule.shift.start_time}}</b> and extends till <b>{{oncall_schedule.shift.end_time}}</b>.<p> Please click <b><a href="{{oncall_schedule.calendar_url}}"></b>this</a> link to see the details.</p></p><p>Regards,<br><b>{{service_desk_name}} </b></p>',
      agent_subject_template: 'On-call shift start notification',
      version: 2,
      workspace_id: workspace_id
    },
    {
      notification_type: Itil::EmailNotificationConstants::OCS_SHIFT_MODIFICATION_NOTIFICATION,
      account_id: account.id,
      requester_notification: false,
      agent_notification: true,
      agent_template: '<p><span>Hi,</span></p><p>This is to notify you that your on-call shift: <b>{{oncall_schedule.shift.name}} </b>, which is a part of the on-call schedule: <b>{{oncall_schedule.name}} </b> has been modified by <b>{{oncall_schedule.shift.modified_by}} </b>.<p> Please click on <b><a href="{{oncall_schedule.calendar_url}}"></b>this</a> to see the details or contact your group admin regarding the same.</p></p><p>Regards,<br><b>{{service_desk_name}} </b></p>',
      agent_subject_template: 'Notification about updates in your on-call shift',
      version: 2,
      workspace_id: workspace_id
    },
    {
      notification_type: Itil::EmailNotificationConstants::OCS_SHIFT_OVERRIDE_NOTIFICATION,
      account_id: account.id,
      requester_notification: false,
      agent_notification: true,
      agent_template: '<p><span>Hi,</span></p><p>This is to notify that you will be covering for the on-call shift starting at <b>{{oncall_schedule.shift.start_time}}</b> and and extending till <b> {{oncall_schedule.shift.end_time}} </b>on behalf of <b>{{oncall_schedule.shift.agent.name}}</b>.<p> Please click <b><a href="{{oncall_schedule.calendar_url}}"></b>this</a> link to see the details.</p></p><p>Regards,<br><b>{{service_desk_name}} </b></p>',
      agent_subject_template: '{{oncall_schedule.shift.agent.name}}\'s on-call shift for {{oncall_schedule.name}} has been delegated to you',
      version: 2,
      workspace_id: workspace_id
    },
    {
      notification_type: Itil::EmailNotificationConstants::OCS_EP_STAKEHOLDER_NOTIFICATION,
      account_id: account.id,
      requester_notification: false,
      agent_notification: true,
      agent_template: '<p><span> Hi,</span></p><p></p><p> This is to notify that a <b>{{incident.priority}} </b> priority incident with subject : <b>{{incident.subject}} </b> has been created and assigned to <b>{{oncall_schedule.agent_group.name}} </b>.</p><p>On-call agents in this shift <b>{{oncall_schedule.shift.name}} </b> have been notified about the same.</p><p> Please click on <b><a href="{{incident.url}}"></b>this</a> to see more details.</p><p>Regards,<br><b>{{service_desk_name}} </b></p>',
      agent_subject_template: '{{incident.priority}} priority incident assigned to on-call group : {{oncall_schedule.agent_group.name}}',
      version: 2,
      workspace_id: workspace_id
    },
    {
      notification_type: Itil::EmailNotificationConstants::OCS_INCIDENT_ACK_NOTIFICATION,
      account_id: account.id,
      requester_notification: false,
      agent_notification: true,
      agent_template: '<p><span>Hi,</span></p><p><span><br></span></p><p> This is to notify you that the incident <b>{{incident.id}}  </b><b>{{incident.subject}} </b>, has been acknowledged by <b>{{incident.acknowledged_by_agent.name}} </b>(<b>{{incident.acknowledged_by_agent.email}} </b>).<br>Please click on the link below to see the details <br> <b>{{incident.url}} </b>.</p><p><br></p><p>Regards,</p><p><b>{{service_desk_name}} </b></p>',
      agent_subject_template: 'Incident - {{incident.id}} has been acknowledged by {{incident.acknowledged_by_agent.name}}',
      version: 2,
      workspace_id: workspace_id
    },
    {
      notification_type: Itil::EmailNotificationConstants::OCS_ESCALATION_NOTIFICATION,
      account_id: account.id,
      requester_notification: false,
      agent_notification: true,
      agent_template: '<p><span>Hi,</span></p><p><span><br></span></p><p> This is to notify you that the incident you had to respond to - <b>{{incident.url}} </b>, has been escalated to the next level by <b>{{incident.escalated_by_agent.name}} </b>.</p><p><br></p><p>Regards,</p><p><b>{{service_desk_name}} </b></p>',
      agent_subject_template: 'Incident - {{incident.id}} has been escalated',
      version: 2,
      workspace_id: workspace_id
    },
    {
      notification_type: Itil::EmailNotificationConstants::OCS_EP_NOTIFICATION,
      account_id: account.id,
      requester_notification: false,
      agent_notification: true,
      agent_template: '<p><span>Hello {{oncall_schedule.shift.agent.name}}!</span></p><br><div>A new incident <b>{{incident.id}} - {{incident.subject}}</b> has been created in the system and it requires your attention.</div><br><div>Regards,</div><b>{{helpdesk_name}}</b>',
      agent_subject_template: 'New ticket has been created - {{incident.subject}}',
      version: 2,
      options: {'disable_multi_lang': true}, # This will be used in FE to hide multi language option
      workspace_id: workspace_id
    }
  ]

  Rails.logger.info "[OCS-Email-Notification] Seeding email notifications for account: #{account.id} and workspace: #{workspace_id}"
  Itil::EmailNotification.seed_many(:account_id, :workspace_id, :notification_type, oncall_scheduling_email_notifications) if account.cloned_instance_sync_completed?
end
