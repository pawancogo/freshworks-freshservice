# frozen_string_literal: true

module ServiceBot
  module FreddyCallbackHandlers
    module Gchat
      module SrPartialFormFillIntent
        class PrivateHandler
          include ServiceBot::Message::Scope
          include ServiceBot::Message::Gchat::StreamingMessageHandler

          def initialize(params:)
            @params = params
            @account = Account.current
          end

          def call
            ask_user_to_check_dm_in_channel
            set_va_scope_switch_metadata_in_redis
            post_freddy_context_switch_event
            post_form_fill_response
          end

          private

          def ask_user_to_check_dm_in_channel
            return if @params[:channel_context][:scope].eql?('DM')
            post_ask_user_to_check_dm
          end

          def post_ask_user_to_check_dm
            ServiceBot::Actions::PostMessage.new(payload: payload).call
          end

          def payload
            ServiceBot::Actions::MessagePayloadFactory.new(
              context: @params[:channel_context],
              template: :simple_message,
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
            group_scope? && Account.current.va_summarize_enabled?
          end

          def post_form_fill_response
            post_or_update_message(post_form_fill_payload)
          end

          def post_form_fill_payload
            ServiceBot::Actions::MessagePayloadFactory.new(
              context: channel_context.merge(va_scope_switch_ref_id),
              template: :gchat_sr_partial_form_fill,
              template_params: template_params.merge(context_switch_message: context_switch_message)
            ).dm_payload
          end

          def template_params
            ServiceBot::FreddyCallbackHandlers::Gchat::SrPartialFormFillIntent::TemplateParams.new(params: @params).call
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
