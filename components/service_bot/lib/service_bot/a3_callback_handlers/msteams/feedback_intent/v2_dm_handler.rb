# frozen_string_literal: true

module ServiceBot
  module A3CallbackHandlers
    module Msteams
      class FeedbackIntent
        class V2DmHandler < ServiceBot::A3CallbackHandlers::BaseIntent
          include ServiceBot::Message::PayloadTypeResolver
          include FeedbackIntent::FeedbackTemplateParams

          def call
            sleep(1)
            ServiceBot::Actions::PostMessage.new(payload: feedback_payload).call
          end

          private

          def feedback_payload
            if Account.current.mee_msteams_streaming?
              dm_or_streaming_payload(
                template: :summarised_feedback_controls,
                template_params: feedback_template_params
              )
            else
              feedback_message.teams_dm_payload
            end
          end

          def feedback_message
            ServiceBot::Actions::MessagePayloadFactory.new(
              context: channel_context,
              template: :summarised_feedback_controls,
              template_params: feedback_template_params
            )
          end
        end
      end
    end
  end
end
