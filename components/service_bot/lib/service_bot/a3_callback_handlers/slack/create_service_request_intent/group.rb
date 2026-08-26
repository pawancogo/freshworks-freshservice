# frozen_string_literal: true

module ServiceBot
  module A3CallbackHandlers
    module Slack
      class CreateServiceRequestIntent
        class Group < ServiceBot::A3CallbackHandlers::BaseIntent
          include ServiceBot::Message::Slack::StreamingMessageHandler
          include CreateServiceRequestIntentHelper

          def call
            return delegate_to_freddy_public_handler if ticket.present?

            # Fallback for malformed annotation payloads where ticket details are unavailable.
            if Account.current.slack_group_streaming?
              post_or_update_message(payload)
            else
              ServiceBot::Actions::PostMessage.new(payload: payload).call
            end
          end

          private

          def delegate_to_freddy_public_handler
            ServiceBot::FreddyCallbackHandlers::Slack::CreateServiceRequest::ConfirmationMessagePublicHandler.new(
              params: freddy_handler_params
            ).call
          end

          def freddy_handler_params
            @params.merge(
              conversation_id: conversation_id,
              query_text: markdown_text,
              ticket: ticket
            )
          end

          def payload
            ServiceBot::Actions::MessagePayloadFactory.new(
              context: channel_context,
              template: :simple_message,
              template_params: { message: message }
            ).channel_payload
          end
        end
      end
    end
  end
end
