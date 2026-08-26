# frozen_string_literal: true

module Ocs
  module Slack
    module DmScope
      class NotifyUsers < Channel::DmScope::NotifyUsers
        private

        def ticket_created_notification
          notify_users_on_ticket_create
        end

        def ticket_created_message
          Message::TicketCreated
        end

        def ticket_updated_message
          Message::TicketUpdated
        end

        def ticket_created_template
          params[:template].eql?('ticket_created_notification')
        end

        def ticket_updated_notification
          notify_users_on_ticket_update
        end

        def notify_users_on_ticket_update
          params[:notify_to].each do |user_id|
            user_obj = users[user_id]
            next if user_obj.nil?
            user_obj.make_current
            message_ticket_update(user_obj)
          ensure
            User.reset_current_user
          end
        end
      end
    end
  end
end
