account = Account.current

fr_project_email_notifications = [
  {
    notification_type: Itil::EmailNotification::FR_PROJECT_ASSIGNED, 
    account_id: account.id, 
    requester_notification: false, 
    agent_notification: true,
    agent_template: '<p><span>Hi {{project.owner_name}}, </span></p><p><span><br></span></p><p>{{event_performing_user_name}} has assigned a new project (#{{project.key}}) {{project.name}} to you.</p><p>Please click on the link below to view this project.</p><p>{{project.url}} </p><p><br></p><p>Regards,</p><p>{{service_desk_name}}</p>',
    agent_subject_template: 'Project Assigned : [#{{project.key}}] {{project.name}}',
    version: 2
  },
  {
    notification_type: Itil::EmailNotification::FR_PROJECT_REASSIGNED, 
    account_id: account.id, 
    requester_notification: false, 
    agent_notification: true,
    agent_template: '<p></p><p></p><p></p><p><span>Hi, </span></p><p><span><br></span></p><p>Project (#{{project.key}}) {{project.name}} has been re-assigned to {{project.owner_name}}</p><p>Please click on the link below to view more details about the project.</p><p>{{project.url}} </p><p><br></p><p>Regards,</p><p>{{service_desk_name}}</p>',
    agent_subject_template: 'Project Re-assigned : [#{{project.key}}] {{project.name}}',
    version: 2
  },
  { 
    notification_type: Itil::EmailNotification::FR_PROJECT_RESCHEDULED, 
    account_id: account.id, 
    requester_notification: false, 
    agent_notification: true,
    agent_template: '<p><span>Hi, </span></p><p><span><br></span></p><p>Project (#{{project.key}}) {{project.name}} dates have been modified by {{event_performing_user_name}}.</p><p>Here are the revised dates:</p><p>Project Start date : {{project.start_date}}</p><p>Project End date : {{project.end_date}} </p><p>Please click on the link below to view more details about the project.</p><p>{{project.url}} </p><p><br></p><p>Regards,</p><p>{{service_desk_name}}</p>',
    agent_subject_template: 'Project Rescheduled : [#{{project.key}}] {{project.name}}',
    version: 2
  },
  { 
    notification_type: Itil::EmailNotification::FR_PROJECT_START_DATE_REMINDER, 
    account_id: account.id, 
    requester_notification: false, 
    agent_notification: true,
    agent_template: '<p><span>Hi, </span></p><p><span><br></span></p><p>Start date for the project (#{{project.key}}) {{project.name}} is approaching soon. </p><p>Project Start date : {{project.start_date}}</p><p>Project End date : {{project.end_date}} </p><p>Please click on the link below to view more details about the project.</p><p><span>{{project.url}}</span></p><p><span><br></span></p><p>Regards,</p><p>{{service_desk_name}}</p>',
    agent_subject_template: 'Project Start Date Approaching : [#{{project.key}}] {{project.name}}',
    version: 2
  },
  {
    notification_type: Itil::EmailNotification::FR_PROJECT_END_DATE_REMINDER, 
    account_id: account.id, 
    requester_notification: false, 
    agent_notification: true,
    agent_template: '<p><span>Hi, </span></p><p><span><br></span></p><p>End date for the project (#{{project.key}}) {{project.name}} is approaching soon. </p><p>Project Start date : {{project.start_date}}</p><p>Project End date : {{project.end_date}} </p><p>Please click on the link below to view more details about the project.</p><p>{{project.url}} </p><p><br></p><p>Regards,</p><p>{{service_desk_name}}</p>',
    agent_subject_template: 'Project End Date Approaching : [#{{project.key}}] {{project.name}}',
    version: 2
  },
  {
    notification_type: Itil::EmailNotification::FR_PROJECT_COMPLETED, 
    account_id: account.id, 
    requester_notification: false, 
    agent_notification: true,
    agent_template: '<p><span>Hi, </span></p><p><span><br></span></p><p>Project (#{{project.key}}) {{project.name}} has been marked as complete by {{event_performing_user_name}}. </p><p>Please click on the link below to view more details about the project.</p><p>{{project.url}} </p><p><br></p><p>Regards,</p><p>{{service_desk_name}}</p>',
    agent_subject_template: 'Project is Complete : [#{{project.key}}] {{project.name}}',
    version: 2
  },
  {
    notification_type: Itil::EmailNotification::FR_PROJECT_ARCHIVED, 
    account_id: account.id, 
    requester_notification: false, 
    agent_notification: true,
    agent_template: '<p><span>Hi, </span></p><p><span><br></span></p><p>{{event_performing_user_name}} has archived the project (#{{project.key}}) {{project.name}}.</p><p>Please click on the link below to view more details about the project.</p><p>{{project.url}} </p><p><br></p><p>Regards,</p><p>{{service_desk_name}}</p>',
    agent_subject_template: 'Project Archived : [#{{project.key}}] {{project.name}}',
    version: 2
  },
  {
    notification_type: Itil::EmailNotification::FR_PROJECT_MEMBER_ADDED, 
    account_id: account.id, 
    requester_notification: false, 
    agent_notification: true,
    agent_template: '<p><span>Hi, </span></p><p><span><br></span></p><p>{{event_performing_user_name}} has added you as a member to the project (#{{project.key}}) {{project.name}}. </p><p>Please click on the link below to view more details about the project.</p><p>{{project.url}} </p><p><br></p><p>Regards,</p><p>{{service_desk_name}}</p>',
    agent_subject_template: "You've been added as project member in [\#{{project.key}}] {{project.name}}",
    version: 2
  },
  {
    notification_type: Itil::EmailNotification::FR_PROJECT_MEMBER_REMOVED, 
    account_id: account.id, 
    requester_notification: false, 
    agent_notification: true,
    agent_template: '<p><span>Hi, </span></p><p><br></p><p>{{event_performing_user_name}} has removed you as a member from the (#{{project.key}}) {{project.name}}.</p><p>Please click on the link below to view more details about the project.</p><p>{{project.url}} </p><p><br></p><p>Regards,</p><p>{{service_desk_name}}</p>',
    agent_subject_template: "You've been removed as project member from [\#{{project.key}}] {{project.name}}",
    version: 2
  },
  {
    notification_type: Itil::EmailNotification::FR_PROJECT_TASK_ASSIGNED, 
    account_id: account.id, 
    requester_notification: false, 
    agent_notification: true,
    agent_template: '<p><span>Hi {{task.assignee_name}},</span></p><p><span><br></span></p><p>{{event_performing_user_name}} has assigned a new project task (#{{task.display_id}}) to you in the project (#{{project.key}}) {{project.name}}. </p><p><br></p><p>Here are the details of the task assigned: </p><p>Task Title: {{task.title}}</p><p>Task Description: {{task.description}}</p><p>Start Date: {{task.start_date}}</p><p>End Date: {{task.end_date}}</p><p>Please click on the link below to view more details about this task. </p><p>{{task.url}}</p><p><br></p><p>Regards, </p><p><span>{{service_desk_name}}</span></p>',
    agent_subject_template: 'Project task assigned: [#{{task.display_id}}] {{task.title}}',
    version: 2
  },
  {
    notification_type: Itil::EmailNotification::FR_PROJECT_TASK_REASSIGNED, 
    account_id: account.id, 
    requester_notification: false, 
    agent_notification: true,
    agent_template: '<p><span>Hi, </span></p><p><br></p><p>{{event_performing_user_name}} has reassigned the project task (#{{task.display_id}}) to {{task.assignee_name}}. </p><p>Here are the details of the task reassigned: </p><p>Task Title: {{task.title}}</p><p>Task Description: {{task.description}}</p><p>Start Date: {{task.start_date}}</p><p>End Date: {{task.end_date}}</p><p>Please click on the link below to view more details about this task.</p><p>{{task.url}}</p><p><br></p><p>Regards,</p><p><span>{{service_desk_name}}</span></p>',
    agent_subject_template: 'Project task reassigned: [#{{task.display_id}}] {{task.title}}',
    version: 2
  },
  {
    notification_type: Itil::EmailNotification::FR_PROJECT_TASK_RESCHEDULED, 
    account_id: account.id, 
    requester_notification: false, 
    agent_notification: true,
    agent_template: '<p><span>Hi, </span></p><p><br></p><p>Dates have been modified for the project task: [#{{task.display_id}}] {{task.title}}.</p><p>Here are the revised dates:</p><p>Start Date: {{task.start_date}}</p><p>End Date: {{task.end_date}}</p><p>Please click on the link below to view more details about this task.</p><p>{{task.url}}</p><p><br></p><p>Regards,</p><p>{{service_desk_name}}</p>',
    agent_subject_template: 'Project task rescheduled: [#{{task.display_id}}] {{task.title}}',
    version: 2
  },
  { 
    notification_type: Itil::EmailNotification::FR_PROJECT_TASK_COMMENT_ADDED, 
    account_id: account.id, 
    requester_notification: false, 
    agent_notification: true,
    agent_template: '<p><span>Hi, </span></p><p><br></p><p>A new comment has been added to the project task: [#{{task.display_id}}] {{task.title}}.</p><p>{{current_comment_added}}</p><p><br></p><p>Please click on the link below to view more details about this task.</p><p>{{task.url}}</p><p><br></p><p>Regards,</p><p>{{service_desk_name}}</p>',
    agent_subject_template: 'A new comment added: [#{{task.display_id}}] {{task.title}}',
    version: 2
  },
  {
    notification_type: Itil::EmailNotification::FR_PROJECT_TASK_MENTIONED, 
    account_id: account.id, 
    requester_notification: false, 
    agent_notification: true,
    agent_template: '<p><span>Hi, </span></p><p><br></p><p>You have been mentioned in a comment added to the project task: [#{{task.display_id}}] {{task.title}}.</p><p>{{current_comment_added}}</p><p><br></p><p>Please click on the link below to view more details about this task.</p><p>{{task.url}}</p><p><br></p><p>Regards,</p><p>{{service_desk_name}}</p>',
    agent_subject_template: 'You have been mentioned in [#{{task.display_id}}] {{task.title}}',
    version: 2
  },
  {
    notification_type: Itil::EmailNotification::FR_PROJECT_TASK_WATCHER_ADDED, 
    account_id: account.id, 
    requester_notification: false, 
    agent_notification: true,
    agent_template: '<p><span>Hi, </span></p><p><span><br></span></p><p>You have been added as a watcher to the project task: [#{{task.display_id}}] {{task.title}}.</p><p>Please click on the link below to view more details about this task.</p><p>{{task.url}}</p><p><br></p><p>Regards,</p><p>{{service_desk_name}}</p>',
    agent_subject_template: "You've been added as a watcher to [\#{{task.display_id}}] {{task.title}}",
    version: 2
  },
  {
    notification_type: Itil::EmailNotification::FR_PROJECT_TASK_WATCHER_REMOVED, 
    account_id: account.id, 
    requester_notification: false, 
    agent_notification: true,
    agent_template: '<p><span>Hi, </span></p><p><span><br></span></p><p>You have been removed as a watcher from the project task: [#{{task.display_id}}] {{task.title}}</p><p>Please click on the link below to view more details about this task.</p><p>{{task.url}}</p><p><br></p><p>Regards,</p><p>{{service_desk_name}}</p>',
    agent_subject_template: 'You have been removed as a watcher from [#{{task.display_id}}] {{task.title}}',
    version: 2
  },
  {
    notification_type: Itil::EmailNotification::FR_PROJECT_TASK_START_DATE_REMINDER, 
    account_id: account.id, 
    requester_notification: false, 
    agent_notification: false,
    agent_template: '<p><span>Hi {{task.assignee_name}}, </span></p><p><span><br></span></p><p>This is to remind that the start date for the project task: [#{{task.display_id}}] {{task.title}} is {{task.start_date}}.</p><p>Please click on the link below to view more details about this task.</p><p>{{task.url}}</p><p><br></p><p>Regards,</p><p>{{service_desk_name}}</p>',
    agent_subject_template: 'Start date approaching: [#{{task.display_id}}] {{task.title}}',
    version: 2
  },
  {
    notification_type: Itil::EmailNotification::FR_PROJECT_TASK_END_DATE_REMINDER, 
    account_id: account.id, 
    requester_notification: false, 
    agent_notification: false,
    agent_template: '<p><span>Hi {{task.assignee_name}}, </span></p><p><span><br></span></p><p>This is to remind that the end date for the project task: [#{{task.display_id}}] {{task.title}} is {{task.end_date}}.</p><p>Please click on the link below to view more details about this task.</p><p>{{task.url}}</p><p><br></p><p>Regards,</p><p>{{service_desk_name}}</p>',
    agent_subject_template: 'End date approaching: [#{{task.display_id}}] {{task.title}}',
    version: 2
  }
]

fr_project_email_notifications.map!{ |fr_project_eml_notification| fr_project_eml_notification.merge({ workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }) }
Itil::EmailNotification.seed_many(:account_id, :workspace_id, :notification_type, fr_project_email_notifications) if account.cloned_instance_sync_completed?
