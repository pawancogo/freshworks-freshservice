account = Account.current
email_notifications = [{
  :notification_type => Itil::EmailNotificationConstants::TASK_WATCHER_ADDED,
  :account_id => account.id,
  :requester_notification => false,
  :agent_notification => true,
  :agent_template => '<p>Hi, <br /><br /> {{current_user_name}} has added you as a watcher to the task {{task.title}}. <br /><br /> You can view this task by visiting {{task.url}} <br /><br /> Regards,<br />{{service_desk_name}} </p>',
  :agent_subject_template => "Added as watcher to task : {{task.title}}",
  :version => 2
},{
  :notification_type => Itil::EmailNotificationConstants::PROJECT_ASSIGNED,
  :account_id => account.id,
  :requester_notification => false,
  :agent_notification => true,
  :agent_template => '<p>Hello {{project.owner.name}}, <br /><br /> A new project (#{{project.id}}) {{project.title}} has been assigned to you. <br /><br /> Please click on the link below to view this project.<br /> {{project.url}} <br /><br /> Regards,<br />{{service_desk_name}} </p>',
  :agent_subject_template => "Project Assigned : [\#{{project.id}}] {{project.title}}",
  :version => 2
},
{
  :notification_type => Itil::EmailNotificationConstants::PROJECT_REASSIGNED,
  :account_id => account.id,
  :requester_notification => false,
  :agent_notification => true,
  :agent_template => '<p>Hi, <br /><br /> Project (#{{project.id}}) {{project.title}} has been re-assigned to a different user. <br /><br /> Please click on the link below to view more details about the project.<br /> {{project.url}} <br /><br /> Regards,<br />{{service_desk_name}} </p>',
  :agent_subject_template => "Project Re-assigned : [\#{{project.id}}] {{project.title}}",
  :version => 2
},
{
  :notification_type => Itil::EmailNotificationConstants::PROJECT_COMPLETED,
  :account_id => account.id,
  :requester_notification => false,
  :agent_notification => true,
  :agent_template => '<p>Hi, <br /><br /> Project (#{{project.id}}) {{project.title}}  has been completed. <br /><br /> Please click on the link below to view more details about the project.<br /> {{project.url}} <br /><br /> Regards,<br />{{service_desk_name}} </p>',
  :agent_subject_template => "Project is Complete : [\#{{project.id}}] {{project.title}}",
  :version => 2
},
{
  :notification_type => Itil::EmailNotificationConstants::PROJECT_DELETED,
  :account_id => account.id,
  :requester_notification => false,
  :agent_notification => true,
  :agent_template => '<p>Hi, <br /><br /> Project (#{{project.id}}) {{project.title}}  has been archived. <br /><br /> Please click on the link below to view more details about the project.<br /> {{project.url}} <br /><br /> Regards,<br />{{service_desk_name}} </p>',
  :agent_subject_template => "Project Archived : [\#{{project.id}}] {{project.title}}",
  :version => 2
},
{
  :notification_type => Itil::EmailNotificationConstants::PROJECT_RESCHEDULED,
  :account_id => account.id,
  :requester_notification => false,
  :agent_notification => true,
  :agent_template => '<p>Hi, <br /><br /> Project (#{{project.id}}) {{project.title}} has been rescheduled to a different date. <br /> Project Start date : {{project.start_date}} <br /> Project End date : {{project.end_date}} <br /><br /> Please click on the link below to view more details about the project.<br /> {{project.url}} <br /><br /> Regards,<br />{{service_desk_name}} </p>',
  :agent_subject_template => "Project Rescheduled : [\#{{project.id}}] {{project.title}}",
  :version => 2
},
{
  :notification_type => Itil::EmailNotificationConstants::PROJECT_MEMBER_ADDED,
  :account_id => account.id,
  :requester_notification => false,
  :agent_notification => true,
  :agent_template => '<p>Hi, <br /><br /> You have been added as a member to the project (#{{project.id}}) {{project.title}}. <br /><br /> Please click on the link below to view more details about the project.<br /> {{project.url}} <br /><br /> Regards,<br />{{service_desk_name}} </p>',
  :agent_subject_template =>  "Added as project member : [\#{{project.id}}] {{project.title}}",
  :version => 2
},
{
  :notification_type => Itil::EmailNotificationConstants::PROJECT_MEMBER_REMOVED,
  :account_id => account.id,
  :requester_notification => false,
  :agent_notification => true,
  :agent_template => '<p>Hi, <br /><br /> You have been removed as a member from the project (#{{project.id}}) {{project.title}}. <br /><br /> Please click on the link below to view more details about the project.<br /> {{project.url}} <br /><br /> Regards,<br />{{service_desk_name}} </p>',
  :agent_subject_template => "Removed as project member : [\#{{project.id}}] {{project.title}}",
  :version => 2
},
{
  :notification_type => Itil::EmailNotification::PROJECT_TASK_RESCHEDULED,
  :account_id => account.id,
  :requester_notification => false,
  :agent_notification => true,
  :agent_template => '<p>Hello,<br /><br />Task (#{{task.id}}) {{task.title}} has been
                  rescheduled. <br /><br />{{task.title}}<br />{{task.description}}
                  <br /><br /> Task Start Date : {{task.start_date}}<br /> Task Due Date : {{task.due_date}}<br />
                  <br />Please click on the link below to view more details about this task.<br />{{task.url}}<br /> <br />Regards,<br />{{service_desk_name}}</p>',
  :agent_subject_template => "Task Re-scheduled",
  :version => 2
},
{
  :notification_type => Itil::EmailNotification::PROJECT_TASK_REMINDER_MAIL,
  :account_id => account.id,
  :requester_notification => false,
  :agent_notification => true,
  :agent_template => '<p>Hello, <br /><br />This is a reminder email for the Task {{task.title}} (#{{task.id}}).
                      <br /> Task Start Date : {{task.start_date}}<br /><br /> Task Due Date : {{task.due_date}}<br />
                  <br />Please click on the link below to view more details about this task.<br />{{task.url}}<br /> <br />Regards,<br />{{service_desk_name}}</p>',
  :agent_subject_template => "Task Reminder",
  :version => 2
},
{
  :notification_type => Itil::EmailNotificationConstants::TASK_COMMENT_MENTIONS,
  :account_id => account.id,
  :requester_notification => false,
  :agent_notification => true,
  :agent_template => '<p>Hi, <br /><br /> {{current_user_name}} mentioned you in a comment on task {{task.title}}. <br /><br /> You can view this task by visiting {{task.url}} <br /><br /> Regards,<br />{{service_desk_name}} </p>',
  :agent_subject_template => "{{current_user_name}} mentioned you in a comment : {{task.title}}",
  :version => 2
},
{
  :notification_type => Itil::EmailNotificationConstants::TASK_COMMENT_ADDED,
  :account_id => account.id,
  :requester_notification => false,
  :agent_notification => false,
  :agent_template => '<p>Hello, <br /><br /> {{current_user_name}} has added a new comment on task {{task.title}}. <br /><br /> You can view this task by visiting {{task.url}} <br /><br /> Regards,<br />{{service_desk_name}} </p>',
  :agent_subject_template => "New Comment Added : {{task.title}} ",
  :version => 2
},
{
  :notification_type => Itil::EmailNotificationConstants::TASK_DEPENDENCY_ADDED,
  :account_id => account.id,
  :requester_notification => false,
  :agent_notification => true,
  :agent_template => '<p>Hello, <br /><br /> {{task.dependency_title}} has been added as a {{task.dependency}} task for task {{task.title}}. <br /><br /> You can view this task by visiting {{task.url}} <br /><br /> Regards,<br />{{service_desk_name}} </p>',
  :agent_subject_template => "Dependent task is added : {{task.title}}",
  :version => 2
},
{
  :notification_type => Itil::EmailNotificationConstants::TASK_DEPENDENCY_REMOVED,
  :account_id => account.id,
  :requester_notification => false,
  :agent_notification => true,
  :agent_template => '<p>Hello, <br /><br /> {{task.dependency_title}} has been removed as a {{task.dependency}} task for task {{task.title}}. <br /><br /> You can view this task by visiting {{task.url}} <br /><br /> Regards,<br />{{service_desk_name}} </p>',
  :agent_subject_template => "Dependent task is removed : {{task.title}}",
  :version => 2
},
{
  :notification_type => Itil::EmailNotificationConstants::TASK_PREDECESSOR_COMPLETE,
  :account_id => account.id,
  :requester_notification => false,
  :agent_notification => true,
  :agent_template => '<p>Hello {{task.agent.name}}, <br /><br /> All your dependent tasks are complete. You can start working on your task {{task.title}}. <br /> You can view your task by visiting {{task.url}} <br /><br /> Regards,<br />{{service_desk_name}} </p>',
  :agent_subject_template => "Predecessor Task(s) Complete",
  :version => 2
}
]
email_notifications.map! { |project_notification| project_notification.merge({ workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }) }
Itil::EmailNotification.seed_many(:account_id, :workspace_id, :notification_type, email_notifications) if account.cloned_instance_sync_completed?
