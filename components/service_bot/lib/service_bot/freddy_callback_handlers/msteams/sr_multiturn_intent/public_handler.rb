# frozen_string_literal: true
module ServiceBot
  module FreddyCallbackHandlers
    module Msteams
      module SrMultiturnIntent
        class PublicHandler
          def initialize(params:)
            @params = params
          end

          def call
            post_sr_multiturn_response
          end

          private

          def post_sr_multiturn_response
            ServiceBot::Actions::PostMessage.new(payload: payload).call
          end

          def payload
            ServiceBot::Actions::MessagePayloadFactory.new(
              context: @params[:channel_context],
              template: :sr_simple_message_msteams,
              template_params: ({ multiturn_message: message, show_ai_disclaimer: true })
            ).teams_channel_payload
          end

          def message
            @params[:responses].first[:message_text].gsub("\n", "\n\n")
          end
        end
      end
    end
  end
end
