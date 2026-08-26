# frozen_string_literal: true

module ServiceBot
  module FreddyCallbackHandlers
    module Slack
      module SrMultiturnIntent
        class PrivateHandler
          include ServiceBot::Message::Scope
          include ServiceBot::Message::Slack::StreamingMessageHandler

          def initialize(params:)
            @params = params
          end

          def call
            ask_user_to_check_dm_in_channel
            post_freddy_context_switch_event
            set_va_scope_switch_metadata_in_redis
            post_multiturn_response
          end

          private

          def ask_user_to_check_dm_in_channel
            ServiceBot::FreddyCallbackHandlers::Slack::SrChannelScope.new(params: @params).call
          end

          def post_freddy_context_switch_event
            return if dm_thread_support_enabled? || dm_scope?
            ServiceBot::FreddyCallbackHandlers::FreddyContextSwitchEvent.new(params: @params).call
          end

          def post_multiturn_response
            if Account.current.mee_slack_streaming?
              post_or_update_message(payload)
            else
              ServiceBot::Actions::PostMessage.new(payload: payload).call
            end
          end

          def payload
            ServiceBot::Actions::MessagePayloadFactory.new(
              context: Account.current.mee_slack_streaming? ? channel_context.merge(va_scope_switch_ref_id) : @params[:channel_context].merge(va_scope_switch_ref_id),
              template: :sr_simple_message,
              template_params: { message: message, context_switch_message: context_switch_message }
            ).dm_payload
          end

          def message
            @params[:responses].first[:message_text].gsub("\n", "\n\n")
          end

          def context_switch_message
            ServiceBot::FreddyCallbackHandlers::Slack::ContextSwitchMessageBuilder.new(params: @params).call
          end

          def va_scope_switch_ref_id
            {
              reference_id: dm_thread_support_enabled? ? ServiceBot.va_scope_switch_ref_id(@params[:conversation_id]) : nil
            }
          end

          def set_va_scope_switch_metadata_in_redis
            return unless dm_thread_support_enabled?
            ServiceBot::VaContextSwitchDataStore.new(params: @params).call
          end

          def dm_thread_support_enabled?
            group_scope? && Account.current.slack_dm_thread_support?
          end
        end
      end
    end
  end
end
