# frozen_string_literal: true

module ServiceBot
  module A3CallbackHandlers
    module Msteams
      class UnknownIntent < ServiceBot::A3CallbackHandlers::BaseIntent
        include ServiceBot::Message::PayloadTypeResolver

        def call
          post_message
        end

        private

        def post_message
          post_action_class.new(payload: payload).call
        end

        # V1 collab POST only for DM; group always uses V2 PostMessage + MessagePayloadFactory.
        def post_action_class
          (dm_scope? && !v2_account?) ? ServiceBot::Actions::V1::PostMessage : ServiceBot::Actions::PostMessage
        end

        def v2_account?
          Account.current.msteams_v2_account?
        end

        def payload
          group_scope? ? group_payload : dm_payload_for_account_version
        end

        def dm_payload_for_account_version
          v2_account? ? dm_payload : v1_dm_payload
        end

        # V1 DM: same templates as Freddy UnknownIntent::Default — :simple_message_text when
        # conversational summarization is on, else :default_card with raise-ticket action.
        def v1_dm_payload
          ServiceBot::Message::PayloadFactory.new(
            template: v1_dm_template,
            values: v1_dm_values,
            to: channel_context&.dig(:user_email),
            params: payload_factory_params
          ).call
        end

        def v1_dm_template
          Account.current.va_summarize_enabled? ? :simple_message_text : :default_card
        end

        def v1_dm_values
          if v1_dm_template == :simple_message_text
            { message: messages }
          else
            {
              show_button: true,
              feedback_meta: v1_feedback_meta,
              raise_a_ticket: I18n.t('answer_bot.templates.raise_a_ticket'),
              message: messages
            }
          end
        end

        def v1_feedback_meta
          {
            account_id: Account.current.id,
            trace_id: v1_trace_id,
            is_helpful: false,
            query_text: v1_feedback_query_text,
            conversation_id: conversation_id.to_s
          }
        end

        def v1_trace_id
          @params[:product_ticket_id].presence ||
            channel_context&.dig(:fs_request_id).presence ||
            conversation_id.to_s
        end

        def v1_feedback_query_text
          channel_context&.dig(:markdown_text).presence || messages
        end

        def payload_factory_params
          @params.merge(channel_context: channel_context || {})
        end

        def group_payload
          ServiceBot::Actions::MessagePayloadFactory.new(
            context: channel_context,
            template: :simple_message_msteams,
            template_params: { message: messages, weight: 'Default' }
          ).teams_channel_payload
        end

        def dm_payload
          if Account.current.mee_msteams_streaming?
            dm_or_streaming_payload(
              template: :simple_message_msteams,
              template_params: { message: messages, weight: 'Default' }
            )
          else
            ServiceBot::Actions::MessagePayloadFactory.new(
              context: channel_context,
              template: :simple_message_msteams,
              template_params: { message: messages, weight: 'Default' }
            ).teams_dm_payload
          end
        end

        def messages
          I18n.t('answer_bot.templates.cant_find_anything')
        end
      end
    end
  end
end
