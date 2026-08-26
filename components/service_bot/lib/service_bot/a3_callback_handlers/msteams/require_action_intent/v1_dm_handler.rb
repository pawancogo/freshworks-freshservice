# frozen_string_literal: true

module ServiceBot
  module A3CallbackHandlers
    module Msteams
      class RequireActionIntent
        class V1DmHandler < ServiceBot::A3CallbackHandlers::BaseIntent
          def call
            ServiceBot::Actions::V1::PostMessage.new(payload: payload).call
          end

          private

          def payload
            ServiceBot::Message::PayloadFactory.new(
              template: :simple_message_text,
              values: { message: message, show_button: false },
              to: ServiceBot.email_from_params(@params),
              params: @params
            ).call
          end

          def message
            @params[:responses].first[:message_text].gsub("\n", "\n\n")
          end
        end
      end
    end
  end
end
