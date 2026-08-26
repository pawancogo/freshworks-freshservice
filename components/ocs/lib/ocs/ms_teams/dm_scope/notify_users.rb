# frozen_string_literal: true

module Ocs
  module MsTeams
    module DmScope
      class NotifyUsers < Channel::DmScope::NotifyUsers
        private

        def ticket_created_notification_msteams
          notify_users_on_ticket_create
        end

        def ticket_created_message
          Message::TicketCreated
        end

        def ticket_created_template
          params[:template].eql?('ticket_created_notification_msteams')
        end

        def ticket_updated_notification_msteams
          notify_users_on_ticket_update
        end

        def notify_users_on_ticket_update
          user_obj = User.current
          message_ticket_update(user_obj)
        end

        def ticket_updated_message
          Message::TicketUpdated
        end

        def add_private_note_msteams
          notify_users_on_ticket_update
        end
      end
    end
  end
end
