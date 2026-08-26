# frozen_string_literal: true

# Seeds status page email notification templates only when the feature is present
# Seeds them for all IT-like workspaces except global workspace
workspace_id = Current.workspace_creation_seeding[:workspace_id]
workspace = Account.current.workspaces.find_by(display_id: workspace_id)

if Account.current.features_included?(:status_page) && workspace.non_global_it_like_template?
  email_notifications = [
    {
      notification_type: Itil::EmailNotificationConstants::STATUS_PAGE_NEW_INCIDENT_PUBLISHED,
      account_id: Account.current.id,
      requester_notification: true,
      agent_notification: true,
      requester_template: '<p><span>Hi there!</span></p><br><p>This is to notify you that a new incident titled "{{status_page.incident.title}}" has been posted on the status page {{status_page.url}} on {{status_page.incident.start_time}} and it has impacted the following services : {{status_page.incident.impacted_services}}.</p><br><p>Click on the link to view more details : {{status_page.incident.url}}</p><br><p>Regards,<br>Support<br>{{service_desk_url}}</p>',
      agent_template: '<p><span>Hi there!</span></p><br><p>This is to notify you that a new incident titled "{{status_page.incident.title}}" has been posted on the status page {{status_page.url}} on {{status_page.incident.start_time}} and it has impacted the following services : {{status_page.incident.impacted_services}}.</p><br><p>Click on the link to view more details : {{status_page.incident.url}}</p><br><p>Regards,<br>Support<br>{{service_desk_url}}</p>',
      requester_subject_template: 'A new incident has been posted on {{status_page.url}}',
      agent_subject_template: 'A new incident has been posted on {{status_page.url}}',
      version: 2,
      workspace_id: workspace_id
    },
    {
      notification_type: Itil::EmailNotificationConstants::STATUS_PAGE_UPDATE_POSTED_TO_INCIDENT,
      account_id: Account.current.id,
      requester_notification: true,
      agent_notification: true,
      requester_template: '<p><span>Hi there!</span></p><br><p>This is to notify you that the incident that you are following "{{status_page.incident.title}}" ({{status_page.incident.url}}) has a new update : {{status_page.incident.update_message}}.</p><br><p>Regards,<br>Support<br>{{service_desk_url}}</p>',
      agent_template: '<p><span>Hi there!</span></p><br><p>This is to notify you that the incident that you are following "{{status_page.incident.title}}" ({{status_page.incident.url}}) has a new update : {{status_page.incident.update_message}}.</p><br><p>Regards,<br>Support<br>{{service_desk_url}}</p>',
      requester_subject_template: 'New update on the incident that you are following here: [{{status_page.url}}]',
      agent_subject_template: 'New update on the incident that you are following here: [{{status_page.url}}]',
      version: 2,
      workspace_id: workspace_id
    },
    {
      notification_type: Itil::EmailNotificationConstants::STATUS_PAGE_INCIDENT_RESOLVED,
      account_id: Account.current.id,
      requester_notification: true,
      agent_notification: true,
      requester_template: '<p><span>Hi there!</span></p><br><p>This is to notify you that the incident that you are following "{{status_page.incident.title}}" ({{status_page.incident.url}}) has been resolved.</p><br><p>Regards,<br>Support<br>{{service_desk_url}}</p>',
      agent_template: '<p><span>Hi there!</span></p><br><p>This is to notify you that the incident that you are following "{{status_page.incident.title}}" ({{status_page.incident.url}}) has been resolved.</p><br><p>Regards,<br>Support<br>{{service_desk_url}}</p>',
      requester_subject_template: 'The incident that you are following has been resolved! - [{{status_page.url}}]',
      agent_subject_template: 'The incident that you are following has been resolved! - [{{status_page.url}}]',
      version: 2,
      workspace_id: workspace_id
    },
    {
      notification_type: Itil::EmailNotificationConstants::STATUS_PAGE_MAINTENANCE_SCHEDULED,
      account_id: Account.current.id,
      requester_notification: true,
      agent_notification: true,
      requester_template: '<p><span>Hi there!</span></p><p>We are writing to inform you about an upcoming scheduled maintenance: {{status_page.maintenance.title}} that will affect our services. It will last for {{status_page.maintenance.duration}}</p><p>Maintenance start time: {{status_page.maintenance.start_time}}</p><p>Maintenance end time: {{status_page.maintenance.end_time}}</p><p>During this maintenance window, our team will be working to enhance the performance and reliability of our services and the following services may be impacted:<br>{{status_page.maintenance.impacted_services}}</p><p>You can find more details about this scheduled maintenance here: {{status_page.maintenance.url}}</p><p>We appreciate your patience and cooperation as we work to enhance your experience with our services.</p><p>Regards,<br>Support<br>{{service_desk_url}}</p>',
      agent_template: '<p><span>Hi there!</span></p><p>We are writing to inform you about an upcoming scheduled maintenance: {{status_page.maintenance.title}} that will affect our services. It will last for {{status_page.maintenance.duration}}</p><p>Maintenance start time: {{status_page.maintenance.start_time}}</p><p>Maintenance end time: {{status_page.maintenance.end_time}}</p><p>During this maintenance window, our team will be working to enhance the performance and reliability of our services and the following services may be impacted:<br>{{status_page.maintenance.impacted_services}}</p><p>You can find more details about this scheduled maintenance here: {{status_page.maintenance.url}}</p><p>We appreciate your patience and cooperation as we work to enhance your experience with our services.</p><p>Regards,<br>Support<br>{{service_desk_url}}</p>',
      requester_subject_template: 'Upcoming maintenance scheduled on {{status_page.maintenance.start_time}} for {{status_page.maintenance.duration}}',
      agent_subject_template: 'Upcoming maintenance scheduled on {{status_page.maintenance.start_time}} for {{status_page.maintenance.duration}}',
      version: 2,
      workspace_id: workspace_id
    },
    {
      notification_type: Itil::EmailNotificationConstants::STATUS_PAGE_MAINTENANCE_START_REMINDER,
      account_id: Account.current.id,
      requester_notification: true,
      agent_notification: true,
      requester_template: '<p><span>Hey there,</span></p><p>We have an upcoming maintenance starting in {{status_page.maintenance.remaining_period_before_maintenance_start}}. Please find more details below.</p><p><strong>{{status_page.maintenance.title}}</strong></p><p>{{status_page.maintenance.description}}</p><p>Impacted services: {{status_page.maintenance.impacted_services}}</p><p>Link to view scheduled maintenance: {{status_page.maintenance.url}}</p><p><strong>Start time:</strong> {{status_page.maintenance.start_time}}</p><p><strong>End time:</strong> {{status_page.maintenance.end_time}}</p><p><strong>Duration: </strong>{{status_page.maintenance.duration}}</p><p>Regards,<br>Support<br>{{service_desk_url}}</p>',
      agent_template: '<p><span>Hey there,</span></p><p>We have an upcoming maintenance starting in {{status_page.maintenance.remaining_period_before_maintenance_start}}. Please find more details below.</p><p><strong>{{status_page.maintenance.title}}</strong></p><p>{{status_page.maintenance.description}}</p><p>Impacted services: {{status_page.maintenance.impacted_services}}</p><p>Link to view scheduled maintenance: {{status_page.maintenance.url}}</p><p><strong>Start time:</strong> {{status_page.maintenance.start_time}}</p><p><strong>End time:</strong> {{status_page.maintenance.end_time}}</p><p><strong>Duration: </strong>{{status_page.maintenance.duration}}</p><p>Regards,<br>Support<br>{{service_desk_url}}</p>',
      requester_subject_template: 'Upcoming maintenance starting in {{status_page.maintenance.remaining_period_before_maintenance_start}}',
      agent_subject_template: 'Upcoming maintenance starting in {{status_page.maintenance.remaining_period_before_maintenance_start}}',
      version: 2,
      workspace_id: workspace_id
    },
    {
      notification_type: Itil::EmailNotificationConstants::STATUS_PAGE_MAINTENANCE_START,
      account_id: Account.current.id,
      requester_notification: true,
      agent_notification: true,
      requester_template: '<p><span>Hey there,</span></p><p>We will be doing a scheduled maintenance for the next {{status_page.maintenance.duration}} and the following services may be impacted: {{status_page.maintenance.impacted_services}}</p><br><p>Please find more details below.</p><br><p><strong>{{status_page.maintenance.title}}</strong></p><p>{{status_page.maintenance.description}}</p><br><p><strong>Starts on:</strong>{{status_page.maintenance.start_time}}<br><strong>Ends on:</strong> {{status_page.maintenance.end_time}}<br><strong>Duration:</strong> {{status_page.maintenance.duration}}</p><br><p>We appreciate your patience and cooperation as we work to enhance your experience with our services.</p><br><p>Regards,<br>Support<br>{{service_desk_url}}</p>',
      agent_template: '<p><span>Hey there,</span></p><p>We will be doing a scheduled maintenance for the next {{status_page.maintenance.duration}} and the following services may be impacted: {{status_page.maintenance.impacted_services}}</p><br><p>Please find more details below.</p><br><p><strong>{{status_page.maintenance.title}}</strong></p><p>{{status_page.maintenance.description}}</p><br><p><strong>Starts on:</strong>{{status_page.maintenance.start_time}}<br><strong>Ends on:</strong> {{status_page.maintenance.end_time}}<br><strong>Duration:</strong> {{status_page.maintenance.duration}}</p><br><p>We appreciate your patience and cooperation as we work to enhance your experience with our services.</p><br><p>Regards,<br>Support<br>{{service_desk_url}}</p>',
      requester_subject_template: "Scheduled Maintenance: '{{status_page.maintenance.title}}' is starting NOW",
      agent_subject_template: "Scheduled Maintenance: '{{status_page.maintenance.title}}' is starting NOW",
      version: 2,
      workspace_id: workspace_id
    },
    {
      notification_type: Itil::EmailNotificationConstants::STATUS_PAGE_UPDATE_POSTED_TO_MAINTENANCE,
      account_id: Account.current.id,
      requester_notification: true,
      agent_notification: true,
      requester_template: '<p><span>Hi there!</span></p><p>There is a new update added on {{status_page.maintenance.update_time}} on the scheduled maintenance "{{status_page.maintenance.title}}" posted on {{status_page.name}}</p><br><p>Latest update: {{status_page.maintenance.update_message}}</p><br><p>Maintenance details</p><p>Description: {{status_page.maintenance.description}}</p><p>Impacted services: {{status_page.maintenance.impacted_services}}<p>You can find more details about this scheduled maintenance here: {{status_page.maintenance.url}}</p><br><p>Regards,<br>Support<br>{{service_desk_url}}</p>',
      agent_template: '<p><span>Hi there!</span></p><p>There is a new update added on {{status_page.maintenance.update_time}} on the scheduled maintenance "{{status_page.maintenance.title}}" posted on {{status_page.name}}</p><br><p>Latest update: {{status_page.maintenance.update_message}}</p><br><p>Maintenance details</p><p>Description: {{status_page.maintenance.description}}</p><p>Impacted services: {{status_page.maintenance.impacted_services}}<p>You can find more details about this scheduled maintenance here: {{status_page.maintenance.url}}</p><br><p>Regards,<br>Support<br>{{service_desk_url}}</p>',
      requester_subject_template: "[Scheduled Maintenance Updated] '{{status_page.maintenance.title}}' has a new update",
      agent_subject_template: "[Scheduled Maintenance Updated] '{{status_page.maintenance.title}}' has a new update",
      version: 2,
      workspace_id: workspace_id
    },
    {
      notification_type: Itil::EmailNotificationConstants::STATUS_PAGE_MAINTENANCE_COMPLETED,
      account_id: Account.current.id,
      requester_notification: true,
      agent_notification: true,
      requester_template: '<p><span>Hi there,</span></p><p>We have completed the scheduled maintenance and all the services that were under maintenance are operational now.</p><br><p>Please find more details below.</p><br><p><strong>{{status_page.maintenance.title}}</strong></p><p>{{status_page.maintenance.description}}</p><p>Impacted services: {{status_page.maintenance.impacted_services}}</p><p><strong>Start time:</strong>{{status_page.maintenance.start_time}}</p><p><strong>End time:</strong> {{status_page.maintenance.end_time}}</p><p><strong>Duration:</strong> {{status_page.maintenance.duration}}</p><p>Regards,<br>Support<br>{{service_desk_url}}</p>',
      agent_template: '<p><span>Hi there,</span></p><p>We have completed the scheduled maintenance and all the services that were under maintenance are operational now.</p><br><p>Please find more details below.</p><br><p><strong>{{status_page.maintenance.title}}</strong></p><p>{{status_page.maintenance.description}}</p><p>Impacted services: {{status_page.maintenance.impacted_services}}</p><p><strong>Start time:</strong>{{status_page.maintenance.start_time}}</p><p><strong>End time:</strong> {{status_page.maintenance.end_time}}</p><p><strong>Duration:</strong> {{status_page.maintenance.duration}}</p><p>Regards,<br>Support<br>{{service_desk_url}}</p>',
      requester_subject_template: 'Maintenance: {{status_page.maintenance.title}} completed',
      agent_subject_template: 'Maintenance: {{status_page.maintenance.title}} completed',
      version: 2,
      workspace_id: workspace_id
    }
  ]
  Itil::EmailNotification.seed_many(:account_id, :workspace_id, :notification_type, email_notifications) if Account.current.cloned_instance_sync_completed?
end
