# frozen_string_literal: true

module ServiceBot
  module A3CallbackHandlers
    module Msteams
      class FeedbackIntent
        class V1DmHandler < ServiceBot::A3CallbackHandlers::BaseIntent
          include FeedbackIntent::FeedbackTemplateParams

          FEEDBACK_ACTION_ID_PREFIX = 'FS_SERVICE_BOT_MSTEAMS_SOLUTION_SUGGESTIONS_FEEDBACK_IN_'

          def call
            sleep(1)
            ServiceBot::Actions::V1::PostMessage.new(payload: feedback_payload).call
          end

          private

          def feedback_payload
            ServiceBot::Message::PayloadFactory.new(
              template: :a3_msteams_feedback_buttons,
              values: feedback_values,
              to: channel_context&.dig(:user_email),
              params: payload_factory_params
            ).call
          end

          def feedback_values
            feedback_template_params.merge(
              thumbs_up_action_id: "#{FEEDBACK_ACTION_ID_PREFIX}#{scope}_YES",
              thumbs_down_action_id: "#{FEEDBACK_ACTION_ID_PREFIX}#{scope}_NO",
              virtual_agent_v3_enabled: Account.current.virtual_agent_v3?
            )
          end

          # Adapt A3 params (channel_context lives under :metadata) to the shape
          # ServiceBot::Message::PayloadFactory expects (channel_context at root).
          def payload_factory_params
            @params.merge(channel_context: channel_context || {})
          end
        end
      end
    end
  end
end
