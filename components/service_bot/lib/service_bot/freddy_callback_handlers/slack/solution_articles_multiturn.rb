# frozen_string_literal: true

module ServiceBot
  module FreddyCallbackHandlers
    module Slack
      class SolutionArticlesMultiturn
        include ServiceBot::Message::Scope
        include ServiceBot::Message::Slack::StreamingMessageHandler
        def initialize(params:)
          @params = params
        end

        def call
          post_multiturn_payload
        end

        private

        def post_multiturn_payload
          if Account.current.mee_slack_streaming?
            post_or_update_message(multiturn_payload)
          else
            ServiceBot::Actions::PostMessage.new(payload: multiturn_payload).call
          end
        end

        def multiturn_payload
          @_multiturn_payload ||= ServiceBot::Actions::MessagePayloadFactory.new(
            context: Account.current.mee_slack_streaming? ? channel_context : @params[:channel_context],
            template: :simple_message,
            template_params: { message: message }
          ).dm_payload
        end

        def message
          @params[:responses].first[:intent_meta][:summarized_content]
        end
      end
    end
  end
end
