# frozen_string_literal: true
module ServiceBot
  module Msteams
    module Notifications
      class TicketSurveyIframeNotification
        include ServiceBot::Msteams::Notifications::TicketNotificationHelper

        def initialize(args)
          @params = args
        end

        def call
          send_survey_link_in_iframe
        end

        private

        def send_survey_link_in_iframe
          ServiceBot::Actions::PostMessage.new(payload: payload).call
        end

        def payload
          ServiceBot::Actions::MessagePayloadFactory.new(
            context: dm_context,
            template: :ticket_survey_iframe,
            template_params: @params
          ).teams_dm_payload
        end
      end
    end
  end
end
