# frozen_string_literal: true

module ServiceBot
  module Collaboration
    module MessagePayload
      def collaboration_payload_ms_teams
        {
          thread_parent_message: {
            body: '-',
            ext_body: { realm => { type: "ADAPTIVE_CARD", card_info: render_block_kit }},
            post_as: 'BOT',
            opt: 'INTERNAL_AND_EXTERNAL',
            metadata: nil,
            source: ServiceBot::Collaboration::Constants::FRESHSERVICE,
            user_add: nil,
            type: ServiceBot::Collaboration::Constants::NORMAL_MESSAGE_TYPE
          },
          thread: { context: true },
          conversation: { type: ServiceBot::Collaboration::Constants::CONVERSATION_CONTEXT_THREAD_LEVEL_TYPE, ext_info: @context[:ext_info] }
        }
      end

      def collaboration_payload_slack
        {
          thread_parent_message: collaboration_thread_parent_message_slack,
          thread: { context: true },
          conversation: { type: ServiceBot::Collaboration::Constants::CONVERSATION_CONTEXT_THREAD_LEVEL_TYPE, ext_info: @context[:ext_info] },
          message: collaboration_message_slack
        }
      end

      def collaboration_thread_parent_message_slack
        {ext_body: { realm => render_block_kit}}.merge(collaboration_message_common_payload)
      end

      def collaboration_message_slack
        {ext_body: { realm => {text: @template_params[:reply_message]} }}.merge(collaboration_message_common_payload)
      end

      def collaboration_message_common_payload
        {
          body: '-',
          post_as: 'BOT',
          opt: 'INTERNAL_AND_EXTERNAL',
          metadata: nil,
          source: ServiceBot::Collaboration::Constants::FRESHSERVICE,
          user_add: nil,
          type: ServiceBot::Collaboration::Constants::NORMAL_MESSAGE_TYPE
        }
      end

      def collaboration_thread_message_slack
        {
          ext_body: {
            realm => render_block_kit
          }
        }
      end

      def collaboration_thread_message_ms_teams
        {
          ext_body: {
            realm => {
              type: "ADAPTIVE_CARD", card_info: render_block_kit
            }
          }
        }
      end

      def collaboration_thread_message_payload
        {
          thread_parent_message: nil,
          thread: {
            context: true,
            id: @context[:thread_id]
          },
          conversation: nil,
          message: safe_send("collaboration_thread_message_#{@context[:channel_type]}").merge(collaboration_message_common_payload)
        }
      end
    end
  end
end
