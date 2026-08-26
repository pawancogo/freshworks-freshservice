# frozen_string_literal: true

module Seeds
  module Workspace
    module Itsm
      class ItilEmailNotifications < Seeds::BaseFixture
        def seed
          seed_itil_email_notifications
        end

        def seed_itil_email_notifications
          account = ::Account.current
          workspace_id = Current.workspace_creation_seeding[:workspace_id]
          reply_email = ::Workspace.current.primary_email_config&.reply_email

          eml_notifications = [
            {
              notification_type: Itil::EmailNotification::PROBLEM_ASSIGNED_TO_AGENT,
              account_id: account.id,
              requester_notification: false,
              agent_notification: true,
              agent_template: '<p>Hello {{problem.agent.name}},<br /><br />A new problem (#{{problem.id}}) has been
            assigned to you. <br /><br />From: {{problem.requester.name}} {{problem.requester.email}} <br /><br />
            {{problem.subject}}{{problem.description}}<br /><br />Priority: {{problem.priority}}<br />
            Impact: {{problem.impact}}<br />Due By: {{problem.dueby}}<br /><br />Please click on the link below
            to view this problem from your account. <br />{{problem.url}}<br /><br />Regards,<br />
            {{service_desk_name}}</p>',
              agent_subject_template: "Problem Assigned - [\#{{problem.id}}] {{problem.subject}}",
              version: 2,
              workspace_id: workspace_id
            },
            {
              notification_type: Itil::EmailNotification::NEW_INCIDENT_ASSOCIATED_TO_PROBLEM,
              account_id: account.id,
              requester_notification: false,
              agent_notification: true,
              agent_template: 'Hi,<br /><br />
            A new incident (#{{incident.id}}) has been linked to your problem {{problem.subject}} (#{{problem.id}}).
            <br /><br />From: {{incident.requester.name}} {{incident.requester.email}}<br /><br />
            {{incident.subject}}<br />
            {{incident.description}}<br /><br />
            Priority: {{incident.priority}}<br />
            Group: {{incident.group.name}}<br /><br />
            Please click on the link below to view this incident from your account.<br />
            {{incident.url}}<br /><br />
            Regards,<br />
            {{service_desk_name}}',
              agent_subject_template: "New Incident Associated to Problem[\#{{problem.id}}]",
              version: 2,
              workspace_id: workspace_id
            },
            {
              notification_type: Itil::EmailNotification::INCIDENT_DETACHED_FROM_PROBLEM,
              account_id: account.id, requester_notification: false,
              agent_notification: true,
              agent_template: '<p>Hi, <br /><br />The incident (#{{incident.id}}) has been
            detached from your problem {{problem.subject}} (#{{problem.id}}).<br /><br /> Please click on the link
            below to view this problem from your account. <br />{{problem.url}}<br /><br />Regards,<br />
            {{service_desk_name}}</p>',
              agent_subject_template: "Incident Detached from Problem[\#{{problem.id}}]",
              version: 2,
              workspace_id: workspace_id
            },
            {
              notification_type: Itil::EmailNotification::PROBLEM_CREATED,
              account_id: account.id,
              requester_notification: true,
              agent_notification: true,
              requester_template: '<p>Hi {{problem.requester.name}}, <br /><br />Your problem (#{{problem.id}}) has been
            created successfully. <br /><br />From: {{problem.requester.name}} {{problem.requester.email}}<br />
            <br />{{problem.subject}}<br />{{problem.description}}<br /><br />Priority: {{problem.priority}}
            <br />Impact: {{problem.impact}}<br />Due By: {{problem.dueby}}<br /><br />You can check the status
            of your problem and view its progress using the link below.  <br />{{problem.url}}<br /><br />
            Regards,<br />{{service_desk_name}}</p>',
              agent_template: '<p>Hi, <br /><br />A new problem has been created by
            {{problem.requester.name}}. <br /><br />From: {{problem.requester.name}} {{problem.requester.email}}
            <br /><br />{{problem.subject}}<br />{{problem.description}}<br /><br />Priority: {{problem.priority}}
            <br />Impact: {{problem.impact}}<br />Due By: {{problem.dueby}}<br /><br />Please click on the link
            below to view this problem or pick it up yourself. <br />{{problem.url}}<br /><br />Regards,<br />
            {{service_desk_name}}</p>',
              agent_subject_template: "New Problem created - [\#{{problem.id}}] {{problem.subject}}",
              requester_subject_template: "New Problem created - [\#{{problem.id}}] {{problem.subject}}",
              version: 2,
              workspace_id: workspace_id
            },
            {
              notification_type: Itil::EmailNotification::PROBLEM_CLOSED,
              account_id: account.id,
              requester_notification: false,
              agent_notification: true,
              agent_template: '<p>Hi,<br /><br />Your problem {{problem.subject}} (#{{problem.id}})
            has been closed. <br /><br />In case you would like to know anything more about this problem, please
              click on the link below..<br />{{problem.url}}<br /><br />Regards,<br />{{service_desk_name}}</p>',
              agent_subject_template: "Problem Closed - [\#{{problem.id}}] {{problem.subject}}",
              version: 2,
              workspace_id: workspace_id
            },
            {
              notification_type: Itil::EmailNotification::NOTIFY_INCIDENT_AGENT_WHEN_PROBLEM_CLOSED,
              account_id: account.id,
              requester_notification: false,
              agent_notification: true,
              agent_template: '<p>Hi {{incident.agent.name}}, <br /><br />The problem (#{{problem.id}}) that had been
              associated with your incident {{incident.subject}} has been closed. <br /><br />In case you would
              like to know anything about this problem, please click on the link below.. <br /> {{problem.url}}
              <br /><br />Regards,<br />{{service_desk_name}}</p>',
              agent_subject_template: "Problem Closed - [\#{{problem.id}}] {{problem.subject}}",
              version: 2,
              workspace_id: workspace_id
            },
            {
              notification_type: Itil::EmailNotification::NOTIFY_INCIDENT_REQUESTER_WHEN_PROBLEM_CLOSED,
              account_id: account.id,
              agent_notification: false,
              requester_notification: true,
              requester_template: '<p>Hi {{incident.requester.name}}, <br /><br />The problem (#{{problem.id}}) that
              had been associated with your incident {{incident.subject}}  has been closed. <br /><br />In case
              you would like to know anything about this incident, please click on the link below.. <br />
              {{incident.url}}<br /><br />Regards,<br />{{service_desk_name}}</p>',
              requester_subject_template: "Problem Closed - [\#{{problem.id}}] {{problem.subject}}",
              version: 2,
              workspace_id: workspace_id
            },
            {
              notification_type: Itil::EmailNotification::NOTIFY_REQUESTER_WHEN_PROBLEM_CLOSED,
              account_id: account.id,
              agent_notification: false,
              requester_notification: true,
              requester_template: '<p>Hi {{problem.requester.name}}, <br /><br />The problem you requested
              {{problem.subject}} (#{{problem.id}}) has been closed. <br /><br />In case you would like to know
              anything more about this problem, please click on the link below.. <br />{{problem.url}}<br />
              <br /> Regards,<br />{{service_desk_name}}</p>',
              requester_subject_template: "Problem Closed - [\#{{problem.id}}] {{problem.subject}}",
              version: 2,
              workspace_id: workspace_id
            },
            {
              notification_type: Itil::EmailNotification::PROBLEM_ADDED_AS_WATCHER,
              account_id: account.id,
              requester_notification: false,
              agent_notification: true,
              agent_template: '<p>Hi {{watcher_name}},<br><br>{{agent_name}} has added you as a watcher of this problem<br><br><b>Problem</b> : <a href="{{problem.url}}">#{{problem.id}} {{problem.subject}}</a><br><b>Requester</b> : {{problem.requester.name}} {{problem.requester.email}}<br><br>---------- Problem Description ----------<br><br>{{problem.description}}<br><br>---------- ---------- ---------<br><br><a href="{{unsubscribe_url}}">Stop watching this problem</a><br><br></p>',
              agent_subject_template: " Added as Watcher [\#{{problem.id}}] {{problem.subject}} ",
              version: 2,
              workspace_id: workspace_id
            },
            {
              notification_type: Itil::EmailNotification::PROBLEM_REMOVED_AS_WATCHER,
              account_id: account.id,
              requester_notification: false,
              agent_notification: true,
              agent_template: '<p>Hi {{watcher_name}},<br><br>You have been removed from watcher list on the following problem<br><br><b>Problem</b> : <a href="{{problem.url}}">#{{problem.id}} {{problem.subject}}</a></p>',
              agent_subject_template: " Removed as Watcher [\#{{problem.id}}] {{problem.subject}} ",
              version: 2,
              workspace_id: workspace_id
            },
            {
              notification_type: Itil::EmailNotification::CHANGE_ASSIGNED_TO_AGENT,
              account_id: account.id,
              requester_notification: false,
              agent_notification: true,
              agent_template: '<p>Hello {{change.agent.name}},<br /><br />A new change (#{{change.id}}) has been assigned
              to you. <br /><br />From: {{change.requester.name}} {{change.requester.email}} <br /><br />
              {{change.subject}}<br />{{change.description}}<br /><br />Priority: {{change.priority}}<br />
              Impact: {{change.impact}}<br />Risk: {{change.risk}}<br />Change Type: {{change.type}}<br /><br />
              Please click on the link below to view this change from your account. <br />{{change.url}}<br />
              <br />Regards,<br />{{service_desk_name}}</p>',
              agent_subject_template: "Change Assigned - [\#{{change.id}}] {{change.subject}}",
              version: 2,
              workspace_id: workspace_id
            },
            {
              notification_type: Itil::EmailNotification::NEW_INCIDENT_ASSOCIATED_TO_CHANGE,
              account_id: account.id,
              requester_notification: false,
              agent_notification: true,
              agent_template: '<p>Hi,<br /><br />A new incident (#{{incident.id}}) has been
              linked to your change {{change.subject}} (#{{change.id}}). <br /><br />From:
              {{incident.requester.name}} {{incident.requester.email}} <br />{{incident.subject}}<br />
              {{incident.description}}<br /><br />Priority: {{incident.priority}}<br />Group:
              {{incident.group.name}}<br /><br />Please click on the link below to view this incident from your
              account. <br />{{incident.url}}<br /><br />Regards,<br />{{service_desk_name}}</p>',
              agent_subject_template: "New Incident Associated to Change[\#{{change.id}}]",
              version: 2,
              workspace_id: workspace_id
            },
            {
              notification_type: Itil::EmailNotification::INCIDENT_DETACHED_FROM_CHANGE,
              account_id: account.id,
              requester_notification: false,
              agent_notification: true,
              agent_template: '<p>Hi,<br /><br />The incident (#{{incident.id}}) has been
              detached from your change {{change.subject}} (#{{change.id}}). <br /><br />Please click on the
              link below to view this change from your account. <br />{{change.url}}<br /><br />Regards,<br />
              {{service_desk_name}}</p>',
              agent_subject_template: "Incident Detached from Change[\#{{change.id}}]",
              version: 2,
              workspace_id: workspace_id
            },
            {
              notification_type: Itil::EmailNotification::NEW_PROBLEM_ASSOCIATED_TO_CHANGE,
              account_id: account.id,
              requester_notification: false,
              agent_notification: true,
              agent_template: '<p>Hi, <br /><br />A new problem (#{{problem.id}}) has been
              linked to your change {{change.subject}} (#{{change.id}}).<br /><br />From: {{problem.requester.name}}
              {{problem.requester.email}} <br /><br />{{problem.subject}}<br />{{problem.description}}<br />
              <br />Priority: {{problem.priority}}<br />Impact: {{problem.impact}}<br />Due By: {{problem.dueby}}
              <br /><br />Please click on the link below to view this problem from your account. <br />
              {{problem.url}}<br /><br />Regards,<br />{{service_desk_name}}</p>',
              agent_subject_template: "New Problem Associated to Change[\#{{change.id}}]",
              version: 2,
              workspace_id: workspace_id
            },
            {
              notification_type: Itil::EmailNotification::PROBLEM_DETACHED_FROM_CHANGE,
              account_id: account.id, requester_notification: false,
              agent_notification: true,
              agent_template: '<p>Hi,<br /><br />The problem (#{{problem.id}}) has been detached
              from your change {{change.subject}} (#{{change.id}}).<br /><br />Please click on the link below
              to view this change from your account. <br />{{change.url}}<br /><br />Regards,<br />
              {{service_desk_name}}</p>',
              agent_subject_template: "Problem Detached from Change[\#{{change.id}}]",
              version: 2,
              workspace_id: workspace_id
            },
            { notification_type: Itil::EmailNotification::CHANGE_CREATED,
              account_id: account.id,
              requester_notification: true,
              agent_notification: true,
              requester_template: '<p>Hi {{change.requester.name}},<br /><br />Your change (#{{change.id}}) has been
               created successfully. <br /><br />From: {{change.requester.name}} {{change.requester.email}}
               <br /><br />{{change.subject}}<br />{{change.description}}<br /><br />Priority:
               {{change.priority}}<br />Impact: {{change.impact}}<br />Risk: {{change.risk}}<br />
               Change Type: {{change.type}}<br /><br />You can check the status of your change and view its
               progress using the link below.  <br />{{change.url}}<br /><br />Regards,<br />
               {{service_desk_name}}</p>',
              agent_template: '<p>Hi, <br /><br />A new change has been created by
                {{change.requester.name}}. <br /><br />From: {{change.requester.name}} {{change.requester.email}}
                <br /><br />{{change.subject}}<br />{{change.description}}<br /><br />Priority:
                {{change.priority}}<br />Impact: {{change.impact}}<br />Risk: {{change.risk}}<br />Change Type:
                {{change.type}}<br /><br />Please click on the link below to view this change or pick it up
                yourself. <br />{{change.url}}<br /><br />Regards,<br />{{service_desk_name}}</p>',
              agent_subject_template: "New Change created - [\#{{change.id}}] {{change.subject}}",
              requester_subject_template: "New Change created - [\#{{change.id}}] {{change.subject}}",
              version: 2,
              workspace_id: workspace_id
            },
            {
              notification_type: Itil::EmailNotification::CHANGE_CLOSED,
              account_id: account.id,
              requester_notification: false,
              agent_notification: true,
              agent_template: '<p>Hi, <br /><br />Your change {{change.subject}} (#{{change.id}})
                has been closed. <br /><br />In case you would like to know anything more about this change,
                please click on the link below.. <br />{{change.url}}<br /><br />Regards,<br />
                {{service_desk_name}}</p>',
              agent_subject_template: "Change Closed - [\#{{change.id}}] {{change.subject}}",
              version: 2,
              workspace_id: workspace_id
            },
            {
              notification_type: Itil::EmailNotification::CHANGE_APPROVED_OR_REJECTED,
              account_id: account.id,
              requester_notification: true,
              agent_notification: true,
              agent_template: '<p>Hi, <br /><br />Your change {{change.subject}} (#{{change.id}})
                  has been {{change_approval}} by the CAB<br /><br />Please click on the link below to see
                  if there are any notes or updates.<br />{{change.url}}<br /><br />Regards,<br />
                  {{service_desk_name}}</p>',
              agent_subject_template: "Change Approved/Rejected - [\#{{change.id}}] {{change.subject}}",
              requester_template: '<p>Hi, <br><br>Your change {{change.subject}} ({{change.id}})  has been {{change_approval}} by the CAB<br><br>Please click on the link below to see, if there are any notes or updates.<br>{{change.support_portal_url}}<br><br>Regards,<br>{{service_desk_name}}</p>',
              requester_subject_template: 'Change Approved/Rejected - [#{{change.id}}] {{change.subject}}',
              version: 2,
              workspace_id: workspace_id
            },
            {
              notification_type: Itil::EmailNotification::CAB_MEMBER_NOTIFICATION,
              account_id: account.id,
              requester_notification: false,
              agent_notification: true,
              agent_template: '<p>Hi {{approval.agent.name}}, <br /><br />A new change has been submitted for your verification.<br /><br /><b>Request Summary</b>
                        <br /><br /><b>{{change.subject}} (#{{change.id}})</b><br /><br /><b>Priority:</b> {{change.priority}}<br />
                        <b>Status:</b> {{change.status}} <br /><b>Change Type:</b> {{change.type}}<br /> <br /><br />For Approval Link <a href = "{{approval.portal_url}}" > <b>click here</b></a><br />' + '<br /><br />Regards,<br />{{service_desk_name}}</p>',
              agent_subject_template: "Request for Approval - [\#{{change.id}}] {{change.subject}}",
              version: 2,
              workspace_id: workspace_id,
              options: {'email_approval': true}
            },
            {
              notification_type: Itil::EmailNotification::SUBMIT_CHANGE_TO_CAB,
              account_id: account.id,
              requester_notification: false,
              agent_notification: true,
              agent_template: '<p>Hi {{change.agent.name}}, <br /><br />Your change {{change.subject}} (#{{change.id}}) has
                  been submitted for approval to the following members: {{cab_selected_members}}<br /><br />Once
                  your change has been reviewed by the CAB, you will get an email with its status automatically.
                  In case you would like to know anything about this change, please click on the link below.<br />
                  {{change.url}}<br /><br />Regards,<br />{{service_desk_name}}</p>',
              agent_subject_template: "Change Submitted to CAB - [\#{{change.id}}] {{change.subject}}",
              version: 2,
              workspace_id: workspace_id
            },
            {
              notification_type: Itil::EmailNotification::NOTIFY_PROBLEM_AGENT_WHEN_CHANGE_CLOSED,
              account_id: account.id,
              requester_notification: false,
              agent_notification: true,
              agent_template: '<p>Hi {{problem.owner.name}}, <br /><br />The change (#{{change.id}}) that had been
                  associated with your problem {{problem.subject}}  has been closed. <br /><br />In case you
                  would like to know anything about this change, please click on the link below.. <br />
                  {{change.url}}<br /><br /> Regards,<br />{{service_desk_name}}</p>',
              agent_subject_template: "Change Closed - [\#{{change.id}}] {{change.subject}}",
              version: 2,
              workspace_id: workspace_id
            },
            {
              notification_type: Itil::EmailNotification::NOTIFY_PROBLEM_REQUESTER_WHEN_CHANGE_CLOSED,
              account_id: account.id,
              agent_notification: false,
              requester_notification: true,
              requester_template: '<p>Hi {{problem.requester.name}}, <br /><br />The change (#{{change.id}}) that had
                  been associated with your problem {{problem.subject}}  has been closed. <br /><br />In case
                  you would like to know anything about this problem, please click on the link below.. <br />
                  {{problem.url}}<br /><br />Regards,<br />{{service_desk_name}}</p>',
              requester_subject_template: "Change Closed - [\#{{change.id}}] {{change.subject}}",
              version: 2,
              workspace_id: workspace_id
            },
            {
              notification_type: Itil::EmailNotification::NOTIFY_REQUESTER_WHEN_CHANGE_CLOSED,
              account_id: account.id,
              agent_notification: false,
              requester_notification: true,
              requester_template: '<p>Hi {{change.requester.name}}, <br /><br />The change you requested
                   {{change.subject}} (#{{change.id}}) has been closed.<br /><br />In case you would like to
                   know anything more about this change, please click on the link below.. <br />{{change.url}}
                   <br /><br />Regards,<br />{{service_desk_name}}</p>',
              requester_subject_template: "Change Closed - [\#{{change.id}}] {{change.subject}}",
              version: 2,
              workspace_id: workspace_id
            },
            {
              notification_type: Itil::EmailNotification::RELEASE_ASSIGNED_TO_AGENT,
              account_id: account.id,
              requester_notification: false,
              agent_notification: true,
              agent_template: '<p>Hello {{release.agent.name}}, <br /><br />A new release (#{{release.id}}) has been
                    assigned to you. <br /><br />From: {{release.requester.name}} {{release.requester.email}}
                    <br /><br />{{release.subject}}<br />{{release.description}}<br /><br />Priority:
                    {{release.priority}}<br />Group: {{release.group.name}}<br />Release Type: {{release.type}}<br />
                    <br />Please click on the link below to view this release from your account. <br />
                     {{release.url}}<br /><br />Regards,<br />{{service_desk_name}}</p>',
              agent_subject_template: "Release Assigned - [\#{{release.id}}] {{release.subject}}",
              version: 2,
              workspace_id: workspace_id
            },
            {
              notification_type: Itil::EmailNotification::NEW_CHANGE_ASSOCIATED_TO_RELEASE,
              account_id: account.id,
              requester_notification: false,
              agent_notification: true,
              agent_template: '<p>Hi, <br /><br />A new change (#{{change.id}}) has been linked
                    to your release {{release.subject}} (#{{release.id}}).<br /><br />From: {{change.requester.name}}
                    {{change.requester.email}} <br /><br />{{change.subject}}<br />{{change.description}}<br />
                    <br />Priority: {{change.priority}}<br />Impact: {{change.impact}}<br />Risk: {{change.risk}}
                    <br />Change Type: {{change.type}}<br /><br />Please click on the link below to view this
                    change from your account. <br />{{change.url}}<br /><br />Regards,<br />{{service_desk_name}}
                    </p>',
              agent_subject_template: "New Change Associated to Release[\#{{release.id}}]",
              version: 2,
              workspace_id: workspace_id
            },
            {
              notification_type: Itil::EmailNotification::CHANGE_DETACHED_FROM_RELEASE,
              account_id: account.id, requester_notification: false,
              agent_notification: true,
              agent_template: '<p>Hi, <br /><br />The change (#{{change.id}}) has been detached
                    from your release {{release.subject}} (#{{release.id}}). <br /><br />Please click on the link
                    below to view this release from your account. <br />{{release.url}}<br /><br />Regards,
                    <br />{{service_desk_name}}</p>',
              agent_subject_template: "Change Detached from Release[\#{{release.id}}]",
              version: 2,
              workspace_id: workspace_id
            },
            {
              notification_type: Itil::EmailNotification::RELEASE_CREATED,
              account_id: account.id,
              requester_notification: true,
              agent_notification: true,
              requester_template: '<p>Hi {{release.requester.name}},<br /><br />Your release (#{{release.id}}) has been
                    created successfully.<br /><br />From: {{release.requester.name}} {{release.requester.email}}<br /><br />
                    {{release.subject}}<br />{{release.description}}<br /><br />Priority: {{release.priority}}<br />
                    Group: {{release.group.name}}<br />Release Type: {{release.type}}<br /><br />
                    You can check the status of your release and view its progress using the link below.<br />
                    {{release.url}}<br /><br />Regards,<br />{{service_desk_name}}</p>',
              agent_template: '<p>Hi, <br /><br />A new release has been created by
                    {{release.requester.name}}. <br /><br />From: {{release.requester.name}}
                    {{release.requester.email}}<br /><br />{{release.subject}}<br />{{release.description}}
                    <br /><br />Priority: {{release.priority}}<br />Status: {{release.status}}<br />Release
                    Type: {{release.type}}<br /><br />Please click on the link below to view this change or
                    pick it up yourself. <br />{{release.url}}<br /><br />Regards,<br />{{service_desk_name}}</p>',
              agent_subject_template: "New Release created - [\#{{release.id}}] {{release.subject}}",
              requester_subject_template: "New Release created - [\#{{release.id}}] {{release.subject}}",
              version: 2,
              workspace_id: workspace_id
            },
            {
              notification_type: Itil::EmailNotification::NOTIFY_CHANGE_AGENT_WHEN_RELEASE_CLOSED,
              account_id: account.id,
              requester_notification: false,
              agent_notification: true,
              agent_template: '<p>Hi {{change.owner.name}},<br /><br />The release (#{{release.id}}) that had been
                    associated with your change {{change.subject}}  has been closed. <br /><br />In case you
                    would like to know anything about this release, please click on the link below.. <br />
                    {{release.url}}<br /><br />Regards,<br />{{service_desk_name}}</p>',
              agent_subject_template: "Release Closed - [\#{{release.id}}] {{release.subject}}",
              version: 2,
              workspace_id: workspace_id
            },
            {
              notification_type: Itil::EmailNotification::NOTIFY_CHANGE_REQUESTER_WHEN_RELEASE_CLOSED,
              account_id: account.id,
              agent_notification: false,
              requester_notification: true,
              requester_template: '<p>Hi {{change.requester.name}}, <br /><br />The release (#{{release.id}}) that had
                    been associated with your change {{change.subject}}  has been closed. <br /><br />In case you
                    would like to know anything about this change, please click on the link below.. <br />
                    {{change.url}}<br /><br />Regards,<br />{{service_desk_name}}</p>',
              requester_subject_template: "Release Closed - [\#{{release.id}}] {{release.subject}}",
              version: 2,
              workspace_id: workspace_id
            },
            {
              notification_type: Itil::EmailNotification::NOTIFY_REQUESTER_WHEN_RELEASE_CLOSED,
              account_id: account.id,
              agent_notification: false,
              requester_notification: true,
              requester_template: '<p>Hi {{release.requester.name}},<br /><br />The release you requested
                    {{release.subject}} (#{{release.id}}) has been closed. <br /><br />In case you would like
                    to know anything more about this release, please click on the link below.. <br />
                    {{release.url}}<br /><br />Regards,<br />{{service_desk_name}}</p>',
              requester_subject_template: "Release Closed - [\#{{release.id}}] {{release.subject}}",
              version: 2,
              workspace_id: workspace_id
            },
            {
              notification_type: Itil::EmailNotification::RELEASE_CLOSED,
              account_id: account.id,
              requester_notification: false,
              agent_notification: true,
              agent_template: '<p>Hi,<br /><br />Your release {{release.subject}} (#{{release.id}})
                     has been closed. <br /><br />In case you would like to know anything more about this release,
                    please click on the link below.<br />{{release.url}}<br /><br />Regards,<br />
                    {{service_desk_name}}</p>',
              agent_subject_template: "Release Closed - [\#{{release.id}}] {{release.subject}}",
              version: 2,
              workspace_id: workspace_id
            },
            {
              notification_type: Itil::EmailNotification::TASK_ASSIGNED_TO_AGENT,
              account_id: account.id,
              requester_notification: false,
              agent_notification: true,
              agent_template: '<p>Hello {{task.agent.name}}, <br /><br />A new task (#{{task.id}}) has been assigned to you.
                    <br /> <br />{{task.title}}<br />{{task.description}}<br /><br />Please click on the link
                    below to view more details about this task.<br />{{task.url}}<br /><br />Regards,
                    <br />{{service_desk_name}}</p>',
              agent_subject_template: "Task Assigned to Agent",
              version: 2,
              workspace_id: workspace_id
            },
            {
              notification_type: Itil::EmailNotification::TASK_REASSIGNED_TO_AGENT,
              account_id: account.id,
              requester_notification: false,
              agent_notification: true,
              agent_template: '<p>Hi,<br /><br />Your task (#{{task.id}}) {{task.title}} has been
                    re-assigned to a different agent. <br /><br />Please click on the link below to view more
                    details about this task.<br />{{task.url}}<br /><br />Regards,<br />
                    {{service_desk_name}}</p>',
              agent_subject_template: "Task Re-assigned to Agent",
              version: 2,
              workspace_id: workspace_id
            },
            {
              notification_type: Itil::EmailNotification::TASK_RESCHEDULED,
              account_id: account.id,
              requester_notification: false,
              agent_notification: true,
              agent_template: '<p>Hello,<br /><br />Your task (#{{task.id}}) {{task.title}} has been
                    re-scheduled to a different time. <br /><br />{{task.title}}<br />{{task.description}}
                    <br />{{task.due_date}}<br /><br />Please click on the link below to view more details
                    about this task.<br />{{task.url}}<br /> <br />Regards,<br />{{service_desk_name}}</p>',
              agent_subject_template: "Task Re-scheduled",
              version: 2,
              workspace_id: workspace_id
            },
            {
              notification_type: Itil::EmailNotification::TASK_CLOSED,
              account_id: account.id,
              requester_notification: false,
              agent_notification: true,
              agent_template: '<p>Hello, <br /><br />Task (#{{task.id}}) {{task.title}}
                    has been closed. <br /><br />Please click on the link below to view more
                    details about this task.<br />{{task.url}}<br /><br />Regards,<br />
                    {{service_desk_name}}</p>',
              agent_subject_template: "Task Closed",
              version: 2,
              workspace_id: workspace_id
            },
            {
              notification_type: Itil::EmailNotification::TASK_REMINDER_MAIL,
              account_id: account.id,
              requester_notification: false,
              agent_notification: true,
              agent_template: '<p>Hello, <br /><br />Your task {{task.title}} (#{{task.id}}) is due at
                        {{task.due_date}}. <br /><br />{{task.name}}<br />{{task.description}}<br />{{task.due_date}}<br/>
                        <br />Please click on the link below to view more details about this task.<br />
                        {{task.url}}<br /><br />Regards,<br />{{service_desk_name}}</p>',
              agent_subject_template: "Task Reminder",
              version: 2,
              workspace_id: workspace_id
            },
            { notification_type: EmailNotification::TASK_ASSIGNED_TO_GROUP,
              account_id: account.id,
              requester_notification: false,
              agent_notification: true,
              agent_template: '<p>Hi<br /><br />A new task (#{{task.id}}) has been assigned to your group "{{task.group.name}}".
                          Please follow the link below to view the task.<br /><br />{{task.title}}<br />
                          {{task.description}}<br />{{task.url}}</p>',
              agent_subject_template: "Task Assigned to Group",
              version: 2,
              workspace_id: workspace_id
            },
            {
              notification_type: Itil::EmailNotification::SERVICE_REQUEST_APPROVAL,
              account_id: account.id,
              requester_notification: false,
              agent_notification: true,
              agent_template: '<p>Hi {{approval.member.name}}, <br /><br />A new {{ticket.ticket_type | downcase}}  has been submitted for your approval.<br /><br />
                        <b>Request Summary</b><br /><br /><b>{{ticket.subject}} (#{{ticket.id}})</b><br /><br /><b>Requester:</b> {{ticket.requester.name}}<br /><b>Priority:</b> {{ticket.priority}}
                        <br /><b>Status:</b> {{ticket.status}}<br /><br />For Approval Link <a href="{{approval.portal_url}}">  <b>click here</b></a>
                        <br />' + '<br />To see the complete request <a href="{{ticket.public_url}}"><b>click here</b></a><br /><br />Regards,<br />{{service_desk_name}}</p>',
              agent_subject_template: "Request for Approval - [\#{{ticket.id}}] {{ticket.subject}}",
              version: 2,
              workspace_id: workspace_id,
              options: {'email_approval': true}
            },
            {
              notification_type: Itil::EmailNotification::ADDED_AS_WATCHER,
              account_id: account.id,
              requester_notification: false,
              agent_notification: true,
              agent_template: '<p>Hi {{watcher_name}},<br><br>{{agent_name}} has added you as a watcher of this {{ticket.ticket_type | downcase}} <br><br><b>{{ticket.ticket_type}} </b> : <a href="{{ticket.url}}">#{{ticket.id}} {{ticket.subject}}</a><br><b>Requester</b> : {{ticket.requester.name}} {{ticket.requester.email}}<br><br>---------- {{ticket.ticket_type}}  Description ----------<br><br>{{ticket.description}}<br><br>---------- ---------- ---------<br><br><a href="{{unsubscribe_url}}">Stop watching this {{ticket.ticket_type}} </a><br><br></p>',
              agent_subject_template: " Added as Watcher [\#{{ticket.id}}] {{ticket.subject}} ",
              version: 2,
              workspace_id: workspace_id
            },
            {
              notification_type: Itil::EmailNotification::REMOVED_AS_WATCHER,
              account_id: account.id,
              requester_notification: false,
              agent_notification: true,
              agent_template: '<p>Hi {{watcher_name}},<br><br>You have been removed from watcher list on the following {{ticket.ticket_type | downcase}}<br><br><b>{{ticket.ticket_type}} </b> : <a href="{{ticket.url}}">#{{ticket.id}} {{ticket.subject}}</a></p>',
              agent_subject_template: " Removed as Watcher [\#{{ticket.id}}] {{ticket.subject}} ",
              version: 2,
              workspace_id: workspace_id
            },
            {
              notification_type: Itil::EmailNotification::SERVICE_REQUEST_APPROVED_OR_REJECTED,
              account_id: account.id,
              requester_notification: false,
              agent_notification: true,
              requester_template: '<p>Hi, <br /><br />The ticket {{ticket.subject}} (#{{ticket.id}})
                  has been {{service_request_approval}} by {{approval.last_approver_name}}<br /><br />Please click on the link below to see
                  if there are any notes or updates.<br />{{ticket.url}}<br /><br />Regards,<br />
                  {{service_desk_name}}</p>',
              requester_subject_template: "Ticket Approved/Rejected - [\#{{ticket.id}}] {{ticket.subject}}",
              agent_template: '<p>Hi, <br /><br />The {{ticket.ticket_type | downcase}}  {{ticket.subject}} (#{{ticket.id}})
                  has been {{service_request_approval}} by {{approval.last_approver_name}}<br /><br />Please click on the link below to see
                  if there are any notes or updates.<br />{{ticket.url}}<br /><br />Regards,<br />
                  {{service_desk_name}}</p>',
              agent_subject_template: "{{ticket.ticket_type}}  Approved/Rejected - [\#{{ticket.id}}] {{ticket.subject}}",
              version: 2,
              workspace_id: workspace_id
            },
            Itil::EmailNotification.requester_stage_notification(account, true, workspace_id),
            {
              notification_type: Itil::EmailNotification::HARDWARE_ASSET_EXPIRY_NOTIFICATION,
              account_id: account.id,
              requester_notification: false,
              agent_notification: true,
              agent_template: '<p>Hi, <br /><br /> This is a reminder to let you know that the warranty of the attached assets  will expire in {{days}}  days
      <br /><br /> Regards,<br />{{service_desk_name}} </p>',
              agent_subject_template: "Hardware asset  expiry notification",
              version: 2,
              notification_settings_attributes: {
                to_emails: reply_email,
                notify_before: 43200
              },
              workspace_id: workspace_id
            },
            {
              notification_type: Itil::EmailNotification::CONTRACT_EXPIRY_NOTIFICATION,
              account_id: account.id,
              requester_notification: false,
              agent_notification: true,
              agent_template: '<p>Hi, <br /><br /> This is a reminder to let you know that the contract {{contract.name}} will expire within {{days}}  days <br /><br /> Regards,<br />{{service_desk_name}} </p>',
              agent_subject_template: "Contract expiry notification",
              version: 2,
              workspace_id: workspace_id
            },
            {
              notification_type: Itil::EmailNotification::CONTRACT_SUBMIT_NOTIFICATION,
              account_id: account.id,
              requester_notification: false,
              agent_notification: true,
              agent_template: '<p>Hi {{contract.approver.name}}, <br /><br />A new {{contract.renewal_type}} {{contract.name}} (#{{contract.contract_id}}) has been submitted for your approval. Please <a href="{{contract.url}}"> go through the contract</a> and confirm your approval.<br /><br /> Regards,<br />{{service_desk_name}}</p>',
              agent_subject_template: "Request for {{contract.renewal_type}} approval notification",
              version: 2,
              workspace_id: workspace_id
            },
            {
              notification_type: Itil::EmailNotification::CONTRACT_APPROVAL_NOTIFICATION,
              account_id: account.id,
              requester_notification: false,
              agent_notification: true,
              agent_template: '<p>Hi, <br /><br />Your {{contract.renewal_type}} {{contract.subject}} (#{{contract.contract_id}}) has been {{contract_approval}} by the approver<br /><br />Please click on the link below to see the details.<br />{{contract.url}}<br /><br />Regards,<br /> {{service_desk_name}}</p>',
              agent_subject_template: "{{contract.renewal_type}} approval status notification",
              version: 2,
              workspace_id: workspace_id
            },
            {
              notification_type: Itil::EmailNotification::CONTRACT_RENEWAL_NOTIFICATION,
              account_id: account.id,
              requester_notification: false,
              agent_notification: true,
              agent_template: '<p>Hi, <br /><br /> This is a reminder to let you know that the contract {{contract.name}} will renew within {{days}} days <br /><br /> Regards,<br />{{service_desk_name}} </p>',
              agent_subject_template: "Contract renewal notification",
              version: 2,
              workspace_id: workspace_id
            },
            {
              notification_type: Itil::EmailNotification::NOTE_ADDED_NOTIFICATION_FOR_TICKETS,
              account_id: account.id,
              requester_notification: false,
              agent_notification: true,
              agent_template: '<p>Hi,</p><br/><p>{{current_user_name}} added a note and wants you to have a look.</p><p><b>{{ticket.ticket_type}} URL : </b>{{ticket.url}}</p><p><b>Subject : </b> {{ticket.subject}}</p><p><b>Requester : </b>{{ticket.requester.name}} &lt;{{ticket.from_email}}&gt;</p><p><b>Note content : </b></p> <p>{{note_body}}</p><br/><p>Regards,<br/>{{service_desk_name}}</p>',
              agent_subject_template: "Re: {{ticket.subject}}",
              version: 2,
              workspace_id: workspace_id
            },
            {
              notification_type: Itil::EmailNotification::NOTE_ADDED_NOTIFICATION_FOR_PROBLEMS,
              account_id: account.id,
              requester_notification: false,
              agent_notification: true,
              agent_template: '<p>Hi,</p><br/><p>{{current_user_name}} added a note and wants you to have a look.</p><p><b>Problem URL : </b>{{problem.url}}</p><p><b>Subject : </b> {{problem.subject}}</p><p><b>Requester : </b>{{problem.requester.name}} &lt;{{problem.requester.email}}&gt;</p><p><b>Note content : </b></p><p>{{note_body}}</p><br/><p>Regards,<br/>{{service_desk_name}}</p>',
              agent_subject_template: "Re: {{problem.subject}}",
              version: 2,
              workspace_id: workspace_id
            },
            {
              notification_type: Itil::EmailNotification::NOTE_ADDED_NOTIFICATION_FOR_RELEASES,
              account_id: account.id,
              requester_notification: false,
              agent_notification: true,
              agent_template: '<p>Hi,</p><br/><p>{{current_user_name}} added a note and wants you to have a look.</p><p><b>Release URL : </b>{{release.url}}</p><p><b>Subject : </b> {{release.subject}}</p><p><b>Requester : </b>{{release.requester.name}} &lt;{{release.requester.email}}&gt;</p><p><b>Note content : </b></p> <p>{{note_body}}</p><br/><p>Regards,<br/>{{service_desk_name}}</p>',
              agent_subject_template: "Re: {{release.subject}}",
              version: 2,
              workspace_id: workspace_id
            },
            {
              notification_type: Itil::EmailNotification::CC_EMAIL_ADDED_TO_CHANGE,
              account_id: account.id,
              requester_notification: true,
              agent_notification: false,
              requester_template: '<p>Hi, <br /><br /> {{change.requester.name}} submitted a new change to {{service_desk_name}} and requested that we loop you in.<br /><br />Change Description: {{change.description}}<br /><br />To view the status of the change or add comments, please visit<br />{{change.url}}<br /><br />Sincerely,<br />{{service_desk_name}} Support Team<p>',
              requester_subject_template: 'Added you to the Change - [\#{{change.id}}] {{change.subject}}',
              version: 2,
              workspace_id: workspace_id
            },
            {
              notification_type: Itil::EmailNotification::CC_NOTE_ADDED_TO_CHANGES,
              account_id: account.id,
              requester_notification: true,
              agent_notification: false,
              requester_template: '<p>Hi, <br /><br />There is a new comment in the change submitted by {{current_user_name}} to {{service_desk_name}}<br /><br />Comment added by : {{current_user_name}}<br /><br />Comment Content : {{note_body}}<br /><br />To view the status of the change or add comments, please visit<br /> {{change.url}}<br /><br /> Sincerely,<br />{{service_desk_name}} Support Team<p>',
              requester_subject_template: 'New comment - [\#{{change.id}}] {{change.subject}}',
              version: 2,
              workspace_id: workspace_id
            },
            {
              notification_type: Itil::EmailNotification::NOTE_ADDED_NOTIFICATION_FOR_CHANGES,
              account_id: account.id,
              requester_notification: false,
              agent_notification: true,
              agent_template: '<p>Hi,</p><br/><p>{{current_user_name}} added a note and wants you to have a look.</p><p><b>Change URL : </b>{{change.url}}</p><p><b>Subject : </b> {{change.subject}}</p><p><b>Requester : </b> {{change.requester.name}} &lt;{{change.requester.email}}&gt;</p> <p><b>Note content:</b></p> <p>{{note_body}}</p><br/><p>Regards,<br/>{{service_desk_name}}</p>',
              agent_subject_template: "Re: {{change.subject}}",
              requester_template: '<p>Hi,</p><br><p>{{current_user_name}} added a note and wants you to have a look.</p><p><b>Change URL : </b>{{change.url}}</p><p><b>Subject : </b> {{change.subject}}</p><p><b>Requester : </b> {{change.requester.name}} &lt;{{change.requester.email}}&gt;</p> <p><b>Note content:</b></p> <p>{{note_body}}</p><br><p>Regards,<br>{{service_desk_name}}</p>',
              requester_subject_template: 'Re: {{change.subject}}',
              version: 2,
              workspace_id: workspace_id
            },
            {
              notification_type: EmailNotification::NEW_TICKET_CC,
              account_id: account.id,
              requester_notification: true,
              agent_notification: false,
              requester_template: '<p>Hi,<br/><br/>{{ticket.requester.name}} submitted a new ticket to {{ticket.portal_name}} and requested that we copy you<br/><br/>Ticket Description:<br>{{ticket.description}}<br/><br/>To view the status of the ticket or add comments, please visit<br>{{ticket.public_url}}<br/><br/>Sincerely,<br> {{service_desk_name}} Support Team</p>',
              requester_subject_template: "Added as CC - [\#{{ticket.id}}] {{ticket.subject}}",
              version: 2,
              workspace_id: workspace_id
            },
            {
              notification_type: EmailNotification::PUBLIC_NOTE_CC,
              account_id: account.id,
              requester_notification: true,
              agent_notification: false,
              requester_template: '<p>Hi,<br/><br/>There is a new comment in the ticket submitted by {{ticket.requester.name}} to {{ticket.portal_name}}<br/><br/>Comment added by : {{comment.commenter.name}}<br/><br/>Comment Content : {{comment.body}}<br/>To view the status of the ticket or add comments, please visit<br/>{{ticket.public_url}}<br/><br/>Sincerely,<br/>{{service_desk_name}} Support Team</p>',
              requester_subject_template: "New comment - [\#{{ticket.id}}] {{ticket.subject}}",
              version: 2,
              workspace_id: workspace_id
            },
            {
              notification_type: EmailNotification::CHANGE_COMPLETION_SLA_VIOLATION,
              account_id: account.id,
              requester_notification: false,
              agent_notification: true,
              agent_template: '<p>Hi,<br /><br />Change {{change.id}} has not been completed yet. As per SLA, the change is due by  {{change.due_by_hrs}}.<br /><br />Change Details: <br /><br />Subject - {{change.subject}}<br /><br />{{change.url}}<br /><br />{{service_desk_name}}</p>',
              agent_subject_template: 'Completion SLA notification - Change[#{{change.id}}] due {{escalation_time}}',
              workspace_id: workspace_id
            },
            {
              notification_type: Itil::EmailNotification::CHANGE_ADDED_AS_WATCHER,
              account_id: account.id,
              requester_notification: false,
              agent_notification: true,
              agent_template: '<p>Hi {{watcher_name}},<br><br>{{agent_name}} has added you as a watcher of this change<br><br><b>Change</b> : <a href="{{change.url}}">#{{change.id}} {{change.subject}}</a><br><b>Requester</b> : {{change.requester.name}} {{change.requester.email}}<br><br>---------- Change Description ----------<br><br>{{change.description}}<br><br>---------- ---------- ---------<br><br><a href="{{unsubscribe_url}}">Stop watching this change</a><br><br></p>',
              agent_subject_template: " Added as Watcher [\#{{change.id}}] {{change.subject}} ",
              workspace_id: workspace_id
            },
            {
              notification_type: Itil::EmailNotification::CHANGE_REMOVED_AS_WATCHER,
              account_id: account.id,
              requester_notification: false,
              agent_notification: true,
              agent_template: '<p>Hi {{watcher_name}},<br><br>You have been removed from watcher list on the following change<br><br><b>Change</b> : <a href="{{change.url}}">#{{change.id}} {{change.subject}}</a></p>',
              agent_subject_template: " Removed as Watcher [\#{{change.id}}] {{change.subject}} ",
              workspace_id: workspace_id
            },
            {
              notification_type: Itil::EmailNotificationConstants::PROBLEM_COMPLETION_SLA_VIOLATION,
              account_id: account.id,
              requester_notification: false,
              agent_notification: true,
              agent_template: '<p>Hi,<br><br>Problem {{problem.id}} has not been completed yet. As per SLA, the problem is due by  {{problem.due_by_hrs}}.<br><br>Problem Details: <br><br>Subject - {{problem.subject}}<br><br>{{problem.url}}<br><br>{{service_desk_name}}</p>',
              agent_subject_template: 'Completion SLA notification - Problem[#{{problem.id}}] due {{escalation_time}}',
              workspace_id: workspace_id
            },
            {
              notification_type: Itil::EmailNotification::RELEASE_ADDED_AS_WATCHER,
              account_id: account.id,
              requester_notification: false,
              agent_notification: true,
              agent_template: '<p>Hi {{watcher_name}},<br><br>{{agent_name}} has added you as a watcher of this release<br><br><b>Release</b> : <a href="{{release.url}}">#{{release.id}} {{release.subject}}</a><br><b>Requester</b> : {{release.requester.name}} {{release.requester.email}}<br><br>---------- Release Description ----------<br><br>{{release.description}}<br><br>---------- ---------- ---------<br><br><a href="{{unsubscribe_url}}">Stop watching this release</a><br><br></p>',
              agent_subject_template: " Added as Watcher [\#{{release.id}}] {{release.subject}} ",
              workspace_id: workspace_id
            },
            {
              notification_type: Itil::EmailNotification::RELEASE_REMOVED_AS_WATCHER,
              account_id: account.id,
              requester_notification: false,
              agent_notification: true,
              agent_template: '<p>Hi {{watcher_name}},<br><br>You have been removed from watcher list on the following release<br><br><b>Release</b> : <a href="{{release.url}}">#{{release.id}} {{release.subject}}</a></p>',
              agent_subject_template: " Removed as Watcher [\#{{release.id}}] {{release.subject}} ",
              workspace_id: workspace_id
            }
          ]

          task_notifications = [
            {
              notification_type: Itil::EmailNotification::TASK_STATUS_MODIFICATION,
              account_id: account.id,
              requester_notification: false,
              agent_notification: true,
              agent_template: '<p>Hello, <br /><br />Status of your task (#{{task.id}}) {{task.title}}
                      has been updated. <br /><br />Please click on the link below to view more
                      details about this task.<br />{{task.url}}<br /><br />Regards,<br />
                      {{service_desk_name}}</p>',
              agent_subject_template: 'Task Status Update',
              version: 2,
              workspace_id: workspace_id
            },
            {
              notification_type: Itil::EmailNotification::TICKET_TASK_DEPENDENCY_MODIFICATION,
              account_id: account.id,
              requester_notification: false,
              agent_notification: false,
              agent_template: '<p>Hello, <br /><br /> Task dependency setting has been {{ticket.task_dependency_status}} for your ticket {{ticket.subject}} (#{{ticket.id}}). <br /><br />Please click on the link below to view more
                      details about this ticket.<br />{{ticket.url}}<br /><br />Regards,<br />
                      {{service_desk_name}}</p>',
              agent_subject_template: "Task Dependency Setting Update - [\#{{ticket.id}}] {{ticket.subject}}",
              version: 2,
              workspace_id: workspace_id
            },
            {
              notification_type: Itil::EmailNotification::CHANGE_TASK_DEPENDENCY_MODIFICATION,
              account_id: account.id,
              requester_notification: false,
              agent_notification: false,
              agent_template: '<p>Hello, <br /><br /> Task dependency setting has been {{change.task_dependency_status}} for your change {{change.subject}} (#{{change.id}}). <br /><br />Please click on the link below to view more
                        details about this change.<br />{{change.url}}<br /><br />Regards,<br />
                        {{service_desk_name}}</p>',
              agent_subject_template: "Task Dependency Setting Update - [\#{{change.id}}] {{change.subject}}",
              version: 2,
              workspace_id: workspace_id
            },
            {
              notification_type: Itil::EmailNotification::PROBLEM_TASK_DEPENDENCY_MODIFICATION,
              account_id: account.id,
              requester_notification: false,
              agent_notification: false,
              agent_template: '<p>Hello, <br /><br /> Task dependency setting has been {{problem.task_dependency_status}} for your problem {{problem.subject}} (#{{problem.id}}). <br /><br />Please click on the link below to view more
                      details about this problem.<br />{{problem.url}}<br /><br />Regards,<br />
                      {{service_desk_name}}</p>',
              agent_subject_template: "Task Dependency Setting Update - [\#{{problem.id}}] {{problem.subject}}",
              version: 2,
              workspace_id: workspace_id
            },
            {
              notification_type: Itil::EmailNotification::RELEASE_TASK_DEPENDENCY_MODIFICATION,
              account_id: account.id,
              requester_notification: false,
              agent_notification: false,
              agent_template: '<p>Hello, <br /><br /> Task dependency setting has been {{release.task_dependency_status}} for your release {{release.subject}} (#{{release.id}}). <br /><br />Please click on the link below to view more
                      details about this release.<br />{{release.url}}<br /><br />Regards,<br />
                      {{service_desk_name}}</p>',
              agent_subject_template: "Task Dependency Setting Update - [\#{{release.id}}] {{release.subject}}",
              version: 2,
              workspace_id: workspace_id
            }
          ]

          if account.features_included?(:major_incident) && ::Workspace.current.non_global_it_like_template?
            pir_notifications = [
              {
                notification_type: Itil::EmailNotification::PIR_APPROVAL,
                account_id: account.id,
                requester_notification: false,
                agent_notification: true,
                agent_template: '<p>Hi {{approval.member.name}}, <br /><br />A Post-Incident Report has been submitted for your approval.<br /><br />
                        <b>PIR Summary</b><br /><br /><b>{{postincidentreport.title}} (#{{postincidentreport.id}})</b><br /><br /><b>Submitted by:</b> {{approval.user.name}}<br /><b>Priority:</b> {{ticket.priority}}
                        <br /><b>Major incident type:</b> {{ticket.major_incident_type}}<br /><br />For Post-Incident Report Approval Link <a href="{{postincidentreport.url}}">  <b>click here</b></a>
                        <br />' + '<br />Please review and approve or reject.<br /><br />Regards,<br />{{service_desk_name}}</p>',
                agent_subject_template: "Request for Approval – [\#{{postincidentreport.id}}] {{postincidentreport.title}}",
                version: 2,
                workspace_id: workspace_id,
                options: {'email_approval': true}
              }
            ]
            eml_notifications += pir_notifications

            pir_share_notifications = [
              {
                notification_type: Itil::EmailNotificationConstants::PIR_SHARED,
                account_id: account.id,
                requester_notification: true,
                agent_notification: false,
                requester_template: '<p>Hi,<br /><br />{{sharer_name}} has shared a Post-Incident Report with you.<br /><br /><b>Report:</b> {{postincidentreport.id}} — {{postincidentreport.title}}<br /><br /><b>Major Incident:</b> {{postincidentreport.major_incident_id}}<br /><br /><b>Author:</b> {{postincidentreport.created_by}}<br /><b>Published on:</b> {{postincidentreport.created_at}}<br /><br />To view this report in Freshservice, visit:<br /><br />{{postincidentreport.access_url}}<br /><br />Sincerely,<br />{{service_desk_name}} Support Team</p>',
                requester_subject_template: "{{postincidentreport.title}} ({{postincidentreport.id}}) has been shared with you",
                version: 2,
                workspace_id: workspace_id
              }
            ]
            eml_notifications += pir_share_notifications
          end

          eml_notifications += task_notifications

          agent_ticket_sharing_notifications = [
            {
              notification_type: EmailNotification::TICKET_SHARED_CC,
              account_id: account.id,
              requester_notification: false,
              agent_notification: false,
              requester_template: '<p>Hi<br /><br />{{sharer_name}} has shared a ticket with you:<br />Ticket: {{ticket.id}} - {{ticket.subject}} <br />Description: {{ticket.description}}<br />Requester: {{ticket.requester.name}}<br /><br />To view the status of the ticket or add comments, please visit<br />{{ticket.public_url}}<br /><br />Sincerely,{{service_desk_name}} Support Team</p>',
              requester_subject_template: "Added to the ticket - [{{ticket.id}}] {{ticket.subject}}",
              workspace_id: workspace_id
            },
            {
              notification_type: EmailNotification::TICKET_RESOLVED_CC,
              account_id: account.id,
              requester_notification: false,
              agent_notification: false,
              requester_template: '<p>Hi<br /><br /> The ticket shared with you has been resolved.<br />Ticket: {{ticket.id}} - {{ticket.subject}} <br />Description: {{ticket.description}}<br />Agent: {{ticket.agent.name}}<br /><br />To view the status of the ticket or add comments, please visit<br />{{ticket.public_url}}<br /><br />Sincerely,{{service_desk_name}} Support Team</p>',
              requester_subject_template: "Ticket Resolved - {{ticket.subject}}",
              workspace_id: workspace_id
            },
            {
              notification_type: EmailNotification::TICKET_CLOSED_CC,
              account_id: account.id,
              requester_notification: false,
              agent_notification: false,
              requester_template: '<p>Hi<br /><br />The ticket shared with you has been closed.<br />Ticket: {{ticket.id}} - {{ticket.subject}} <br />Description: {{ticket.description}}<br />Requester: {{ticket.requester.name}}<br />Agent: {{ticket.agent.name}}<br /><br />To view the status of the ticket or add comments, please visit<br />{{ticket.public_url}}<br /><br />Sincerely,{{service_desk_name}} Support Team</p>',
              requester_subject_template: "Ticket Closed - {{ticket.subject}}",
              workspace_id: workspace_id
            },
            {
              notification_type: EmailNotification::REQUESTED_ITEM_STAGE_CHANGE_CC,
              account_id: account.id,
              requester_notification: false,
              agent_notification: false,
              requester_template: '<p>Hi<br /><br />The following Items in the ticket shared with you has been {{stage}}:<br />Ticket: {{ticket.id}} - {{ticket.subject}}<br /><br />{{cancel_reason}}<br /><br />{{items_list}}<br /><br />To view the status of the ticket or add comments, please visit<br />{{ticket.public_url}}<br /><br />Sincerely,{{service_desk_name}} Support Team</p>',
              requester_subject_template: "Item {{stage}} - {{ticket.subject}}",
              workspace_id: workspace_id
            },
            {
              notification_type: EmailNotification::SERVICE_REQUEST_APPROVED_OR_REJECTED_CC,
              account_id: account.id,
              requester_notification: false,
              agent_notification: false,
              requester_template: '<p>Hi<br /><br />The service request shared with you has been {{service_request_approval}} by {{approval.last_approver_name}}<br />Ticket: {{ticket.id}} - {{ticket.subject}} <br />Description: {{ticket.description}}<br />Requester: {{ticket.requester.name}}<br /><br />To view the status of the ticket or add comments, please visit<br />{{ticket.public_url}}<br /><br />Sincerely,{{service_desk_name}}</p>',
              requester_subject_template: "Service Request Approved/Rejected - [{{ticket.id}}] {{ticket.subject}}",
              workspace_id: workspace_id
            }
          ]

          eml_notifications = eml_notifications + agent_ticket_sharing_notifications
          Itil::EmailNotification.seed_many(:account_id, :workspace_id, :notification_type, eml_notifications) if account.cloned_instance_sync_completed?

          onboarding_eml_notifications = [
            {
              notification_type: Itil::EmailNotificationConstants::NEO_MAIL_NOTIFICATION_ACTOR_X,
              account_id: account.id,
              requester_notification: true,
              agent_notification: false,
              requester_template: '<p>Hi, <br>Please review the <a href = "{{stakeholder_form_url}}" > onboarding form</a> and submit the requested details.<br>Thanks.</p>',
              requester_subject_template: 'Employee Onboarding Request - {{cf_employee_name}}',
              version: 2,
              workspace_id: workspace_id,
              options: nil
            },
            {
              notification_type: Itil::EmailNotificationConstants::NEO_MAIL_NOTIFICATION_ACTOR_Y,
              account_id: account.id,
              requester_notification: true,
              agent_notification: false,
              requester_template: '<p>Hi, <br>Please review the <a href = "{{stakeholder_form_url}}" > onboarding form</a> and submit the requested details.<br>Thanks.</p>',
              requester_subject_template:  'Employee Onboarding Request - {{cf_employee_name}}',
              version: 2,
              workspace_id: workspace_id,
              options: nil
            }
          ]

          Itil::EmailNotification.seed_many(:account_id, :workspace_id, :notification_type, onboarding_eml_notifications)

          journey_email_notifications = ::Seeds::Workspace::Itsm::ItilEmailNotifications.journey_email_notifications(account.id, ::Workspace.global_workspace.display_id)
          Itil::EmailNotification.seed_many(:account_id, :workspace_id, :notification_type, journey_email_notifications)
        end

        def self.journey_email_notifications(account_id, workspace_id)
          [
            {
              notification_type: Itil::EmailNotificationConstants::JRN_INITIATED,
              account_id: account_id,
              requester_notification: true,
              agent_notification: false,
              requester_template: '<p>Hi {{journey.requester.name}},<br /><br />Here\'s the journey request you initiated: {{journey.support_portal_url}}<br /><br />Use this url to keep track of everything happening on this request. Subsequent activities will be assigned to the relevant stakeholders based on triggers and conditions set by your admin.<br /><br />Cheers,<br />{{service_desk_name}} support team</p>',
              requester_subject_template: "Journey request initiated: {{journey.id}} {{journey.title}}",
              workspace_id: workspace_id
            },
            {
              notification_type: Itil::EmailNotificationConstants::JRN_STATUS_CHANGED,
              account_id: account_id,
              requester_notification: true,
              agent_notification: true,
              requester_template: '<p>Hi {{journey.requester.name}},<br /><br />The status of your journey request <b>{{journey.id}}</b> ({{journey.title}}) has been updated to <b>{{journey.status}}</b><br /><br />Keep track of the request here: {{journey.support_portal_url}}<br /><br />Cheers,<br />{{service_desk_name}} support team</p>',
              requester_subject_template: "Status updated for journey request {{journey.id}} {{journey.title}}",
              agent_template: '<p>Hi {{journey.agent.name}}<br /><br />The status of your journey request <b>{{journey.id}}</b> ({{journey.title}}) has been updated to <b>{{journey.status}}</b><br /><br />Keep track of the request here: {{journey.agent_portal_url}}<br /><br />Cheers,<br />{{service_desk_name}} support team</p>',
              agent_subject_template: "Status updated for journey request {{journey.id}} {{journey.title}}",
              workspace_id: workspace_id
            },
            {
              notification_type: Itil::EmailNotificationConstants::JRN_ASSIGNED_TO_OWNER_GROUP,
              account_id: account_id,
              requester_notification: false,
              agent_notification: true,
              agent_template: '<p>Hi,<br /><br />A new journey request <b>{{journey.id}}</b> ({{journey.title}}) has been assigned to your group<br /><br />Keep track of the request here: {{journey.agent_portal_url}}<br /><br />Cheers,<br />{{service_desk_name}} support team</p>',
              agent_subject_template: "New journey request assigned to your group: {{journey.id}} {{journey.title}}",
              workspace_id: workspace_id
            },
            {
              notification_type: Itil::EmailNotificationConstants::JRN_ASSIGNED_TO_OWNER,
              account_id: account_id,
              requester_notification: false,
              agent_notification: true,
              agent_template: '<p>Hi {{journey.agent.name}},<br /><br />A new journey request <b>{{journey.id}}</b> ({{journey.title}}) has been assigned to you<br /><br />Keep track of the request here: {{journey.agent_portal_url}}<br /><br />Cheers,<br />{{service_desk_name}} support team</p>',
              agent_subject_template: "New journey request assigned to you: {{journey.id}} {{journey.title}}",
              workspace_id: workspace_id
            },
            {
              notification_type: Itil::EmailNotificationConstants::JRN_UNATTENDED_IN_GROUP,
              account_id: account_id,
              requester_notification: false,
              agent_notification: true,
              agent_template: '<p>Hi {{journey.agent.name}},<br /><br />A new journey request in your group has remained unassigned for more than {{journey.unassigned_time}} hours<br /><br />Journey request details:<br /><br /><ul><li><strong>Title:</strong> {{journey.title}}</li><li><strong>Initiator:</strong> {{journey.requester.name}}</li></ul><br /><br />This is an escalation email for the {{journey.group.name}} group in {{service_desk_name}}.<br />{{journey.agent_portal_url}}</p>',
              agent_subject_template: "Unattended journey request: {{journey.id}}",
              workspace_id: workspace_id
            },
            {
              notification_type: Itil::EmailNotificationConstants::JRN_TASK_UNASSIGNED,
              account_id: account_id,
              requester_notification: false,
              agent_notification: true,
              agent_template: '<p>Hi {{task.journey.agent.name}},<br /><br />A task couldn\'t be assigned in the journey request <a href="{{task.journey.agent_portal_url}}">{{task.journey.id}}</a> ({{task.journey.title}}), because we couldn\'t fetch the stakeholder\'s email.<br /><br />Task -> <a href="{{task.url}}">{{task.id}}</a> ({{task.title}})<br /><br />What you can do next:<br />Assign this task manually<br /><br />Cheers,<br />{{service_desk_name}} support team</p>',
              agent_subject_template: 'Task not assigned in journey request {{task.journey.id}}: Take action',
              workspace_id: workspace_id,
              options: { 'reminder' => 24 }
            },
            {
              notification_type: Itil::EmailNotificationConstants::JRN_TASK_ASSINED,
              account_id: account_id,
              requester_notification: false,
              agent_notification: true,
              agent_template: '<p>Hi {{task.agent.name}},<br /><br />A new task <b><a href="{{task.url}}">{{task.title}}</a></b> has been assigned to you.<br /><br />Cheers,<br />{{service_desk_name}} support team</p>',
              agent_subject_template: "Task assigned to you",
              workspace_id: workspace_id
            },
            {
              notification_type: Itil::EmailNotificationConstants::JRN_TASK_REASSINED,
              account_id: account_id,
              requester_notification: false,
              agent_notification: true,
              agent_template: '<p>Hi,<br /><br />Your task <b>{{task.title}}</a></b> has been reassigned to a different stakeholder.<br /><br />Cheers,<br />{{service_desk_name}} support team</p>',
              agent_subject_template: "Your task has been reassigned",
              workspace_id: workspace_id
            },
            {
              notification_type: Itil::EmailNotificationConstants::JRN_TASK_REMINDER,
              account_id: account_id,
              requester_notification: false,
              agent_notification: true,
              agent_template: '<p>Hi {{task.agent.name}},<br /><br />Your task <b><a href="{{task.url}}">{{task.title}}</a></b> is due by <b>{{task.due_date}}</b><br /><br />Cheers,<br />{{service_desk_name}} support team</p>',
              agent_subject_template: "Task reminder",
              workspace_id: workspace_id,
              options: { 'reminder' => 24 }
            },
            {
              notification_type: Itil::EmailNotificationConstants::JRN_TASK_STATUS_CHANGED,
              account_id: account_id,
              requester_notification: false,
              agent_notification: true,
              agent_template: '<p>Hi {{task.agent.name}},<br /><br />The status of your task <b><a href="{{task.url}}">{{task.title}}</a></b> has been updated to <b>{{task.journey_status}}</b><br /><br />Cheers,<br />{{service_desk_name}} support team</p>',
              agent_subject_template: "Task status updated",
              workspace_id: workspace_id
            },
            {
              notification_type: Itil::EmailNotificationConstants::JRN_ACTIVITY_APPROVAL,
              account_id: account_id,
              requester_notification: false,
              agent_notification: true,
              agent_template: '<p>Hi {{approval.member.name}},<br><br>Your approval is needed as part of the journey request <b>{{request.journey.title}}</b>. Please review the details below to make your decision.<br><br><b>Journey request summary</b></p><ul><li><b>Request ID:</b> {{request.journey.id}}</li><li><b>Requester:</b> {{request.journey.requester.name}}</li></ul><br>For the approval link, <a href="{{approval.portal_url}}">click here</a>.<br><br>To see the complete request, <a href="{{request.url}}">click here</a>.<br><br>Regards,<br>{{service_desk_name}}</p>',
              agent_subject_template: "Request for approval: [\#{{request.id}}] {{request.title}}",
              version: 2,
              workspace_id: workspace_id,
              options: {'email_approval': true}
            }
          ]
        end
      end
    end
  end
end
