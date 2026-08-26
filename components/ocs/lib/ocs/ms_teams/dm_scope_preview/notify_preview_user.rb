# frozen_string_literal: true
module Ocs
  module MsTeams
    module DmScopePreview
      class NotifyPreviewUser < Channel::DmScopePreview::NotifyPreviewUser
        private

        def notify_users_on_ticket_update
          user_obj = User.current
          message_ticket_update(user_obj)
        end

        def ticket_created_template
          params[:template].eql?('ticket_created_notification_msteams')
        end
      end
    end
  end
end
