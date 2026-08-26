# frozen_string_literal: true

module ServiceBot
  module A3CallbackHandlers
    module Slack
      class SimpleMessageIntent
        class Dm < ServiceBot::A3CallbackHandlers::BaseIntent
          include ServiceBot::Message::Slack::StreamingMessageHandler

          def call
            if slack_dm_streaming_enabled?
              post_or_update_message(payload)
            else
              ServiceBot::Actions::PostMessage.new(payload: payload).call
            end
          end

          private

          def payload
            ServiceBot::Actions::MessagePayloadFactory.new(
              context: channel_context,
              template: :simple_message,
              template_params: { message: message }
            ).dm_payload
          end
        end
      end
    end
  end
end
