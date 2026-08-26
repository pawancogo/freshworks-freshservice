# frozen_string_literal: true

module ServiceBot
  module FreddyCallbackHandlers
    module Gchat
      module Smalltalk
        class Dm
          include ServiceBot::FreddyCallbackHandlers::Gchat::ServiceItems::Payload
          include ServiceBot::Message::Gchat::StreamingMessageHandler
          def initialize(params:)
            @params = params
          end

          def call
            post_smalltalk
          end

          private

          def post_smalltalk
            post_or_update_message(smalltalk_payload)
          end

          def smalltalk_payload
            ServiceBot::Actions::MessagePayloadFactory.new(
              context: channel_context,
              template: :gchat_simple_message,
              template_params: { message: message }
            ).dm_payload
          end

          def message
            @params[:responses].first[:message_text]
          end
        end
      end
    end
  end
end
