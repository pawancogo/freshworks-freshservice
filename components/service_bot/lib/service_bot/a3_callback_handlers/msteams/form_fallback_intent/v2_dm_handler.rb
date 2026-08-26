# frozen_string_literal: true

module ServiceBot
  module A3CallbackHandlers
    module Msteams
      class FormFallbackIntent
        class V2DmHandler < ServiceBot::A3CallbackHandlers::BaseIntent
          include ServiceBot::Message::PayloadTypeResolver

          def call
            ask_user_to_check_dm_in_channel
            set_va_scope_switch_metadata_in_redis
            post_form_fallback_response
          end

          private

          def post_form_fallback_response
            ServiceBot::Actions::PostMessage.new(payload: form_fill_payload).call
          end

          def form_fill_payload
            channel_context = (metadata_channel_context || {}.with_indifferent_access).merge(va_scope_switch_ref_id)
            merged_template_params = template_params.merge(context_switch_message: context_switch_message)
            if Account.current.mee_msteams_streaming?
              dm_or_streaming_payload(
                template: :teams_sr_partial_form_fill,
                template_params: merged_template_params,
                context: channel_context
              )
            else
              ServiceBot::Actions::MessagePayloadFactory.new(
                context: channel_context,
                template: :teams_sr_partial_form_fill,
                template_params: merged_template_params
              ).teams_dm_payload
            end
          end

          def template_params
            @template_params ||= TemplateParams.new(params: @params).call
          end

          def ask_user_to_check_dm_in_channel
            return if dm_scope?
            ServiceBot::Actions::PostMessage.new(payload: check_dm_payload).call
          end

          def check_dm_payload
            ServiceBot::Actions::MessagePayloadFactory.new(
              context: metadata_channel_context,
              template: :text_message,
              template_params: { message: I18n.t('answer_bot.templates.acl_check_dm_msg'), weight: 'Default' }
            ).teams_channel_payload
          end

          def set_va_scope_switch_metadata_in_redis
            return if dm_scope?
            ServiceBot::VaContextSwitchDataStore.new(params: @params).call
          end

          def va_scope_switch_ref_id
            {
              reference_id: group_scope? ? ServiceBot.va_scope_switch_ref_id(conversation_id) : nil
            }
          end

          def context_switch_message
            ServiceBot::FreddyCallbackHandlers::Msteams::ContextSwitchMessageBuilder.new(params: @params).call
          end
        end
      end
    end
  end
end
