# frozen_string_literal: true

module ServiceBot
  module A3CallbackHandlers
    module Msteams
      class KnowledgeSourceIntent
        class V2DmHandler < ServiceBot::A3CallbackHandlers::BaseIntent
          include ServiceBot::Message::PayloadTypeResolver
          include KnowledgeSourceTemplateParams

          def call
            ask_user_to_check_dm_in_channel
            set_va_scope_switch_metadata_in_redis
            post_article_suggestions_to_dm
          end

          private

          def set_va_scope_switch_metadata_in_redis
            return unless group_scope?

            ServiceBot::VaContextSwitchDataStore.new(params: @params).call
          end

          def ask_user_to_check_dm_in_channel
            return if dm_scope?
            ServiceBot::Actions::PostMessage.new(payload: ask_user_to_check_dm_payload).call
          end

          def post_article_suggestions_to_dm
            ServiceBot::Actions::PostMessage.new(payload: payload).call
          end

          def ask_user_to_check_dm_payload
            ServiceBot::Actions::MessagePayloadFactory.new(
              context: channel_context,
              template: :text_message,
              template_params: {
                message_tab_url: ServiceBot::FreddyCallbackHandlers::Msteams::DeepLinkUrlHelper.message_tab_url,
                message: I18n.t('answer_bot.templates.access_control_check_dm_msg')
              }
            ).teams_channel_payload
          end

          def payload
            if Account.current.mee_msteams_streaming?
              dm_or_streaming_payload(
                context: channel_context.merge(va_scope_switch_ref_id),
                template: :knowledge_source_message_msteams,
                template_params: template_params
              )
            else
              ServiceBot::Actions::MessagePayloadFactory.new(
                context: channel_context.merge(va_scope_switch_ref_id),
                template: :knowledge_source_message_msteams,
                template_params: template_params
              ).teams_dm_payload
            end
          end

          def va_scope_switch_ref_id
            {
              reference_id: group_scope? ? ServiceBot.va_scope_switch_ref_id(conversation_id) : nil
            }
          end

          def template_params
            dm_scope? ? knowledge_source_template_params : knowledge_source_template_params.merge(context_switch_message: context_switch_message)
          end

          def context_switch_message
            ServiceBot::FreddyCallbackHandlers::Msteams::ContextSwitchMessageBuilder.new(params: @params).call
          end
        end
      end
    end
  end
end
