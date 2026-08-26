# frozen_string_literal: true

module Seeds
  module Helpers
    module CommonItilEmailNotifications
      extend self

      def service_request_approval_notification(account_id, workspace_id)
        {
          notification_type: ::Itil::EmailNotification::SERVICE_REQUEST_APPROVAL,
          account_id: account_id,
          requester_notification: false,
          agent_notification: true,
          agent_template: '<p>Hi {{approval.member.name}},<br /><br />A new {{ticket.ticket_type | downcase}} has been submitted for your approval.<br /><br />
                        <b>Request summary</b><br /><br /><b>{{ticket.subject}} (#{{ticket.id}})</b><br />
                        <ul>
                        <li><b>Client:</b> {{ticket.workspace.name}}</li>
                        <li><b>Contact:</b> {{ticket.requester.name}}</li>
                        <li><b>Service requested for:</b> {{ticket.service_requested_for}}</li>
                        <li><b>Priority:</b> {{ticket.priority}}</li>
                        <li><b>Status:</b> {{ticket.status}}</li>
                        </ul>
                        For the approval link, <a href="{{approval.portal_url}}"><b>click here</b></a>.<br /><br />
                        To see the complete request, <a href="{{ticket.public_url}}"><b>click here</b></a>.<br /><br />
                        Regards,<br />{{service_desk_name}}</p>',
          agent_subject_template: 'Request for approval: [#{{ticket.id}}] {{ticket.subject}}',
          workspace_id: workspace_id,
          options: {'email_approval': true}
        }
      end

      def service_request_approved_or_rejected_notification(account_id, workspace_id)
        {
          notification_type: ::Itil::EmailNotification::SERVICE_REQUEST_APPROVED_OR_REJECTED,
          account_id: account_id,
          requester_notification: true,
          agent_notification: true,
          requester_template: '<p>Hi,<br /><br />The {{ticket.ticket_type | downcase}} <b>{{ticket.subject}}</b> (<a href="{{ticket.url}}">#{{ticket.id}}</a>) has been {{service_request_approval | downcase}} by {{approval.agent.name}}.<br /><br />For more notes and updates, click here:<br />{{ticket.url}}<br /><br />Regards,<br />{{service_desk_name}} support team</p>',
          requester_subject_template: '{{ticket.ticket_type}} {{service_request_approval | downcase}}: [#{{ticket.id}}] {{ticket.subject}}',
          agent_template: '<p>Hi,<br /><br />The {{ticket.ticket_type | downcase}} <b>{{ticket.subject}}</b> (<a href="{{ticket.url}}">#{{ticket.id}}</a>) has been {{service_request_approval | downcase}} by {{approval.agent.name}}.<br /><br />For more notes and updates, click here:<br />{{ticket.url}}<br /><br />Regards,<br />{{service_desk_name}}</p>',
          agent_subject_template: '{{ticket.ticket_type}} {{service_request_approval | downcase}}: [#{{ticket.id}}] {{ticket.subject}}',
          workspace_id: workspace_id
        }
      end

      def service_request_approved_or_rejected_cc_notification(account_id, workspace_id)
        {
          notification_type: ::EmailNotification::SERVICE_REQUEST_APPROVED_OR_REJECTED_CC,
          account_id: account_id,
          requester_notification: false,
          agent_notification: false,
          requester_template: '<p>Hi,<br /><br />The {{ticket.ticket_type | downcase}} shared with you has been {{service_request_approval | downcase}} by {{approval.agent.name}}.<br /><br />
                        <ul>
                        <li><b>Ticket</b>: <a href="{{ticket.url}}">#{{ticket.id}}</a> <b>{{ticket.subject}}</b></li>
                        <li><b>Description</b>: {{ticket.description}}</li>
                        <li><b>Contact</b>: {{ticket.requester.name}}</li>
                        <li><b>Client</b>: {{ticket.workspace.name}}</li>
                        </ul><br />
                        To view the status of the ticket or add comments, visit {{ticket.public_url}}.<br /><br />Regards,<br />{{service_desk_name}} support team</p>',
          requester_subject_template: '{{ticket.ticket_type}} {{service_request_approval | downcase}}: [#{{ticket.id}}] {{ticket.subject}}',
          workspace_id: workspace_id
        }
      end

      def requested_item_stage_change_cc_notification(account_id, workspace_id)
        {
          notification_type: ::EmailNotification::REQUESTED_ITEM_STAGE_CHANGE_CC,
          account_id: account_id,
          requester_notification: false,
          agent_notification: false,
          requester_template: '<p>Hi,<br /><br />{{items_list}} is now <b>{{stage}}</b> in the ticket shared with you.<br /><br />Ticket: <a href="{{ticket.url}}">#{{ticket.id}}</a> {{ticket.subject}}<br /><br />{{cancel_reason}}<br /><br />To view the status of your ticket or add comments, visit {{ticket.url}}.<br /><br />Regards,<br />{{service_desk_name}} support team</p>',
          requester_subject_template: 'Item {{stage}}: [#{{ticket.id}}] {{ticket.subject}}',
          workspace_id: workspace_id
        }
      end

      def requested_item_stage_change_requester_notification(account_id, workspace_id)
        {
          notification_type: ::Itil::EmailNotification::REQUESTED_ITEM_STAGE_CHANGE,
          account_id: account_id,
          requester_notification: true,
          agent_notification: false,
          requester_template: '<p>Hi {{ticket.requester.name}},<br /><br />{{items_list}} is now <b>{{stage}}</b>.<br /><br />{{cancel_reason}}To view the status of your ticket or add comments, visit {{ticket.url}}.<br /><br />Regards,<br />{{service_desk_name}} support team</p>',
          requester_subject_template: 'Item {{stage}}: [#{{ticket.id}}] {{ticket.subject}}',
          workspace_id: workspace_id,
          version: 2
        }
      end

      def common_service_catalog_notifications(workspace_id, current_account)
        account_id = current_account.id

        [
          service_request_approval_notification(account_id, workspace_id),
          service_request_approved_or_rejected_notification(account_id, workspace_id),
          service_request_approved_or_rejected_cc_notification(account_id, workspace_id),
          requested_item_stage_change_requester_notification(account_id, workspace_id),
          requested_item_stage_change_cc_notification(account_id, workspace_id)
        ]
      end
    end
  end
end
