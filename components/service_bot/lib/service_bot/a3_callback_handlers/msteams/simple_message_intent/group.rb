# frozen_string_literal: true

module ServiceBot
  module A3CallbackHandlers
    module Msteams
      class SimpleMessageIntent
        class Group < ServiceBot::A3CallbackHandlers::BaseIntent
          def call
            if reply_to_id.present?
              ServiceBot::Actions::TeamsHooks.new(payload: payload.merge(view_id: reply_to_id)).call
            else
              ServiceBot::Actions::PostMessage.new(payload: payload).call
            end
          end

          private

          def reply_to_id
            metadata_channel_context&.dig(:reply_to_id).presence
          end

          def payload
            ServiceBot::Actions::MessagePayloadFactory.new(
              context: channel_context,
              template: :simple_message_msteams,
              template_params: {
                message: message,
                weight: 'Default'
              }
            ).teams_channel_payload
          end
        end
      end
    end
  end
end
