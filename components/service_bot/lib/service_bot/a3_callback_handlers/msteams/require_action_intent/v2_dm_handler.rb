# frozen_string_literal: true

module ServiceBot
  module A3CallbackHandlers
    module Msteams
      class RequireActionIntent
        class V2DmHandler < ServiceBot::A3CallbackHandlers::BaseIntent
          include ServiceBot::Message::Scope
          include ServiceBot::Message::PayloadTypeResolver

          def call
            ask_user_to_check_dm_in_channel
            set_va_scope_switch_metadata_in_redis
            post_sr_multiturn_response
          end

          private

          def set_va_scope_switch_metadata_in_redis
            return unless group_scope?

            ServiceBot::VaContextSwitchDataStore.new(params: @params).call
          end

          def ask_user_to_check_dm_in_channel
            return if dm_scope?

            ServiceBot::Actions::PostMessage.new(payload: check_dm_payload).call
          end

          def post_sr_multiturn_response
            ServiceBot::Actions::PostMessage.new(payload: payload).call
          end

          def check_dm_payload
            ServiceBot::Actions::MessagePayloadFactory.new(
              context: @params[:channel_context],
              template: :text_message,
              template_params: { message: I18n.t('answer_bot.templates.acl_check_dm_msg'), weight: 'Default' }
            ).teams_channel_payload
          end

          def va_scope_switch_ref_id
            {
              reference_id: group_scope? ? ServiceBot.va_scope_switch_ref_id(conversation_id) : nil
            }
          end

          def payload
            payload_context = @params[:channel_context].merge(va_scope_switch_ref_id)
            template_params = {
              multiturn_message: message,
              context_switch_message: context_switch_message,
              show_ai_disclaimer: group_scope?
            }

            if Account.current.mee_msteams_streaming?
              dm_or_streaming_payload(
                template: :sr_simple_message_msteams,
                template_params: template_params,
                context: payload_context
              )
            else
              ServiceBot::Actions::MessagePayloadFactory.new(
                context: payload_context,
                template: :sr_simple_message_msteams,
                template_params: template_params
              ).teams_dm_payload
            end
          end

          def message
            @params[:responses].first[:message_text].gsub("\n", "\n\n")
          end

          def context_switch_message
            ServiceBot::FreddyCallbackHandlers::Msteams::ContextSwitchMessageBuilder.new(params: @params).call
          end
        end
      end
    end
  end
end
