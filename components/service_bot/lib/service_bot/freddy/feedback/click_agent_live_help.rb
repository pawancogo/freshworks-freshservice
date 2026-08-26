# frozen_string_literal: true

module ServiceBot
  module Freddy
    class Feedback
      class ClickAgentLiveHelp
        include ServiceBot::Freddy::Feedback::DefaultPayload

        def initialize(params:, trace_id:)
          @params = params
          @account = Account.current
          @trace_id = trace_id
        end

        def call
          SidekiqWorker.enqueue(ServiceBot::FreddyFeedbackWorker, feedback_data: payload)
        end

        private

        def payload
          default_payload.merge(
            feedback_type: 'advice',
            event_type: 'agent_handover',
            is_helpful: @params[:is_helpful]
          )
        end
      end
    end
  end
end
