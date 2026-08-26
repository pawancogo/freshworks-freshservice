# frozen_string_literal: true

module ServiceBot
  module A3CallbackHandlers
    module Msteams
      class CreateServiceRequestIntent
        class Group < ServiceBot::A3CallbackHandlers::BaseIntent
          include CreateServiceRequestIntentHelper

          def call
            return delegate_to_freddy_public_handler if ticket.present?

            ServiceBot::Actions::PostMessage.new(payload: payload).call
          end

          def freddy_handler_params
            @params.merge(
              conversation_id: conversation_id,
              query_text: markdown_text,
              ticket: ticket
            )
          end

          private

          def delegate_to_freddy_public_handler
            ServiceBot::FreddyCallbackHandlers::Msteams::CreateServiceRequest::ConfirmationMessagePublicHandler.new(
              params: freddy_handler_params
            ).call
          end

          def payload
            ServiceBot::Actions::MessagePayloadFactory.new(
              context: channel_context,
              template: :simple_message_msteams,
              template_params: { message: message, weight: 'Default' }
            ).teams_channel_payload
          end
        end
      end
    end
  end
end
