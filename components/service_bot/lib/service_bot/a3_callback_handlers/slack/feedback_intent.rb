# frozen_string_literal: true

module ServiceBot
  module A3CallbackHandlers
    module Slack
      class FeedbackIntent < ServiceBot::A3CallbackHandlers::BaseIntent
        include ServiceBot::Message::Slack::StreamingMessageHandler

        def call
          post_feedback_controls
        end

        private

        def post_feedback_controls
          # add delay to avoid feedback controls being posted too quickly
          sleep(1)
          if dm_scope?
            post_dm_feedback
          elsif group_scope? && context_switched? && dm_thread_id.present?
            post_feedback_controls_to_dm_thread
          else
            post_group_ephemeral_feedback
          end
        end

        def post_dm_feedback
          payload = feedback_factory_payload.dm_payload
          if slack_dm_streaming_enabled?
            post_or_update_message(payload)
          else
            ServiceBot::Actions::PostMessage.new(payload: payload).call
          end
        end

        def post_feedback_controls_to_dm_thread
          payload = feedback_factory_payload.dm_payload
          payload['realm_thread_id'] = dm_thread_id
          ServiceBot::Actions::PostMessage.new(payload: payload).call
        end

        def post_group_ephemeral_feedback
          ServiceBot::Actions::PostMessage.new(payload: feedback_factory_payload.channel_ephemeral_payload).call
        end

        def context_switched?
          BaseRedis.key_exists?(context_switch_key)
        end

        def dm_thread_id
          context_switch_data['dm_thread_id']
        end

        def context_switch_data
          @context_switch_data ||= begin
            raw_data = BaseRedis.get_key(context_switch_key)
            raw_data.present? ? JSON.parse(raw_data) : {}
          end
        end

        def context_switch_key
          @context_switch_key ||= Redis::RedisKeys::VA_SCOPE_SWITCH % {
            account_id: Account.current,
            conversation_id: conversation_id
          }
        end

        def feedback_factory_payload
          ServiceBot::Actions::MessagePayloadFactory.new(
            context: channel_context,
            template: :channel_summary_feedback_controls,
            template_params: feedback_template_params
          )
        end

        def feedback_template_params
          {
            feedback_controls: feedback_controls_hash,
            conversation_id: conversation_id,
            trace_id: quick_reply_payload[:uuid],
            data: quick_reply_payload,
            scope: scope,
            query_text: markdown_text,
            context: channel_context,
          }
        end

        def feedback_controls_hash
          {
            more_solution_articles: false,
            more_service_items: false,
            search_solution_articles: false,
            search_service_items: false,
            search_on_portal: false,
            show_thumbs_up: true,
            show_thumbs_down: true,
            hide_raise_a_ticket: true,
            v3_raise_ticket: Account.current.virtual_agent_v3?,
            agent_live_handover: Account.current.mee_agent_live_handover?
          }
        end

        # First quick-reply option payload (e.g. Yes/No) carries trace + query metadata from A3.
        def quick_reply_payload
          @quick_reply_payload ||= begin
            reply_contents = Array(first_message[:reply_contents])
            block = reply_contents.find { |r| r[:type].to_s == 'button_options' }
            return {}.with_indifferent_access unless block

            sections = block.dig(:data, :sections) || []
            contents = sections.flat_map { |s| Array(s[:contents]) }
            first = contents.first
            (first&.dig(:payload) || {}).with_indifferent_access
          end
        end
      end
    end
  end
end
