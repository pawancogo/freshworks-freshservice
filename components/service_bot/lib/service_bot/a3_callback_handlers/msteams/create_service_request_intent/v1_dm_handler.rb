# frozen_string_literal: true

module ServiceBot
  module A3CallbackHandlers
    module Msteams
      class CreateServiceRequestIntent
        class V1DmHandler < ServiceBot::A3CallbackHandlers::BaseIntent
          def call
            ServiceBot::Actions::V1::PostMessage.new(payload: payload).call
          end

          private

          def payload
            ServiceBot::Message::PayloadFactory.new(
              template: :simple_message_text,
              values: { message: message, show_button: false },
              to: channel_context&.dig(:user_email),
              params: payload_factory_params
            ).call
          end

          def payload_factory_params
            @params.merge(channel_context: channel_context || {})
          end
        end
      end
    end
  end
end
