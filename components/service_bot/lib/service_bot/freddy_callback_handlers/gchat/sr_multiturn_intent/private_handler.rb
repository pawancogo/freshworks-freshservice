# frozen_string_literal: true

module ServiceBot
  module FreddyCallbackHandlers
    module Gchat
      module SrMultiturnIntent
        class PrivateHandler
          include ServiceBot::Message::Scope
          include ServiceBot::Message::Gchat::StreamingMessageHandler

          def initialize(params:)
            @params = params
          end

          def call
            ask_user_to_check_dm_in_channel
            set_va_scope_switch_metadata_in_redis
            post_freddy_context_switch_event
            post_multiturn_response
          end

          private

          def ask_user_to_check_dm_in_channel
            return if dm_scope?
            post_or_update_message(check_dm_in_channel_payload)
          end

          def check_dm_in_channel_payload
            ServiceBot::Actions::MessagePayloadFactory.new(
              context: @params[:channel_context],
              template: :gchat_simple_message,
              template_params: {
                message: I18n.t('answer_bot.templates.conversational_sr_dm_message')
              }
            ).channel_payload
          end

          def post_freddy_context_switch_event
            return if dm_thread_support_enabled?
            ServiceBot::FreddyCallbackHandlers::FreddyContextSwitchEvent.new(params: @params).call
          end

          def post_multiturn_response
            post_or_update_message(payload)
          end

          def set_va_scope_switch_metadata_in_redis
            return unless dm_thread_support_enabled?
            ServiceBot::VaContextSwitchDataStore.new(params: @params).call
          end

          def payload
            ServiceBot::Actions::MessagePayloadFactory.new(
              context: channel_context.merge(va_scope_switch_ref_id),
              template: :gchat_sr_simple_message,
              template_params: { user_handle: user_handle, message: message, context_switch_message: context_switch_message }
            ).dm_payload
          end

          def user_handle
            "@#{User.current.email.split('@').first}"
          end

          def message
            @params[:responses].first[:message_text].gsub("\n", "\n\n")
          end

          def context_switch_message
            ServiceBot::FreddyCallbackHandlers::Gchat::ContextSwitchMessageBuilder.new(params: @params).call
          end

          def va_scope_switch_ref_id
            {
              reference_id: dm_thread_support_enabled? ? ServiceBot.va_scope_switch_ref_id(@params[:conversation_id]) : nil
            }
          end

          def dm_thread_support_enabled?
            group_scope? && Account.current.va_summarize_enabled?
          end
        end
      end
    end
  end
end
