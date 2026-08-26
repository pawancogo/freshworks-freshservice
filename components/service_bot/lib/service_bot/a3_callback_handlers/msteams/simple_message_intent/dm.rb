# frozen_string_literal: true

module ServiceBot
  module A3CallbackHandlers
    module Msteams
      class SimpleMessageIntent
        class Dm < ServiceBot::A3CallbackHandlers::BaseIntent
          include ServiceBot::Message::PayloadTypeResolver

          def call
            if reply_to_id.present?
              ServiceBot::Actions::TeamsHooks.new(payload: simple_dm_payload.merge(view_id: reply_to_id)).call
            else
              ServiceBot::Actions::PostMessage.new(payload: v2_payload).call
            end
          end

          private

          def reply_to_id
            metadata_channel_context&.dig(:reply_to_id).presence
          end

          def simple_dm_payload
            ServiceBot::Actions::MessagePayloadFactory.new(
              context: channel_context,
              template: :simple_message_msteams,
              template_params: { message: message, weight: 'Default' }
            ).teams_dm_payload
          end

          def v2_payload
            if Account.current.mee_msteams_streaming?
              dm_or_streaming_payload(
                template: :simple_message_msteams,
                template_params: { message: message, weight: 'Default' }
              )
            else
              simple_dm_payload
            end
          end
        end
      end
    end
  end
end
