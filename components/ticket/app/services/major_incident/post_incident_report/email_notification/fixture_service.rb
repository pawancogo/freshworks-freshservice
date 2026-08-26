# frozen_string_literal: true

module MajorIncident
  module PostIncidentReport
    module EmailNotification
      class FixtureService < ApplicationService
        def call
          # Skip if this is called during workspace creation seeding
          return if Current.workspace_creation_seeding.present?

          # Skip if account doesn't have major incident feature
          return unless Account.current.features_included?(:major_incident)

          seed_pir_approval_notifications
          seed_pir_share_notifications
        end

        private

        def seed_pir_approval_notifications
          Account.current.it_like_workspaces.each do |workspace|
            # Check if PIR approval notification already exists
            existing_notification = workspace.email_notifications.find_by(
              notification_type: Itil::EmailNotificationConstants::PIR_APPROVAL
            )

            next if existing_notification.present?

            pir_notification = build_pir_notification(workspace)

            # Use seed_many for idempotent seeding
            Itil::EmailNotification.seed_many(
              :account_id, :workspace_id, :notification_type,
              [pir_notification]
            )

            Rails.logger.info "PIR approval notification seeded for workspace: #{workspace.display_id}"
          end
        end

        def seed_pir_share_notifications
          Account.current.it_like_workspaces.each do |workspace|
            # Check if PIR share notification already exists
            existing_notification = workspace.email_notifications.find_by(
              notification_type: Itil::EmailNotificationConstants::PIR_SHARED
            )

            next if existing_notification.present?

            pir_share_notification = build_pir_share_notification(workspace)

            # Use seed_many for idempotent seeding
            Itil::EmailNotification.seed_many(
              :account_id, :workspace_id, :notification_type,
              [pir_share_notification]
            )

            Rails.logger.info "PIR share notification seeded for workspace: #{workspace.display_id}"
          end
        end

        def build_pir_notification(workspace)
          {
            notification_type: Itil::EmailNotificationConstants::PIR_APPROVAL,
            account_id: Account.current.id,
            workspace_id: workspace.display_id,
            requester_notification: false,
            agent_notification: true,
            agent_template: '<p>Hi {{approval.member.name}}, <br /><br />A Post-Incident Report has been submitted for your approval.<br /><br />
                          <b>PIR Summary</b><br /><br /><b>{{postincidentreport.title}} (#{{postincidentreport.id}})</b><br /><br /><b>Submitted by:</b> {{approval.user.name}}<br /><b>Priority:</b> {{ticket.priority}}
                          <br /><b>Major incident type:</b> {{ticket.major_incident_type}}<br /><br />For Post-Incident Report Approval Link <a href="{{postincidentreport.url}}">  <b>click here</b></a>
                          <br />' + '<br />Please review and approve or reject.<br /><br />Regards,<br />{{service_desk_name}}</p>',
            agent_subject_template: "Request for Approval – [\#{{postincidentreport.id}}] {{postincidentreport.title}}",
            version: 2,
            options: { 'email_approval' => true }
          }
        end

        def build_pir_share_notification(workspace)
          {
            notification_type: Itil::EmailNotificationConstants::PIR_SHARED,
            account_id: Account.current.id,
            workspace_id: workspace.display_id,
            requester_notification: true,
            agent_notification: false,
            requester_template: '<p>Hi,<br /><br />{{sharer_name}} has shared a Post-Incident Report with you.<br /><br /><b>Report:</b> {{postincidentreport.id}} — {{postincidentreport.title}}<br /><br /><b>Major Incident:</b> {{postincidentreport.major_incident_id}}<br /><br /><b>Author:</b> {{postincidentreport.created_by}}<br /><b>Published on:</b> {{postincidentreport.created_at}}<br /><br />To view this report in Freshservice, visit:<br /><br />{{postincidentreport.access_url}}<br /><br />Sincerely,<br />{{service_desk_name}} Support Team</p>',
            requester_subject_template: '{{postincidentreport.title}} ({{postincidentreport.id}}) has been shared with you',
            version: 2
          }
        end
      end
    end
  end
end
