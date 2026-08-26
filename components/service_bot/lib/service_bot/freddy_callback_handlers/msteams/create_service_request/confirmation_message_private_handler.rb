# frozen_string_literal: true
module ServiceBot
  module FreddyCallbackHandlers
    module Msteams
      module CreateServiceRequest
        class ConfirmationMessagePrivateHandler
          include ServiceBot::Message::Scope
          def initialize(params:)
            @params = params
          end

          def call
            ask_user_to_check_dm_in_channel
            post_freddy_context_switch_event
            notify_user
          end

          private

          def ask_user_to_check_dm_in_channel
            return if dm_scope?
            ServiceBot::Actions::PostMessage.new(payload: check_dm_payload).call
          end

          def post_freddy_context_switch_event
            ServiceBot::FreddyCallbackHandlers::FreddyContextSwitchEvent.new(params: @params).call
          end

          def notify_user
            ServiceBot::Msteams::SrCreatedMessage.new(params: @params.merge({ context_switch_message: context_switch_message, show_ai_disclaimer: Account.current.conversational_support_in_msteams_channel? })).call
          end

          def check_dm_payload
            ServiceBot::Actions::MessagePayloadFactory.new(
              context: @params[:channel_context],
              template: :text_message,
              template_params: { message: I18n.t('answer_bot.templates.acl_check_dm_msg'), weight: 'Default' }
            ).teams_channel_payload
          end

          def context_switch_message
            ServiceBot::FreddyCallbackHandlers::Msteams::ContextSwitchMessageBuilder.new(params: @params).call
          end
        end
      end
    end
  end
end
