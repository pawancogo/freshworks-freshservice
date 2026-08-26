# frozen_string_literal: true
module Ocs
  module Channel
    module DmScopePreview
      class ResponseHandler < DmScope::ResponseHandler
        def call
          return unless valid_channel_type? && performer
          process_action
        end

        private

        def send_notifications
          update_channel_hook_and_send_notification
        end

        alias_method :acknowledge, :send_notifications
        alias_method :resolve, :send_notifications
        alias_method :escalate, :send_notifications
      end
    end
  end
end
