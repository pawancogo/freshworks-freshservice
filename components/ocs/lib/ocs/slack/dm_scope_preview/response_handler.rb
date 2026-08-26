# frozen_string_literal: true

module Ocs
  module Slack
    module DmScopePreview
      class ResponseHandler < Channel::DmScopePreview::ResponseHandler
        private

        def notify_others
          NotifyTestUser.new(params).call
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
