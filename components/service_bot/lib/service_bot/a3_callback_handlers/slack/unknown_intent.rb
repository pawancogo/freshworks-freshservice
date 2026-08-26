# frozen_string_literal: true

module ServiceBot
  module A3CallbackHandlers
    module Slack
      class UnknownIntent < ServiceBot::A3CallbackHandlers::BaseIntent
        include ServiceBot::Message::Slack::StreamingMessageHandler

        def call
          post_message
        end

        private

        def post_message
          if slack_streaming_updates_placeholder?
            post_or_update_message(payload)
          else
            ServiceBot::Actions::PostMessage.new(payload: payload).call
          end
        end

        def slack_streaming_updates_placeholder?
          dm_scope? ? slack_dm_streaming_enabled? : Account.current.slack_group_streaming?
        end

        def payload
          group_scope? ? template.channel_payload : template.dm_payload
        end

        def template
          ServiceBot::Actions::MessagePayloadFactory.new(
            context: channel_context,
            template: :simple_message,
            template_params: { message: I18n.t('answer_bot.templates.cant_find_anything') }
          )
        end
      end
    end
  end
end
