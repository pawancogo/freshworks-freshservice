# frozen_string_literal: true

module ServiceBot
  module A3CallbackHandlers
    module Msteams
      class SuggestTicketCreationIntent < ServiceBot::A3CallbackHandlers::BaseIntent
        include ServiceBot::Message::PayloadTypeResolver

        def call
          store_ticket_summary_in_redis
          if reply_to_id.present?
            ServiceBot::Actions::TeamsHooks.new(payload: card_replace_payload.merge(view_id: reply_to_id)).call
          else
            post_action_class.new(payload: suggest_ticket_payload).call
          end
        end

        private

        # V1 collab POST for DM only; group stays on V2 PostMessage + MessagePayloadFactory.
        def post_action_class
          (dm_scope? && !v2_account?) ? ServiceBot::Actions::V1::PostMessage : ServiceBot::Actions::PostMessage
        end

        def v2_account?
          Account.current.msteams_v2_account?
        end

        def reply_to_id
          metadata_channel_context&.dig(:reply_to_id).presence
        end

        def card_replace_payload
          return suggest_ticket_message.teams_channel_payload if group_scope?
          suggest_ticket_message.teams_dm_payload
        end

        def suggest_ticket_payload
          return suggest_ticket_message.teams_channel_payload if group_scope?
          return v1_dm_suggest_ticket_payload unless v2_account?

          if Account.current.mee_msteams_streaming?
            dm_or_streaming_payload(
              template: :simple_message_msteams,
              template_params: suggest_ticket_template_params
            )
          else
            suggest_ticket_message.teams_dm_payload
          end
        end

        def v1_dm_suggest_ticket_payload
          ServiceBot::Message::PayloadFactory.new(
            template: :a3_msteams_suggest_ticket_creation,
            values: v1_suggest_ticket_values,
            to: channel_context&.dig(:user_email),
            params: payload_factory_params
          ).call
        end

        def v1_suggest_ticket_values
          p = suggest_ticket_template_params
          {
            message: p[:message].to_s,
            weight: (p[:weight].presence || 'Bolder').to_s,
            show_raise_ticket: ActiveModel::Type::Boolean.new.cast(p[:show_button]),
            button_name: p[:button_name].to_s,
            action_id: p[:action_id].to_s,
            description: p[:description].to_s,
            trace_id: p[:trace_id].to_s,
            conversation_id: p[:conversation_id].to_s
          }
        end

        def payload_factory_params
          @params.merge(channel_context: channel_context || {})
        end

        def suggest_ticket_message
          ServiceBot::Actions::MessagePayloadFactory.new(
            context: channel_context,
            template: :simple_message_msteams,
            template_params: suggest_ticket_template_params
          )
        end

        def suggest_ticket_template_params
          msg = message.presence || I18n.t('answer_bot.templates.raise_a_ticket_message')
          context = channel_context.presence || {}.with_indifferent_access
          trace = context[:request_id].presence || context[:fs_request_id]
          summary = ticket_summary
          subject_text = summary.present? ? summary[:subject].to_s : ''
          {
            message: ActionController::Base.helpers.strip_tags(msg.to_s),
            weight: 'Default',
            show_button: true,
            button_name: I18n.t('answer_bot.templates.raise_a_ticket'),
            action_id: 'FS_SERVICE_BOT_MSTEAMS_CREATE_ADMISSIONS_TICKET',
            trace_id: trace,
            conversation_id: conversation_id,
            channel_unique_id: context[:channel_unique_id],
            description: ActionController::Base.helpers.strip_tags(subject_text)
          }
        end

        def ticket_summary
          @params.dig(:intent_params, :ticket_summary).presence || {}
        end

        def store_ticket_summary_in_redis
          return if ticket_summary.blank? || conversation_id.blank?
          ::Freddy::GenerativeAi::PrefilledIncidentSummaryHandler.new(
            params: {
              context: { conversation_id: conversation_id },
              messages: {
                subject: ticket_summary[:subject].presence || '',
                conversation_summary: ticket_summary[:description].presence || ''
              }
            }
          ).call
        end
      end
    end
  end
end
