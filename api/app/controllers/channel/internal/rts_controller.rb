# frozen_string_literal: true
module Channel
  module Internal
    class RtsController < ApiApplicationController
      include Channel::Internal::InternalServicesConcern
      skip_before_action :load_object, only: [:rts]
      before_action :require_feature

      def rts
        @response_data = {
          rts_account_id: chatbot_settings.rts_account_id,
          rts_key: chatbot_settings.rts_key
        }
        render '/response'
      end

      private

      def require_feature
        render_request_error(:require_feature, 403) unless Account.current.features_included?(:journeys)
      end

      def chatbot_settings
        @chatbot_setting ||= current_account.chatbot_setting
      end
    end
  end
end
