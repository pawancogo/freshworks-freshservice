# frozen_string_literal: true

module ServiceBot
  module A3CallbackHandlers
    module Msteams
      class CreateServiceRequestIntent
        class V2DmHandler < ServiceBot::A3CallbackHandlers::BaseIntent
          include ServiceBot::Message::PayloadTypeResolver
          include CreateServiceRequestIntentHelper

          def call
            return delegate_to_confirmation_private_handler if ticket.present?

            ServiceBot::Actions::PostMessage.new(payload: payload).call
          end

          private

          def confirmation_handler_params
            @params.merge(
              conversation_id: conversation_id,
              query_text: markdown_text,
              ticket: ticket
            )
          end

          def payload
            if Account.current.mee_msteams_streaming?
              dm_or_streaming_payload(
                template: :simple_message_msteams,
                template_params: { message: message, weight: 'Default' }
              )
            else
              ServiceBot::Actions::MessagePayloadFactory.new(
                context: channel_context,
                template: :simple_message_msteams,
                template_params: { message: message, weight: 'Default' }
              ).teams_dm_payload
            end
          end

          def delegate_to_confirmation_private_handler
            ServiceBot::A3CallbackHandlers::Msteams::CreateServiceRequest::ConfirmationMessagePrivateHandler.new(
              params: confirmation_handler_params
            ).call
          end
        end
      end
    end
  end
end
