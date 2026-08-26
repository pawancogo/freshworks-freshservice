# frozen_string_literal: true
module Ocs
  module Slack
    module DmScopePreview
      class NotifyTestUser < Channel::DmScopePreview::NotifyPreviewUser
        private

        def notify_users_on_ticket_update
          user_obj = users[params[:performer_id]]
          return if user_obj.blank?
          user_obj.make_current
          message_ticket_update(user_obj)
        end

        def user_ids
          ticket_created_template ? params[:notify_to].collect { |i| i[:user_id] } : [params[:performer_id]]
        end

        def ticket_created_template
          params[:template].eql?('ticket_created_notification')
        end
      end
    end
  end
end
