# frozen_string_literal: true
module Seeds
  module Workspace
    module Itsm
      class EmailNotifications < Seeds::BaseFixture
        def seed
          seed_email_notifications
        end

        # Shared with Erm::Migrate::ItsmTicketXlaPolicy (+post_execute!+) when +itsm_ticket_xla_policy+ is enabled.
        def self.xla_score_breached_notification_row(account_id:, workspace_id:)
          {
            notification_type: EmailNotification::TICKET_XLA_SCORE_BREACHED,
            account_id: account_id,
            requester_notification: false,
            agent_notification: true,
            agent_template: '<p>Hi,</p><p>Ticket #{{ticket.id}} has breached its XLA threshold and needs attention.</p><p><b>Current status</b></p><ul><li>XLA score: {{ticket.xla_score}}</li><li>XLA status: {{ticket.xla_status}}</li></ul><p><b>Ticket details</b></p><ul><li>Subject: {{ticket.subject}}</li><li>Requester: {{ticket.requester.email}}</li><li>Assigned to: {{ticket.agent.name}}</li><li>SLA due by: {{ticket.due_by_hrs}}</li></ul><p>Please review the ticket and take the necessary action to prevent further impact.</p><p><b>View ticket</b><br />{{ticket.url}}<br /><b>View on mobile</b><br />{{mobile_url}}</p><p>{{helpdesk_name}}</p>',
            agent_subject_template: 'XLA breach: Ticket #{{ticket.id}} needs attention',
            workspace_id: workspace_id
          }
        end

        private

        def seed_email_notifications

          workspace_id = Current.workspace_creation_seeding[:workspace_id]
          account = ::Account.current

          email_notifications = [
            {
              notification_type: EmailNotification::NEW_TICKET,
              account_id: account.id, requester_notification: true,
              agent_notification: false,
              agent_template: '<p>Hi,<br /><br />A new {{ticket.ticket_type | downcase}} has been created. <br />You may view and respond to the {{ticket.ticket_type | downcase}} here {{ticket.url}}<br /><br />Regards,<br />{{service_desk_name}}<br /><br />{{mobile_url}}</p>',
              requester_template: '<p>Dear {{ticket.requester.name}},<br /><br />We would like to acknowledge that we have received your request and a ticket has been created.<br />A support representative will be reviewing your request and will send you a personal response.(usually within 24 hours).<br />{{ticket.request_summary}}<br />To view the status of the ticket or add comments, please visit <br />{{ticket.url}}<br /><br />Thank you for your patience.<br /><br />Sincerely,<br />{{service_desk_name}} Support Team<br /><br />{{mobile_url}}</p>',
              requester_subject_template: 'Ticket Received - {{ticket.subject}} {{ticket.id}}',
              agent_subject_template: "New {{ticket.ticket_type | downcase}} has been created - {{ticket.subject}}",
              workspace_id: workspace_id
            },
            { notification_type: EmailNotification::TICKET_ASSIGNED_TO_GROUP,
              account_id: account.id, requester_notification: false,
              agent_notification: true,
              agent_template: '<p>Hi<br /><br />A new {{ticket.ticket_type | downcase}} has been assigned to your group "{{ticket.group.name}}". Please follow the link below to view the {{ticket.ticket_type | downcase}}.<br /><br />{{ticket.subject}}<br />{{ticket.description}}<br />{{ticket.url}}</p>',
              agent_subject_template: "Assigned to Group - {{ticket.subject}}",
              workspace_id: workspace_id
            },
            { notification_type: EmailNotification::TICKET_ASSIGNED_TO_AGENT,
              account_id: account.id, requester_notification: false,
              agent_notification: true,
              agent_template: '<p>Hi {{ticket.agent.name}},<br /><br />A new {{ticket.ticket_type | downcase}} has been assigned to you. Please follow the link below to view the {{ticket.ticket_type | downcase}}.<br /><br />{{ticket.subject}}<br />{{ticket.description}}<br />{{ticket.url}}</p>',
              agent_subject_template: "{{ticket.ticket_type}} Assigned - {{ticket.subject}}",
              workspace_id: workspace_id
            },
            { notification_type: EmailNotification::COMMENTED_BY_AGENT,
              account_id: account.id, requester_notification: true,
              agent_notification: false,
              requester_template: '<p>Dear {{ticket.requester.name}},<br/><br/>There is a new comment on your ticket. You can view your ticket by visiting {{ticket.url}}<br /><br/>You can also reply to this email to add your comment.<br/><br/><b>{{comment.commenter.name}} added a note: </b>&#8211; <br/>{{comment.body}}<br/>Sincerely,<br />{{service_desk_name}} Support Team</p>',
              requester_subject_template: "Ticket Updated - {{ticket.subject}}",
              workspace_id: workspace_id
            },
            { notification_type: EmailNotification::REPLIED_BY_REQUESTER,
              account_id: account.id, requester_notification: false,
              agent_notification: true,
              agent_template: '<p>Hi {{ticket.agent.name}},<br /><br />The customer has responded to the  {{ticket.ticket_type | downcase}}.<br /><br />{{ticket.subject}}<br /><br /> {{ticket.ticket_type}} response<br />{{comment.body}}<br /><br />{{ticket.url}}</p>',
              agent_subject_template: "New Reply Received - {{ticket.subject}}",
              workspace_id: workspace_id
            },
            { notification_type: EmailNotification::TICKET_RESOLVED,
              account_id: account.id, requester_notification: true, agent_notification: false,
              requester_template: '<p>Dear {{ticket.requester.name}},<br /><br />Our Support Rep has indicated that your ticket has been Resolved. <br /><br />If you believe that the ticket has not been resolved, please reply to this email to automatically reopen the ticket.<br />If there is no response from you, we will assume that the ticket has been resolved and the ticket will be automatically closed after 48 hours.<br /><br />Sincerely,<br />{{service_desk_name}}Support Team<br />{{ticket.url}}</p>',
              requester_subject_template: "Ticket Resolved - {{ticket.subject}}",
              workspace_id: workspace_id
            },
            { notification_type: EmailNotification::TICKET_CLOSED,
              account_id: account.id, requester_notification: true, agent_notification: false,
              requester_template: '<p>Dear {{ticket.requester.name}},<br /><br />Your ticket - {{ticket.subject}} -  has been closed.<br /><br />We hope that the ticket was resolved to your satisfaction. If you feel that the ticket should not be closed or if the ticket has not been resolved, please reply to this email.<br /><br />Sincerely,<br />{{service_desk_name}} Support Team<br />{{ticket.url}}</p>',
              requester_subject_template: "Ticket Closed - {{ticket.subject}}",
              workspace_id: workspace_id
            },
            { notification_type: EmailNotification::DEFAULT_REPLY_TEMPLATE,
              account_id: account.id, requester_notification: true, agent_notification: false,
              requester_template: account.mee_reply_using_ai? ? Itil::EmailNotificationConstants::TEMPLATE_WITH_CURSOR : Itil::EmailNotificationConstants::DEFAULT_AGENT_REPLY_TEMPLATES.first,
              requester_subject_template: "{{ticket.subject}}",
              workspace_id: workspace_id
            }
          ]

          email_notifications.concat([{
                                        notification_type: EmailNotification::TICKET_UNATTENDED_IN_GROUP,
                                        account_id: account.id,
                                        requester_notification: false,
                                        agent_notification: true,
                                        agent_template: '<p>Hi {{agent.name}},<br /><br />A new {{ticket.ticket_type | downcase}} in group {{ticket.group.name}} is currently unassigned for more than {{ticket.group.assign_time_mins}} minutes.<br /><br />{{ticket.ticket_type}} Details: <br /><br />Subject - {{ticket.subject}}<br /><br />Description  - {{ticket.description}}<br /><br />This is an escalation email for the {{ticket.group.name}} group in {{service_desk_name}}<br />{{ticket.url}}</p>',
                                        agent_subject_template: "Unattended {{ticket.ticket_type | downcase}} - {{ticket.subject}}",
                                        workspace_id: workspace_id
                                      },
                                      {
                                        notification_type: EmailNotification::FIRST_RESPONSE_SLA_VIOLATION,
                                        account_id: account.id,
                                        requester_notification: false,
                                        agent_notification: true,
                                        agent_template: '<p>Hi,<br /><br />There has been no response from the service desk for a {{ticket.ticket_type}} ID #{{ticket.id}}. As per SLA, the first response time is by {{ticket.fr_due_by_hrs}}.<br /><br />{{ticket.ticket_type}} Details: <br /><br />Subject - {{ticket.subject}}<br /><br />Requestor - {{ticket.requester.email}}<br /><br />This is an escalation email from {{service_desk_name}}<br />{{ticket.url}}<br /><br />{{mobile_url}}</p>',
                                        agent_subject_template: 'Response time SLA notification - {{ticket.ticket_type}}[#{{ticket.id}}] due {{escalation_time}}',
                                        workspace_id: workspace_id
                                      },
                                      {
                                        notification_type: EmailNotification::RESOLUTION_TIME_SLA_VIOLATION,
                                        account_id: account.id,
                                        requester_notification: false,
                                        agent_notification: true,
                                        agent_template: "<p>Hi,<br /><br />{{ticket.ticket_type}} \#{{ticket.id}} has not been resolved yet. As per SLA, the {{ticket.ticket_type | downcase}}'s due by time is {{ticket.due_by_hrs}}.<br /><br />{{ticket.ticket_type}} Details: <br /><br />Subject - {{ticket.subject}}<br /><br />Requestor - {{ticket.requester.email}}<br /><br />This is an escalation email from {{service_desk_name}}<br />{{ticket.url}}<br /><br />{{mobile_url}}</p>",
                                        agent_subject_template: 'Resolution time SLA notification - Ticket[#{{ticket.id}}] due {{escalation_time}}',
                                        workspace_id: workspace_id
                                      },
                                      {
                                        notification_type: EmailNotification::TASK_RESOLUTION_TIME_OLA_VIOLATION,
                                        account_id: account.id,
                                        requester_notification: false,
                                        agent_notification: true,
                                        agent_template: "<p>Hi,<br /><br />Task \#{{task.id}} has not been resolved yet. As per OLA, the task's due by time is {{task.due_date}}.<br /><br />Task Details: <br /><br />Title - {{task.title}}<br /><br />This is an escalation email from {{service_desk_name}}<br />{{task.url}}</p>",
                                        agent_subject_template: 'Resolution time OLA notification - Task[#{{task.id}}] due {{task.due_date}}',
                                        workspace_id: workspace_id
                                      },
                                      {
                                        notification_type: EmailNotification::ADDITIONAL_EMAIL_VERIFICATION,
                                        account_id: account.id, requester_notification: true, agent_notification: false,
                                        requester_template: '<p>Hi {{contact.name}},<br/><br/>This email address ({{email}}) has been added to your
                                              {{service_desk_name}} account. Please click on the link below to verify it.
                                              <br/><br/>Verification link: {{activation_url}}<br/><br/>If the link above does not work,
                                              try copy-pasting the URL into your browser. Please get in touch with us if you need any help.
                                              <br/><br/>Thanks, <br/>{{service_desk_name}} <br/></p>',
                                                                                  requester_subject_template: '{{service_desk_name}} Email Activation',
                                        workspace_id: workspace_id
                                      },
                                      self.class.xla_score_breached_notification_row(account_id: account.id, workspace_id: workspace_id)
                                     ])
          Itil::EmailNotification.seed_many(:account_id, :notification_type, :workspace_id, email_notifications) if account.cloned_instance_sync_completed?

          return if account.er_invitation_email?
          return unless account.freshid_integration_enabled? && account.cloned_instance_sync_completed?
          Itil::EmailNotification.seed(:account_id, :workspace_id, :notification_type) do |s|
            s.notification_type = EmailNotification::USER_INVITATION_FRESHID
            s.account_id = account.id
            s.requester_notification = false
            s.agent_notification = true
            s.agent_template = Itil::EmailNotificationConstants::AGENT_INVITE_NOTIFICATION[:agent_template]
            s.agent_subject_template = Itil::EmailNotificationConstants::AGENT_INVITE_NOTIFICATION[:agent_subject_template]
            s.workspace_id = workspace_id
            # Add requester template only for Org V2 signups.
            if account.freshid_org_v2_enabled?
              s.requester_notification = true
              s.requester_template = Itil::EmailNotificationConstants::REQUESTER_INVITE_NOTIFICATION[:requester_template]
              s.requester_subject_template = Itil::EmailNotificationConstants::REQUESTER_INVITE_NOTIFICATION[:requester_subject_template]
            end
          end
        end
      end
    end
  end
end
