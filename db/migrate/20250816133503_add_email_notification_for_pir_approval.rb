class AddEmailNotificationForPirApproval < ActiveRecord::Migration[6.1]
  shard :all

  PIR_NOTIFICATION = {
    notification_type: Itil::EmailNotificationConstants::PIR_APPROVAL,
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

  def self.up
    AccountIterator.each do |account|
      # Skip if account doesn't have major incident feature
      next unless account.features_included?(:major_incident)

      # Process only non-global IT-like workspaces
      account.it_like_workspaces.each do |workspace|
        workspace.make_current

        begin
          # Check if PIR approval notification already exists
          existing_notification = workspace.email_notifications.find_by(
            notification_type: Itil::EmailNotificationConstants::PIR_APPROVAL
          )

          next if existing_notification.present?

          seed_email_notification(account, workspace)
        ensure
          Workspace.reset_current
        end
      end
    end
  end

  def self.seed_email_notification(account, workspace)
    Itil::EmailNotification.seed(:account_id, :workspace_id, :notification_type) do |eml|
      PIR_NOTIFICATION.each { |k, v| eml.send("#{k}=", v) }
      eml.account_id = account.id
      eml.workspace_id = workspace.display_id
    end
  end

  def self.down
    AccountIterator.each do |account|
      account.email_notifications.where(notification_type: Itil::EmailNotificationConstants::PIR_APPROVAL).destroy_all
    end
  end
end
