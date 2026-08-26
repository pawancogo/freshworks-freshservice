# frozen_string_literal: true

module ServiceBot
  module A3CallbackHandlers
    module Slack
      class CreateServiceRequestIntent
        class Dm < ServiceBot::A3CallbackHandlers::BaseIntent
          include ServiceBot::Message::Slack::StreamingMessageHandler
          include CreateServiceRequestIntentHelper

          def call
            return delegate_to_confirmation_private_handler if ticket.present?

            ServiceBot::Actions::PostMessage.new(payload: payload).call
          end

          private

          def payload
            ServiceBot::Actions::MessagePayloadFactory.new(
              context: channel_context,
              template: :simple_message,
              template_params: { message: message }
            ).dm_payload
          end

          def delegate_to_confirmation_private_handler
            ServiceBot::A3CallbackHandlers::Slack::CreateServiceRequest::ConfirmationMessagePrivateHandler.new(
              params: confirmation_handler_params
            ).call
          end

          def confirmation_handler_params
            @params.merge(
              conversation_id: parent_tenant_ticket_id || conversation_id,
              query_text: markdown_text,
              ticket: ticket
            )
          end
        end
      end
    end
  end
end
