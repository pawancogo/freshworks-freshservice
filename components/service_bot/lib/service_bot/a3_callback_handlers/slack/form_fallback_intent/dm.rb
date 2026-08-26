# frozen_string_literal: true

module ServiceBot
  module A3CallbackHandlers
    module Slack
      class FormFallbackIntent
        class Dm < ServiceBot::A3CallbackHandlers::BaseIntent
          include ServiceBot::Message::Slack::StreamingMessageHandler

          def call
            ask_user_to_check_dm_in_channel
            set_va_scope_switch_metadata_in_redis
            post_form_fallback_response
          end

          private

          def post_form_fallback_response
            if slack_dm_streaming_enabled?
              post_or_update_message(payload)
            else
              ServiceBot::Actions::PostMessage.new(payload: payload).call
            end
          end

          def payload
            factory_context = channel_context.presence || metadata_channel_context || {}
            ServiceBot::Actions::MessagePayloadFactory.new(
              context: factory_context.merge(va_scope_switch_ref_id),
              template: :sr_partial_form_fill,
              template_params: template_params
            ).dm_payload
          end

          def template_params
            TemplateParams.new(params: @params).call.merge(context_switch_message: context_switch_message)
          end

          def ask_user_to_check_dm_in_channel
            ServiceBot::FreddyCallbackHandlers::Slack::SrChannelScope.new(params: @params).call
          end

          def set_va_scope_switch_metadata_in_redis
            return unless group_scope?

            ServiceBot::VaContextSwitchDataStore.new(params: @params).call
          end

          def va_scope_switch_ref_id
            {
              reference_id: group_scope? ? ServiceBot.va_scope_switch_ref_id(conversation_id) : nil
            }
          end

          def context_switch_message
            ServiceBot::FreddyCallbackHandlers::Slack::ContextSwitchMessageBuilder.new(params: @params).call
          end
        end
      end
    end
  end
end
