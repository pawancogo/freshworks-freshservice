# frozen_string_literal: true

module ServiceBot
  module A3CallbackHandlers
    module Msteams
      module CreateServiceRequest
        class ConfirmationMessagePrivateHandler
          include ServiceBot::Message::Scope

          def initialize(params:)
            @params = params
          end

          def call
            ask_user_to_check_dm_in_channel
            set_va_scope_switch_metadata_in_redis
            notify_user
          end

          private

          def ask_user_to_check_dm_in_channel
            return if dm_scope?

            ServiceBot::Actions::PostMessage.new(payload: check_dm_payload).call
          end

          def notify_user
            ServiceBot::Msteams::SrCreatedMessage.new(
              params: @params.merge(
                context_switch_message: context_switch_message,
                show_ai_disclaimer: group_scope?
              )
            ).call
          end

          def check_dm_payload
            ServiceBot::Actions::MessagePayloadFactory.new(
              context: @params[:channel_context].merge(va_scope_switch_ref_id),
              template: :text_message,
              template_params: { message: I18n.t('answer_bot.templates.acl_check_dm_msg'), weight: 'Default' }
            ).teams_channel_payload
          end

          def context_switch_message
            ServiceBot::FreddyCallbackHandlers::Msteams::ContextSwitchMessageBuilder.new(params: @params).call
          end

          def set_va_scope_switch_metadata_in_redis
            return unless group_scope?

            ServiceBot::VaContextSwitchDataStore.new(params: @params).call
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
