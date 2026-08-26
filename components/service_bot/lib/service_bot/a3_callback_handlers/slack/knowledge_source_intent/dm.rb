# frozen_string_literal: true

module ServiceBot
  module A3CallbackHandlers
    module Slack
      class KnowledgeSourceIntent
        class Dm < ServiceBot::A3CallbackHandlers::BaseIntent
          include ServiceBot::Message::Slack::StreamingMessageHandler

          def call
            ask_user_to_check_dm_in_channel
            set_va_scope_switch_metadata_in_redis
            post_see_results_button_in_channel
            post_knowledge_source_message_to_dm
          end

          private

          def ask_user_to_check_dm_in_channel
            return if dm_scope?
            ServiceBot::Actions::PostMessage.new(payload: ask_user_to_check_dm_payload).call
          end

          def post_see_results_button_in_channel
            return if conversational_support_enabled?
            SidekiqWorker.enqueue(ServiceBot::ExperienceHandler::PostAsyncMessageWorker, params: see_results_button_payload)
          end

          def post_knowledge_source_message_to_dm
            if slack_dm_streaming_enabled?
              post_or_update_message(payload)
            else
              ServiceBot::Actions::PostMessage.new(payload: payload).call
            end
          end

          def see_results_button_payload
            ServiceBot::Actions::MessagePayloadFactory.new(
              context: channel_context,
              template: :slack_redirect_to_tab,
              template_params: { tab_url: ServiceBot::Slack::DeepLinkUrlHelper.tab_url('messages'), button_name: I18n.t('common.go_to_app') }
            ).channel_ephemeral_payload
          end

          def ask_user_to_check_dm_payload
            ServiceBot::Actions::MessagePayloadFactory.new(
              context: channel_context,
              template: :simple_message,
              template_params: { message: I18n.t('answer_bot.templates.access_control_check_dm_msg') }
            ).channel_payload
          end

          def payload
            ServiceBot::Actions::MessagePayloadFactory.new(
              context: channel_context,
              template: :knowledge_source_message,
              template_params: ServiceBot::Services::A3::KnowledgeSourcePayload.new(params: @params).payload
            ).dm_payload.merge(options: ServiceBot.prevent_unfurl, reference_id: va_scope_switch_ref_id)
          end

          def va_scope_switch_ref_id
            return unless dm_thread_support_enabled?
            ServiceBot.va_scope_switch_ref_id(conversation_id)
          end

          def set_va_scope_switch_metadata_in_redis
            return unless dm_thread_support_enabled?
            ServiceBot::VaContextSwitchDataStore.new(params: @params).call
          end

          def dm_thread_support_enabled?
            group_scope? && ((Account.current.slack_dm_thread_support? && Account.current.va_summarize_enabled?) || Account.current.chat_ai_agent_studio_enabled?)
          end

          def conversational_support_enabled?
            (Account.current.conversational_support_in_slack_channel? && Account.current.va_summarize_enabled?) || Account.current.chat_ai_agent_studio_enabled?
          end
        end
      end
    end
  end
end
