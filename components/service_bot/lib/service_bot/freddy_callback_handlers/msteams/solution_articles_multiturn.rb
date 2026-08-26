# frozen_string_literal: true

module ServiceBot
  module FreddyCallbackHandlers
    module Msteams
      class SolutionArticlesMultiturn
        def initialize(params:)
          @params = params
        end

        def call
          post_message
        end

        private

        def post_message
          ServiceBot::Actions::V1::PostMessage.new(payload: message_payload).call
        end

        def message_payload
          ServiceBot::Message::PayloadFactory.new(values: message, type: :text, to: ServiceBot.email_from_params(@params), params: @params).call
        end

        def message
          @params[:responses].first[:intent_meta][:summarized_content]
        end
      end
    end
  end
end
