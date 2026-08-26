# frozen_string_literal: true

class AddRequesterApprovalEmailNotification < ActiveRecord::Migration[5.2]
  shard :all

  class << self
    def up
      AccountIterator.each do |account|
        next unless account.active?
        email_notification = account.email_notifications.find_by(notification_type: Itil::EmailNotification::SERVICE_REQUEST_APPROVED_OR_REJECTED)
        email_notification.requester_template = '<p>Hi, <br /><br />The service request {{ticket.subject}} (#{{ticket.id}}) 
                  has been {{service_request_approval}} by {{approval.agent.name}}<br /><br />Please click on the link below to see 
                  if there are any notes or updates.<br />{{ticket.url}}<br /><br />Regards,<br />
                  {{service_desk_name}}</p>'
        email_notification.requester_subject_template = 'Service Request Approved/Rejected - [\#{{ticket.id}}] {{ticket.subject}}'
        email_notification.save!
      end
    end

    def down
      AccountIterator.each do |account|
        account.email_notifications.find_by(notification_type: Itil::EmailNotification::SERVICE_REQUEST_APPROVED_OR_REJECTED).update(
          requester_template: nil, requester_subject_template: nil)
      end
    end
  end
end
