# frozen_string_literal: true
module ServiceBot
  module Slack
    module Notifications
      module Dm
        class TicketSurvey
          include ServiceBot::Slack::Notifications::Dm::NotificationsHelper

          def initialize(params:)
            @params = params
          end

          def call
            send_ticket_survey_notification
          end

          private

          def send_ticket_survey_notification
            ServiceBot::Actions::PostMessage.new(payload: survey_notification_payload).call
          end

          def channel_context
            {
              user_email: User.current.email,
              channel_type: 'SLACK'
            }
          end

          def survey_notification_payload
            ServiceBot::Actions::MessagePayloadFactory.new(
              context: channel_context,
              template: :ticket_survey,
              template_params: @params[:options]
            ).dm_payload
          end
        end
      end
    end
  end
end
