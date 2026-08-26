# frozen_string_literal: true

module ServiceBot
  module Portal
    module Builders
      class ThumbsDownActionBuilder < ServiceBot::Portal::Builders::BaseActions
        private

        def id
          "FS_SERVICE_BOT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_SUPPORT_PORTAL_NO"
        end

        def text
          "👎"
        end

        def type
          "button"
        end

        def data
          base_data.merge(button_payload_data)
        end

        def base_data
          { "conversation_id": @params[:conversation_id], "rts_channel": @params[:rts_channel] }.compact
        end

        def button_payload_data
          @params.dig(:feedback_button_payload)
        end
      end
    end
  end
end
