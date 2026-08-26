# frozen_string_literal: true
module Ocs
  module Channel
    module DmScopePreview
      class NotifyPreviewUser < DmScope::NotifyUsers
        def ticket_created_message
          Message::TicketCreated
        end

        def ticket_updated_message
          Message::TicketUpdated
        end

        def ticket_updated_notification
          notify_users_on_ticket_update
        end

        def notify_users_on_ticket_update
        end

        private

        alias_method :ticket_created_notification_msteams, :notify_users_on_ticket_create
        alias_method :ticket_created_notification, :notify_users_on_ticket_create
        alias_method :ticket_updated_notification_msteams, :ticket_updated_notification

        def ticket_created_payload(user_obj, notifier)
          super(user_obj, notifier).tap do |payload|
            payload[:user_name] = user_obj.name
          end
        end

        def ticket_update_payload(user_obj)
          super.tap do |payload|
            payload[:user_name] = user_obj.name
          end
        end

        def get_user_select_params
          [:id, :name, :helpdesk_agent, :email]
        end

        def ticket_created_template
        end
      end
    end
  end
end
