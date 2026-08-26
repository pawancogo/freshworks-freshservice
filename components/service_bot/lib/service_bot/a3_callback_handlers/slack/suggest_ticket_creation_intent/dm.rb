# frozen_string_literal: true

module ServiceBot
  module A3CallbackHandlers
    module Slack
      class SuggestTicketCreationIntent
        class Dm < ServiceBot::A3CallbackHandlers::BaseIntent
          include ServiceBot::Message::Slack::StreamingMessageHandler

          def call
            post_suggest_ticket_creation_message
            post_raise_a_ticket_button
          end

          private

          def post_suggest_ticket_creation_message
            if slack_dm_streaming_enabled?
              post_or_update_message(suggest_ticket_creation_message_payload)
            else
              ServiceBot::Actions::PostMessage.new(payload: suggest_ticket_creation_message_payload).call
            end
          end

          def suggest_ticket_creation_message_payload
            ServiceBot::Actions::MessagePayloadFactory.new(
              context: channel_context,
              template: :simple_message,
              template_params: { message: message }
            ).dm_payload
          end

          def post_raise_a_ticket_button
            if slack_dm_streaming_enabled?
              post_or_update_message(payload)
            else
              ServiceBot::Actions::PostMessage.new(payload: payload).call
            end
          end

          def payload
            ServiceBot::Actions::MessagePayloadFactory.new(
              context: channel_context,
              template: :raise_a_ticket,
              template_params: template_params
            ).dm_payload
          end

          def template_params
            {
              action_id: "FS_SERVICE_BOT_RAISE_A_TICKET_IN_DM",
              group_id: group_id,
              parent_thread_id: parent_thread_id,
              trace_id: metadata_channel_context&.dig(:message_id),
              query_text: markdown_text,
              conversation_id: conversation_id,
              channel_unique_id: metadata_channel_context&.dig(:channel_unique_id)
            }
          end

          def group_id
            metadata_channel_context&.dig(:group_id).presence || scope_switch_group_id
          end

          def scope_switch_group_id
            return if parent_tenant_ticket_id.blank?

            scope_switch_data = BaseRedis.get_key(Redis::RedisKeys::VA_SCOPE_SWITCH % { account_id: Account.current, conversation_id: parent_tenant_ticket_id })
            return if scope_switch_data.blank?

            parse_scope_switch_json(scope_switch_data)&.dig('group_id')
          end

          def parse_scope_switch_json(json_string)
            JSON.parse(json_string)
          rescue JSON::ParserError, TypeError => e
            Rails.logger.error("SuggestTicketCreationIntent::Dm scope switch JSON parse error: #{e.message}")
            nil
          end
        end
      end
    end
  end
end
