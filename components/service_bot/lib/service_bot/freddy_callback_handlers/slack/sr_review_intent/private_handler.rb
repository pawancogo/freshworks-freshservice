# frozen_string_literal: true

module ServiceBot
  module FreddyCallbackHandlers
    module Slack
      module SrReviewIntent
        class PrivateHandler
          include ServiceBot::Message::Scope
          include ServiceBot::FreddyCallbackHandlers::SrReviewHelper
          include ServiceBot::Message::Slack::StreamingMessageHandler

          def initialize(params:)
            @params = params
            @account = Account.current
          end

          def call
            ask_user_to_check_dm_in_channel
            set_va_scope_switch_metadata_in_redis
            post_freddy_context_switch_event
            post_sr_review
          end

          private

          def ask_user_to_check_dm_in_channel
            ServiceBot::FreddyCallbackHandlers::Slack::SrChannelScope.new(params: @params).call
          end

          def post_freddy_context_switch_event
            return if dm_thread_support_enabled? || dm_scope?
            ServiceBot::FreddyCallbackHandlers::FreddyContextSwitchEvent.new(params: @params).call
          end

          def post_sr_review
            if Account.current.mee_slack_streaming?
              post_or_update_message(sr_review_payload)
            else
              ServiceBot::Actions::PostMessage.new(payload: sr_review_payload).call
            end
          end

          def sr_review_payload
            ServiceBot::Actions::MessagePayloadFactory.new(
              context: Account.current.mee_slack_streaming? ? channel_context.merge(va_scope_switch_ref_id) : @params[:channel_context].merge(va_scope_switch_ref_id),
              template: :sr_review,
              template_params: template_params.merge(context_switch_message: context_switch_message)
            ).dm_payload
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
            group_scope? && @account.slack_dm_thread_support?
          end
        end
      end
    end
  end
end
