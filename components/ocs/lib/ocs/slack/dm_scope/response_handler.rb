# frozen_string_literal: true

module Ocs
  module Slack
    module DmScope
      class ResponseHandler < Channel::DmScope::ResponseHandler
        private

        def update_channel
          update_channel_hook
        end

        def notify_others # in the escalation path for slack and ack./resolved/escalated message to user for MsTeams
          NotifyUsers.new(params).call
        end

        def update_channel_hook # of user who performed action
          Message::UpdateHook.new(params).call
        end

        def update_channel_with_error_details
          Message::UpdateHook.new(params.tap { |hsh| hsh[:error] = ticket_update_error.dup }).call
        end

        def valid_channel_type?
          params[:channel_type].eql?('slack')
        end
      end
    end
  end
end
