# frozen_string_literal: true

module ServiceBot
  module FreddyCallbackHandlers
    module Gchat
      module SrMultiturnIntent
        class PublicHandler
          include ServiceBot::Message::Gchat::StreamingMessageHandler

          def initialize(params:)
            @params = params
          end

          def call
            post_multiturn_response
          end

          private

          def post_multiturn_response
            post_or_update_message(payload)
          end

          def payload
            ServiceBot::Actions::MessagePayloadFactory.new(
              context: channel_context,
              template: :gchat_simple_message,
              template_params: { message: message }
            ).channel_payload
          end

          def message
            @params[:responses].first[:message_text].gsub("\n", "\n\n")
          end
        end
      end
    end
  end
end
