# frozen_string_literal: true

module ServiceBot
  module A3CallbackHandlers
    module Slack
      class StaticActionsIntent
        class Dm < ServiceBot::A3CallbackHandlers::BaseIntent
          include ServiceBot::Message::Slack::StreamingMessageHandler

          def call
            post_message
          end

          private

          def post_message
            ServiceBot::Actions::PostMessage.new(payload: payload).call
          end

          def payload
            ServiceBot::Actions::MessagePayloadFactory.new(
              context: channel_context,
              template: :goto_home_page,
              template_params: template_params
            ).dm_payload
          end

          def template_params
            {
              user_name: User.current.name,
              trace_id: metadata_channel_context.dig(:message_id),
              query_text: markdown_text,
              conversation_id: conversation_id
            }
          end
        end
      end
    end
  end
end
