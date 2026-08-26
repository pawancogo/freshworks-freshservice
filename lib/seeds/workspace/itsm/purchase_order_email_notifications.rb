# frozen_string_literal: true
module Seeds
  module Workspace
    module Itsm
      class PurchaseOrderEmailNotifications < Seeds::BaseFixture
        def seed
          seed_purchase_order_email_notifications
        end

        private

        def seed_purchase_order_email_notifications
          workspace_id = Current.workspace_creation_seeding[:workspace_id]
          account = ::Account.current

          po_notifications =
            [
              {notification_type: Itil::EmailNotificationConstants::PURCHASE_ORDER_OVERDUE_NOTIFICATION,
               requester_notification: false,
               agent_notification: true,
               agent_template: '<p>Hi {{purchaseorder.po_owner}}, <br /><br />This a reminder to let you that ({{purchaseorder.po_number}}) {{purchaseorder.name}} is due for delivery since (#{{purchaseorder.expected_delivery_date}})<br /><br /> Please click on the link below to see the details <br /> {{purchaseorder.url}}<br /><br />Regards,<br />{{service_desk_name}}</p>',
               agent_subject_template: '[{{purchaseorder.po_number}}] {{purchaseorder.name}} overdue notification',
               version: 2,
               notification_settings_attributes: {notify_before: 1},
               workspace_id: workspace_id,
               account_id: account.id
              },
              {notification_type: Itil::EmailNotificationConstants::PURCHASE_ORDER_APPROVAL_STATUS_NOTIFICATION,
               requester_notification: false,
               agent_notification: true,
               agent_template: '<p>Hi, <br><br> Your purchase order ({{purchaseorder.po_number}}) {{purchaseorder.name}} has been {{purchase_order_approval}} by the approver <br><br> Please click on the link below to see the details. <br> {{purchaseorder.url}}<br><br>Regards,<br>{{service_desk_name}}</p>',
               agent_subject_template: '[{{purchaseorder.po_number}}] {{purchaseorder.name}} approval status notification',
               version: 2,
               workspace_id: workspace_id,
               account_id: account.id
              },
              {notification_type: Itil::EmailNotificationConstants::REQUEST_FOR_PURCHASE_ORDER_APPROVAL,
               agent_notification: true,
               agent_template: '<p>Hi {{approval.member.name}},<br><br>A new purchase order ({{purchaseorder.po_number}}) {{purchaseorder.name}} has been submitted for your approval. Please go through the purchase order {{approval.url}} and confirm your approval. <br><br>Regards,<br>{{service_desk_name}}</p>',
               agent_subject_template: 'Request for purchase order approval - [{{purchaseorder.po_number}}] {{purchaseorder.name}}',
               requester_notification: false,
               version: 2,
               workspace_id: workspace_id,
               account_id: account.id
              },
              {notification_type: Itil::EmailNotificationConstants::PURCHASE_ORDER_ORDERED,
               agent_notification: true,
               agent_template: '<p>Hi {{SR.agent.name}},<br><br>This is to notify that the items in {{purchaseorder.po_number}} - {{purchaseorder.name}} associated with the service request (#{{SR.id}}) - {{SR.subject}} have been ordered from {{purchaseorder.vendor}} on {{purchaseorder.ordered_date}}.<br><br>Please click on the link below to view this purchase order from your account.<br>{{purchaseorder.url}}<br><br>Regards,<br>{{service_desk_name}}</p>',
               agent_subject_template: 'Items in [{{purchaseorder.po_number}}] {{purchaseorder.name}} have been ordered',
               requester_notification: false,
               version: 1,
               workspace_id: workspace_id,
               account_id: account.id
              },
              {notification_type: Itil::EmailNotificationConstants::PURCHASE_ORDER_RECEIVED,
               agent_notification: true,
               agent_template: '<p>Hi {{SR.agent.name}},<br><br>This is to notify that the items in {{purchaseorder.po_number}} - {{purchaseorder.name}}  associated with the service request (#{{SR.id}}) - {{SR.subject}} have been received from {{purchaseorder.vendor}} on {{purchaseorder.received_date}}.<br><br>Please click on the link below to view this purchase order from your account.<br>{{purchaseorder.url}}<br><br>Regards,<br>{{service_desk_name}}</p>',
               agent_subject_template: 'Items in [{{purchaseorder.po_number}}] {{purchaseorder.name}} have been received',
               requester_notification: false,
               version: 1,
               workspace_id: workspace_id,
               account_id: account.id
              },
              {notification_type: Itil::EmailNotificationConstants::PURCHASE_ORDER_CANCELLED,
               agent_notification: true,
               agent_template: '<p>Hi {{SR.agent.name}},<br><br>This is to notify that {{purchaseorder.po_number}} - {{purchaseorder.name}} linked to your service request (#{{SR.id}}) - {{SR.subject}} created by {{purchaseorder.po_owner}} has been cancelled.<br><br>Please click on the link below to view this purchase order from your account.<br>{{purchaseorder.url}}<br><br>Regards,<br>{{service_desk_name}}</p>',
               agent_subject_template: '[{{purchaseorder.po_number}}] {{purchaseorder.name}} associated with [#{{SR.id}}] has been cancelled',
               requester_notification: false,
               version: 1,
               workspace_id: workspace_id,
               account_id: account.id
              },
              {notification_type: Itil::EmailNotificationConstants::PURCHASE_ORDER_ASSOCIATED_TO_SR,
               agent_notification: true,
               agent_template: '<p>Hi {{SR.agent.name}},<br><br>A new purchase order {{purchaseorder.po_number}} - {{purchaseorder.name}} has been linked to your service request (#{{SR.id}}) - {{SR.subject}}.<br><br>Please click on the link below to view this purchase order from your account.<br>{{purchaseorder.url}}<br><br>Regards,<br>{{service_desk_name}}</p>',
               agent_subject_template: 'New purchase order has been linked to service request [#{{SR.id}}] - {{SR.subject}}',
               requester_notification: false,
               version: 1,
               workspace_id: workspace_id,
               account_id: account.id
              }
            ]
          Itil::EmailNotification.seed_many(:account_id, :workspace_id, :notification_type, po_notifications) if account.cloned_instance_sync_completed?

        end
      end
    end
  end
end
