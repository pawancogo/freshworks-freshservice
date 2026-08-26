# frozen_string_literal: true

module ServiceBot
  module FreddyCallbackHandlers
    module Gchat
      module SrReviewIntent
        class PrivateHandler
          include ServiceBot::Message::Scope
          include ServiceBot::FreddyCallbackHandlers::SrReviewHelper
          include ServiceBot::Message::Gchat::StreamingMessageHandler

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

          # Replace the in-channel typing card with the "check DM" copy if the
          # streaming +stream_id+ is cached (group-scope context switch);
          # otherwise POST a fresh "check DM" message. Going through
          # +post_or_update_message+ (instead of +SrChannelScope+ which always
          # POSTs) keeps streaming intact: the loading typing card is consumed
          # and replaced in place, so no orphaned "One moment, please" card is
          # left behind, and the cached +stream_id+ is cleared so the
          # subsequent +post_sr_review+ POSTs fresh to the DM rather than
          # PUT-updating the channel message id with a DM payload (which used
          # to result in the SR review never reaching the user's DM).
          # DM-scope returns early — DM users see the SR review directly via
          # +post_sr_review+, no channel nudge needed.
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

          def set_va_scope_switch_metadata_in_redis
            return unless dm_thread_support_enabled?
            ServiceBot::VaContextSwitchDataStore.new(params: @params).call
          end

          def dm_thread_support_enabled?
            group_scope? && @account.va_summarize_enabled?
          end

          def post_sr_review
            post_or_update_message(sr_review_payload)
          end

          def sr_review_payload
            ServiceBot::Actions::MessagePayloadFactory.new(
              context: channel_context.merge(va_scope_switch_ref_id),
              template: :gchat_sr_review,
              template_params: SrReviewIntent::RenderedTemplateParams.build(
                template_params.merge(context_switch_message: context_switch_message)
              )
            ).dm_payload
          end

          def context_switch_message
            ServiceBot::FreddyCallbackHandlers::Gchat::ContextSwitchMessageBuilder.new(params: @params).call
          end

          def va_scope_switch_ref_id
            {
              reference_id: group_scope? ? ServiceBot.va_scope_switch_ref_id(@params[:conversation_id]) : nil
            }
          end
        end
      end
    end
  end
end
