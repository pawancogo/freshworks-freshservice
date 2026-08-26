# frozen_string_literal: true
module Seeds
  module Account
    module Msp
      class EmailNotifications < Seeds::BaseFixture
        def seed
          seed_global_notifications
        end

        def seed_itil_email_notifications(workspace_id = nil)
          workspace_id ||= global_workspace_id
          # Get common service catalog notifications from helper
          notifications = Seeds::Helpers::CommonItilEmailNotifications.common_service_catalog_notifications(
            workspace_id,
            current_account
          )

          Itil::EmailNotification.seed_many(:account_id, :workspace_id, :notification_type, notifications)
        end

        private

        def seed_global_notifications
          seed_ticket_notifications
          seed_task_notifications
          seed_user_notifications
          seed_itil_email_notifications if current_account.features_included?(:service_catalog)
        end

        def global_workspace_id
          @global_workspace ||= current_account.global_workspace_from_cache.display_id
        end

        def seed_ticket_notifications
          account = current_account
          Itil::EmailNotification.seed_many(:account_id, :notification_type, [
            {
              notification_type: EmailNotification::NEW_TICKET,
              account_id: account.id,
              workspace_id: global_workspace_id,
              requester_notification: true,
              agent_notification: true,
              agent_template: '<p>Hi,<br /><br />A new {{ticket.ticket_type | downcase}} has been created for your client <strong>{{ticket.client.name}}</strong>.<br /><br />You can track and respond to the {{ticket.ticket_type | downcase}} here: {{ticket.url}}<br /><br />Regards,<br />{{service_desk_name}}</p>',
              requester_template: '<p>Hi {{ticket.contact.name}},<br /><br />We’ve received your request and a ticket has been created. A support representative will respond to you soon.<br />{{ticket.request_summary}}<br />To view the status of the ticket or add comments, visit:<br />{{ticket.url}}<br /><br />Thank you for your patience.<br /><br />Sincerely,<br />{{service_desk_name}} support team</p>',
              requester_subject_template: 'Ticket received: {{ticket.id}} {{ticket.subject}}',
              agent_subject_template: 'New {{ticket.ticket_type | downcase}} created: {{ticket.subject}}'
            },
            {
              notification_type: EmailNotification::TICKET_CLOSED,
              account_id: account.id,
              requester_notification: true,
              agent_notification: false,
              workspace_id: global_workspace_id,
              requester_template: '<p>Hi {{ticket.contact.name}},<br /><br />Your ticket with the subject <strong>{{ticket.subject}}</strong> is closed.<br /><br />Ticket URL: {{ticket.url}}<br /><br />We hope the ticket was resolved to your satisfaction. If you feel the ticket should not be closed, or if the ticket has not been resolved, please reply to this email.<br /><br />Sincerely,<br />{{service_desk_name}} support team</p>',
              requester_subject_template: 'Ticket closed: {{ticket.subject}}'
            },
            {
              notification_type: EmailNotification::TICKET_RESOLVED,
              account_id: account.id,
              requester_notification: true,
              agent_notification: false,
              workspace_id: global_workspace_id,
              requester_template: '<p>Hi {{ticket.contact.name}},<br /><br />Our support rep has indicated that your ticket is resolved.<br /><br />Ticket URL: {{ticket.url}}<br /><br />If you believe the ticket has not been resolved, please reply to this email to automatically reopen the ticket.<br /><br />Sincerely,<br />{{service_desk_name}} support team</p>',
              requester_subject_template: 'Ticket resolved: {{ticket.subject}}'
            },
            {
              notification_type: EmailNotification::COMMENTED_BY_AGENT,
              account_id: account.id,
              requester_notification: true,
              workspace_id: global_workspace_id,
              agent_notification: false,
              requester_template: '<p>Hi {{ticket.contact.name}},<br /><br /><strong>{{comment.commenter.name}}</strong> added a comment on your ticket.<br /><br />{{comment.body}}<br /><br />You can check out the ticket here: {{ticket.url}}<br /><br />You can also reply to this email to add your comment.<br /><br />Sincerely,<br />{{service_desk_name}} support team</p>',
              requester_subject_template: 'Ticket updated: {{ticket.subject}}'
            },
            {
              notification_type: EmailNotification::TICKET_ASSIGNED_TO_AGENT,
              account_id: account.id,
              requester_notification: false,
              workspace_id: global_workspace_id,
              agent_notification: true,
              agent_template: '<p>Hi {{ticket.agent.name}},<br /><br />A new {{ticket.ticket_type | downcase}} from the client <strong>{{ticket.client.name}}</strong> has been assigned to you.<br /><br />Check it out:<br />{{ticket.url}}<br /><br />More details:<br /><ul><li><strong>Subject:</strong> {{ticket.subject}}</li><li><strong>Description:</strong> {{ticket.description}}</li></ul><br />Regards,<br />{{service_desk_name}}</p>',
              agent_subject_template: '{{ticket.ticket_type}} assigned: {{ticket.subject}}'
            },
            {
              notification_type: EmailNotification::TICKET_ASSIGNED_TO_GROUP,
              account_id: account.id,
              requester_notification: false,
              workspace_id: global_workspace_id,
              agent_notification: true,
              agent_template: '<p>Hi,<br /><br />A new {{ticket.ticket_type | downcase}} from the client <strong>{{ticket.client.name}}</strong> has been assigned to your {{ticket.group.name}} group.<br /><br />Check it out:<br />{{ticket.url}}<br /><br />More details:<br /><ul><li><strong>Subject:</strong> {{ticket.subject}}</li><li><strong>Description:</strong> {{ticket.description}}</li></ul><br />Regards,<br />{{service_desk_name}}</p>',
              agent_subject_template: 'Assigned to group: {{ticket.subject}}'
            },
            {
              notification_type: EmailNotification::TICKET_UNATTENDED_IN_GROUP,
              account_id: account.id,
              workspace_id: global_workspace_id,
              requester_notification: false,
              agent_notification: true,
              agent_template: '<p>Hi {{agent.name}},<br /><br />A new {{ticket.ticket_type | downcase}} in the {{ticket.group.name}} group has remained unassigned for more than <strong>{{ticket.group.assign_time_mins}}</strong> minutes.<br /><br />{{ticket.ticket_type}} details:<br /><ul><li><strong>Subject:</strong> {{ticket.subject}}</li><li><strong>Description:</strong> {{ticket.description}}</li><li><strong>Client:</strong> {{ticket.client.name}}</li></ul><br />This is an escalation email for the {{ticket.group.name}} group in {{service_desk_name}}.<br />{{ticket.url}}</p>',
              agent_subject_template: 'Unattended {{ticket.ticket_type | downcase}}: {{ticket.subject}}'
            },
            {
              notification_type: Itil::EmailNotification::NOTE_ADDED_NOTIFICATION_FOR_TICKETS,
              account_id: account.id,
              workspace_id: global_workspace_id,
              requester_notification: false,
              agent_notification: true,
              agent_template: '<p>Hi,</p><br />
                    <p>{{current_user_name}} added a note and wants you to have a look.</p><br />
                    <p>{{note_body}}</p><br />
                    <p>More details:</p><br />
                    <ul>
                      <li><strong>{{ticket.ticket_type}} URL:</strong> {{ticket.url}}</li>
                      <li><strong>Subject:</strong> {{ticket.subject}}</li>
                      <li><strong>Contact:</strong> {{ticket.contact.name}} ({{ticket.from_email}})</li>
                      <li><strong>Client:</strong> {{ticket.client.name}}</li>
                    </ul><br /><br />
                    <p>Regards,<br />{{service_desk_name}}</p>',
              agent_subject_template: 'Re: {{ticket.subject}}',
              version: 2
            },
            {
              notification_type: EmailNotification::REPLIED_BY_REQUESTER,
              account_id: account.id,
              workspace_id: global_workspace_id,
              requester_notification: false,
              agent_notification: true,
              agent_template: '<p>Hi {{ticket.agent.name}},</p><br/><p>Your contact has responded to the {{ticket.ticket_type | downcase}}:</p><p>{{comment.body}}</p><br/><p>More details:</p><ul><li><strong>Client:</strong> {{ticket.client.name}}</li><li><strong>Subject:</strong> {{ticket.subject}}</li><li><strong>Ticket URL:</strong> {{ticket.url}}</li></ul><br/><p>Regards,<br/>{{service_desk_name}}</p>',
              agent_subject_template: "New reply received: {{ticket.subject}}"
            },
            {
              notification_type: EmailNotification::RESOLUTION_TIME_SLA_VIOLATION,
              account_id: account.id,
              workspace_id: global_workspace_id,
              requester_notification: false,
              agent_notification: true,
              agent_template: '<p>Hi,</p><br/><p>{{ticket.ticket_type}} #{{ticket.id}} has not been resolved yet. As per SLA, the {{ticket.ticket_type | downcase}}\'s due-by time is <strong>{{ticket.due_by_hrs}}</strong>.</p><br/><p>{{ticket.ticket_type}} details:</p><ul><li><strong>Subject:</strong> {{ticket.subject}}</li><li><strong>Contact:</strong> {{ticket.contact.email}}</li><li><strong>Client:</strong> {{ticket.client.name}}</li></ul><br/><p>This is an escalation email from {{service_desk_name}}.<br/>{{ticket.service_desk_url}}</p>',
              agent_subject_template: 'Notification about resolution time SLA: Ticket [#{{ticket.id}}] due {{escalation_time}}'
            },
            {
              notification_type: EmailNotification::FIRST_RESPONSE_SLA_VIOLATION,
              account_id: account.id,
              workspace_id: global_workspace_id,
              requester_notification: false,
              agent_notification: true,
              agent_template: '<p>Hi,</p><br/><p>There has been no response from the service desk for {{ticket.ticket_type}} ID #{{ticket.id}}. As per SLA, the first response time is by <strong>{{ticket.fr_due_by_hrs}}</strong>.</p><br/><p>{{ticket.ticket_type}} details:</p><ul><li><strong>Subject:</strong> {{ticket.subject}}</li><li><strong>Contact:</strong> {{ticket.contact.email}}</li><li><strong>Client:</strong> {{ticket.client.name}}</li></ul><br/><p>This is an escalation email from {{service_desk_name}}.<br/>{{ticket.service_desk_url}}</p>',
              agent_subject_template: 'Notification about response time SLA: {{ticket.ticket_type}}[#{{ticket.id}}] due {{escalation_time}}'
            },
            {
              notification_type: Itil::EmailNotification::ADDED_AS_WATCHER,
              account_id: account.id,
              workspace_id: global_workspace_id,
              requester_notification: false,
              agent_notification: true,
              agent_template: '<p>Hi {{watcher_name}},</p><br>
                    <p>{{agent_name}} added you as a watcher of this {{ticket.ticket_type | downcase}}.</p><br>
                    <ul>
                      <li><strong>{{ticket.ticket_type}}:</strong> <a href="{{ticket.url}}">#{{ticket.id}} {{ticket.subject}}</a></li>
                      <li><strong>Contact:</strong> {{ticket.contact.name}} ({{ticket.contact.email}})</li>
                      <li><strong>Client:</strong> {{ticket.client.name}}</li>
                    </ul>
                    <div><br></div><br>
                    <p>---------- {{ticket.ticket_type}} description ----------</p>
                    <p><br>{{ticket.description}}</p>
                    <p><br>---------- ---------- ---------</p><br>
                    <p><a href="{{unsubscribe_url}}">Stop watching this {{ticket.ticket_type}}</a></p>
                    <p><br></p><br>
                    <p>Regards,<br>{{service_desk_name}}</p>',
              agent_subject_template: 'Added as watcher of [#{{ticket.id}}] {{ticket.subject}}',
              version: 2
            },
            {
              notification_type: Itil::EmailNotification::REMOVED_AS_WATCHER,
              account_id: account.id,
              workspace_id: global_workspace_id,
              requester_notification: false,
              agent_notification: true,
              agent_template: '<p>Hi {{watcher_name}},</p><br/><p>You’ve been removed as a watcher from {{ticket.ticket_type | downcase}}.</p><br/><ul><li><strong>{{ticket.ticket_type}}:</strong> <a href="{{ticket.url}}">#{{ticket.id}} {{ticket.subject}}</a></li><li><strong>Contact:</strong> {{ticket.contact.name}} ({{ticket.contact.email}})</li><li><strong>Client:</strong> {{ticket.client.name}}</li></ul><br/><p>Regards,<br/>{{service_desk_name}}</p>',
              agent_subject_template: "Removed as watcher from [{{ticket.id}}] {{ticket.subject}}",
              version: 2
            },
            {
              notification_type: Itil::EmailNotification::TICKET_TASK_DEPENDENCY_MODIFICATION,
              account_id: account.id,
              workspace_id: global_workspace_id,
              requester_notification: false,
              agent_notification: false,
              agent_template: '<p>Hi,</p><br/><p>The task dependency setting is now <strong>{{ticket.task_dependency_status}}</strong> for your ticket.</p><br/><ul><li><strong>Ticket subject:</strong> {{ticket.subject}} (#{{ticket.id}})</li><li><strong>Client:</strong> {{ticket.client.name}}</li></ul><br/><p>To see more details about this ticket, click the link:<br/>{{ticket.url}}</p><br/><p>Regards,<br/>{{service_desk_name}}</p>',
              agent_subject_template: "Task dependency updated for [\#{{ticket.id}}] {{ticket.subject}}",
              version: 2
            },
            {
              notification_type: EmailNotification::TICKET_RESOLVED_CC,
              account_id: account.id,
              workspace_id: global_workspace_id,
              requester_notification: false,
              agent_notification: false,
              requester_template: '<p>Hi,</p><br/><p>A ticket shared with you has been resolved.</p><br/><ul><li><strong>Ticket:</strong> {{ticket.id}} ({{ticket.subject}})</li><li><strong>Description:</strong> {{ticket.description}}</li><li><strong>Contact:</strong> {{ticket.contact.name}}</li><li><strong>Agent:</strong> {{ticket.agent.name}}</li></ul><br/><p>To view the status of the ticket or add comments, visit<br/>{{ticket.public_url}}</p><br/><p>Regards,<br/>{{service_desk_name}} support team</p>',
              requester_subject_template: 'Ticket resolved: {{ticket.subject}}'
            },
            {
              notification_type: EmailNotification::TICKET_CLOSED_CC,
              account_id: account.id,
              workspace_id: global_workspace_id,
              requester_notification: false,
              agent_notification: false,
              requester_template: '<p>Hi,</p><br/><p>A ticket shared with you has been closed.</p><br/><ul><li><strong>Ticket:</strong> {{ticket.id}} ({{ticket.subject}})</li><li><strong>Description:</strong> {{ticket.description}}</li><li><strong>Contact:</strong> {{ticket.contact.name}}</li><li><strong>Agent:</strong> {{ticket.agent.name}}</li></ul><br/><p>To view the status of the ticket or add comments, visit<br/>{{ticket.public_url}}</p><br/><p>Regards,<br/>{{service_desk_name}} support team</p>',
              requester_subject_template: 'Ticket closed: {{ticket.subject}}'
            },
            {
              notification_type: EmailNotification::PUBLIC_NOTE_CC,
              workspace_id: global_workspace_id,
              account_id: account.id,
              requester_notification: true,
              agent_notification: false,
              requester_template: '<p>Hi,</p><br/><p>There is a new comment in the ticket submitted by {{ticket.contact.name}} to {{service_desk_name}}.</p><br/><ul><li><strong>Comment added by:</strong> {{comment.commenter.name}}</li><li><strong>Comment:</strong> {{comment.body}}</li></ul><br/><p>To view the status of the ticket or add comments, visit<br/>{{ticket.public_url}}</p><br/><p>Regards,<br/>{{service_desk_name}} support team</p>',
              requester_subject_template: "New comment: [\#{{ticket.id}}] {{ticket.subject}}",
              version: 2
            },
            {
              notification_type: EmailNotification::TICKET_SHARED_CC,
              account_id: account.id,
              workspace_id: global_workspace_id,
              requester_notification: false,
              agent_notification: false,
              requester_template: '<p>Hi,</p><br/><p>{{sharer_name}} shared a ticket with you:</p><br/><ul><li><strong>Ticket:</strong> {{ticket.id}} - {{ticket.subject}}</li><li><strong>Description:</strong> {{ticket.description}}</li><li><strong>Contact:</strong> {{ticket.contact.name}}</li></ul><br/><p>To view the status of the ticket or add comments, visit<br/>{{ticket.public_url}}</p><br/><p>Regards,<br/>{{service_desk_name}} support team</p>',
              requester_subject_template: 'Ticket shared with you: [{{ticket.id}}] {{ticket.subject}}'
            },
            {
              notification_type: EmailNotification::NEW_TICKET_CC,
              account_id: account.id,
              workspace_id: global_workspace_id,
              requester_notification: true,
              agent_notification: false,
              requester_template: '<p>Hi,</p><br>
                    <p>{{ticket.contact.name}} submitted a new ticket to {{service_desk_name}} and requested that we copy you.</p><br>
                    <p>Ticket description:<br>{{ticket.description}}</p><br>
                    <p>To view the status of the ticket or add comments, visit:<br>{{ticket.public_url}}</p><br>
                    <p>Regards,<br>{{service_desk_name}} support team</p>',
              requester_subject_template: "Added as CC: [{{ticket.id}}] {{ticket.subject}}",
              version: 2
            },
            {
              notification_type: EmailNotification::DEFAULT_REPLY_TEMPLATE,
              account_id: account.id,
              workspace_id: global_workspace_id,
              requester_notification: true,
              agent_notification: false,
              requester_template: "<p>Hi {{ticket.contact.name}},</p><br/><p>Ticket: <a href='{{ticket.url}}'>{{ticket.url}}</a></p>",
              requester_subject_template: "{{ticket.subject}}"
            }
          ])
        end

        def seed_task_notifications
          account = current_account
          Itil::EmailNotification.seed_many(:account_id, :notification_type, [
            {
              notification_type: Itil::EmailNotification::TASK_ASSIGNED_TO_AGENT,
              account_id: account.id,
              workspace_id: global_workspace_id,
              requester_notification: false,
              agent_notification: true,
              agent_template: '<p>Hi {{task.agent.name}},</p><br>
                    <p>A new task #{{task.id}} <strong>{{task.title}}</strong> has been assigned to you.</p><br>
                    <ul>
                      <li><strong>Task description:</strong> {{task.description}}</li>
                      <li><strong>Client:</strong> {{task.client.name}}</li>
                    </ul><br>
                    <p>To see more details about the task, click the link:<br>{{task.url}}</p><p><br></p><br>
                    <p>Regards,<br>{{service_desk_name}}</p>',
              agent_subject_template: "Task assigned to you",
              version: 2
            },
            {
              notification_type: Itil::EmailNotification::TASK_REASSIGNED_TO_AGENT,
              account_id: account.id,
              workspace_id: global_workspace_id,
              requester_notification: false,
              agent_notification: true,
              agent_template: '<p>Hi,<br /><br />
                    Your task #{{task.id}} <strong>{{task.title}}</strong> has been reassigned to a different agent.<br /><br />
                    This task belongs to the client {{task.client.name}}.<br /><br />
                    To see more details about the task, click the link:<br />
                    {{task.url}}<br /><br />
                    Regards,<br />
                    {{service_desk_name}}</p>',
              agent_subject_template: 'Your task has been reassigned',
              version: 2
            },
            {
              notification_type: Itil::EmailNotification::TASK_RESCHEDULED,
              account_id: account.id,
              workspace_id: global_workspace_id,
              requester_notification: false,
              agent_notification: true,
              agent_template: '<p>Hi,<br /><br />
                    Your task #{{task.id}} <strong>{{task.title}}</strong> has been rescheduled to a different time.<br /><br />
                    <ul>
                      <li><strong>Description:</strong> {{task.description}}</li>
                      <li><strong>Due by:</strong> {{task.due_date}}</li>
                      <li><strong>Client:</strong> {{task.client.name}}</li>
                    </ul><br />
                    To see more details about the task, click the link:<br />
                    {{task.url}}<br /><br />
                    Regards,<br />
                    {{service_desk_name}}</p>',
              agent_subject_template: 'Task rescheduled',
              version: 2
            },
            {
              notification_type: Itil::EmailNotification::TASK_CLOSED,
              account_id: account.id,
              workspace_id: global_workspace_id,
              requester_notification: false,
              agent_notification: true,
              agent_template: '<p>Hi,<br /><br />
                    Your task #{{task.id}} <strong>{{task.title}}</strong> has been closed.<br /><br />
                    This task belongs to the client {{task.client.name}}.<br /><br />
                    To see more details about the task, click the link:<br />
                    {{task.url}}<br /><br />
                    Regards,<br />
                    {{service_desk_name}}</p>',
              agent_subject_template: 'Task closed',
              version: 2
            },
            {
              notification_type: Itil::EmailNotification::TASK_REMINDER_MAIL,
              account_id: account.id,
              workspace_id: global_workspace_id,
              requester_notification: false,
              agent_notification: true,
              agent_template: '<p>Hi,<br /><br />
                    Your task #{{task.id}} <strong>{{task.title}}</strong> is due by <strong>{{task.due_date}}</strong>.<br /><br />
                    <ul>
                      <li><strong>Description:</strong> {{task.description}}</li>
                      <li><strong>Due by:</strong> {{task.due_date}}</li>
                      <li><strong>Client:</strong> {{task.client.name}}</li>
                    </ul><br />
                    To see more details about the task, click the link:<br />
                    {{task.url}}<br /><br />
                    Regards,<br />
                    {{service_desk_name}}</p>',
              agent_subject_template: 'Task reminder',
              version: 2
            },
            {
              notification_type: EmailNotification::TASK_ASSIGNED_TO_GROUP,
              account_id: account.id,
              workspace_id: global_workspace_id,
              requester_notification: false,
              agent_notification: true,
              agent_template: '<p>Hi,<br><br>
                    A new task #{{task.id}} <strong>{{task.title}}</strong> has been assigned to your {{task.group.name}} group.<br><br>
                    This task belongs to the client {{task.client.name}}.<br><br>
                    Access the task here:<br>
                    {{task.url}}<br><br>
                    Description: {{task.description}}<br><br><br>
                    Regards,<br>
                    {{service_desk_name}}</p>',
              agent_subject_template: "Task assigned to your group",
              version: 2
            },
            {
              notification_type: Itil::EmailNotification::TASK_STATUS_MODIFICATION,
              account_id: account.id,
              workspace_id: global_workspace_id,
              requester_notification: false,
              agent_notification: false,
              agent_template: '<p>Hi,<br /><br />
                    The status of your task #{{task.id}} <strong>{{task.title}}</strong> has been updated.<br /><br />
                    This task belongs to the client {{task.client.name}}.<br /><br />
                    To see more details about the task, click the link:<br />
                    {{task.url}}<br /><br />
                    Regards,<br />
                    {{service_desk_name}}</p>',
              agent_subject_template: "Task status updated",
              version: 2
            }
          ])
        end

        def seed_user_notifications
          account = current_account
          Itil::EmailNotification.seed_many(:account_id, :notification_type, [
            {
              notification_type: EmailNotification::USER_ACTIVATION,
              account_id: account.id,
              workspace_id: global_workspace_id,
              requester_notification: true,
              agent_notification: true,
              agent_template: '<p>Hi {{agent.name_for_email}},<br /><br />Click the URL below to activate your {{service_desk_name}} account:<br /><br />{{activation_url}}<br /><br />If this URL doesn’t work, try pasting it in your browser. If you continue to have problems, feel free to contact us.<br /><br />Regards,<br />{{service_desk_name}}</p>',
              requester_template: '<p>Hi {{contact.name_for_email}},<br /><br />Click the URL below to activate your {{service_desk_name}} account:<br /><br />{{activation_url}}<br /><br />If this URL doesn’t work, try pasting it in your browser. If you continue to have problems, feel free to contact us.<br /><br />Regards,<br />{{service_desk_name}}</p>',
              requester_subject_template: "Activate your {{service_desk_name}} account",
              agent_subject_template: "Activate your {{service_desk_name}} account"
            },
            {
              notification_type: EmailNotification::PORTAL_ACCESS_MODIFIED,
              account_id: account.id,
              workspace_id: global_workspace_id,
              requester_notification: true,
              agent_notification: true,
              agent_template: '<p>Hi {{agent.name_for_email}},<br /><br />
                    Your service desk <strong>{{service_desk_name}}</strong> is now accessible from the URL {{service_desk_url}}.<br /><br />
                    The service desk’s previous URL is no longer usable.<br /><br />
                    If the new URL doesn’t work, try pasting it in your browser. If you continue to have problems, feel free to contact us.<br /><br />
                    Regards,<br />
                    {{service_desk_name}}</p>',
              requester_template: '<p>Hi {{contact.name_for_email}},<br /><br />
                      Your service desk <strong>{{service_desk_name}}</strong> is now accessible from the URL {{service_desk_url}}.<br /><br />
                      The service desk’s previous URL is no longer usable.<br /><br />
                      If the new URL doesn’t work, try pasting it in your browser. If you continue to have problems, feel free to contact us.<br /><br />
                      Regards,<br />
                      {{service_desk_name}}</p>',
              requester_subject_template: "Service desk portal updated to {{service_desk_name}} ({{service_desk_url}})",
              agent_subject_template: "Service desk portal updated to {{service_desk_name}} ({{service_desk_url}})"
            },
            {
              notification_type: EmailNotification::PORTAL_ACCESS_REMOVED,
              account_id: account.id,
              workspace_id: global_workspace_id,
              requester_notification: true,
              agent_notification: true,
              agent_template: '<p>Hi {{agent.name_for_email}},<br /><br />
                    You can no longer access the service desk <strong>{{service_desk_name}}</strong> ({{service_desk_url}}).<br /><br />
                    Reach out to the admin for more details.<br /><br />
                    Regards,<br />
                    {{service_desk_name}}</p>',
              requester_template: '<p>Hi {{contact.name_for_email}},<br /><br />
                    You can no longer access the service desk <strong>{{service_desk_name}}</strong> ({{service_desk_url}}).<br /><br />
                    Reach out to the admin for more details.<br /><br />
                    Regards,<br />
                    {{service_desk_name}}</p>',
              requester_subject_template: "Access to service desk {{service_desk_name}} removed",
              agent_subject_template: "Access to service desk {{service_desk_name}} removed"
            },
            {
              notification_type: EmailNotification::AGENT_API_KEY_ENABLED,
              account_id: account.id,
              workspace_id: global_workspace_id,
              requester_notification: false,
              agent_notification: true,
              agent_template: '<p>Hi {{agent.name_for_email}},<br /><br />
                    The API key for your account {{agent.email}} has been <strong>enabled</strong>. You can access it from your profile settings.<br /><br />
                    Regards,<br />
                    {{service_desk_name}}</p>',
              agent_subject_template: 'API key enabled in {{service_desk_name}}'
            },
            {
              notification_type: EmailNotification::AGENT_API_KEY_DISABLED,
              account_id: account.id,
              workspace_id: global_workspace_id,
              requester_notification: false,
              agent_notification: true,
              agent_template: '<p>Hi {{agent.name_for_email}},<br /><br />
                    The API key for your account {{agent.email}} has been <strong>disabled</strong>. All subsequent API calls made with this key will fail. To enable the API key, reach out to your administrator.<br /><br />
                    Regards,<br />
                    {{service_desk_name}}</p>',
              agent_subject_template: 'API key disabled in {{service_desk_name}}'
            },
            {
              notification_type: EmailNotification::USER_INVITATION_FRESHID,
              account_id: account.id,
              workspace_id: global_workspace_id,
              requester_notification: true,
              agent_notification: true,
              agent_template: '<p>Hi {{agent.name_for_email}},<br /><br />
                    Your <strong>{{service_desk_name}}</strong> account has been created. You can now track open tickets, resolve them, and even raise tickets on your contacts’ behalf from this portal.<br /><br />
                    Your account: <a href="{{service_desk_url}}">{{service_desk_url}}</a><br /><br />
                    If this URL doesn’t work, try pasting it in your browser. If you continue to have problems, feel free to contact us.<br /><br />
                    Regards,<br />
                    {{service_desk_name}}</p>',
              requester_template: '<p>Hi {{contact.name_for_email}},<br /><br />
                      Your <strong>{{service_desk_name}}</strong> account has been created. You can now raise tickets from this portal.<br /><br />
                      Your account: <a href="{{service_desk_url}}">{{service_desk_url}}</a><br /><br />
                      If this URL doesn’t work, try pasting it in your browser. If you continue to have problems, feel free to contact us.<br /><br />
                      Regards,<br />
                      {{service_desk_name}}</p>',
              requester_subject_template: "You’re invited to {{service_desk_name}}",
              agent_subject_template: "You’re invited to {{service_desk_name}}"
            }
          ])
        end
      end
    end
  end
end
