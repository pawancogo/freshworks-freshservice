# frozen_string_literal: true

module ServiceBot
  module ExperienceHandler
    module Portal
      class Feedback
        include Concerns::FeedbackDedupConcern
        include ServiceBot::Helpers::AccountDomainHelper
        include ServiceBot::EventHandlers::Concerns::ChatAiAgentChannelConcern

        def initialize(params:)
          @params = params
          @account = Account.current
        end

        def call
          chat_ai_agent_deployed_in_account_level? ? send_feedback_to_a3 : send_feedback_to_freddy
          success_response
        end

        private

        def send_feedback_to_a3
          return if a3_feedback_already_sent?

          ServiceBot::A3::FeedbackApi.new(payload: a3_feedback_payload).call
          mark_a3_feedback_sent!
        end

        def a3_feedback_payload
          ServiceBot::A3::FeedbackPayloadBuilder.new(params: @params).build
        end

        def send_feedback_to_freddy
          ServiceBot::Freddy::Feedback.new(trace_id: @params['metadata']['trace_id'], params: feedback_params, property: :solution_suggestions_feedback).call
        end

        def feedback_params
          { event_source: event_source, is_helpful: helpful?, conversation_id: @params.dig(:metadata, :conversation_id), channel_type: @params.dig(:channel_type)}
        end

        def event_source
          ServiceBot::EVENT_SOURCE[@params['channel_type'].downcase.to_sym] || 'support_portal'
        end

        def helpful?
          @params['action_id'].eql?('FS_SERVICE_BOT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_SUPPORT_PORTAL_YES')
        end

        def success_response
          ServiceBot::ExperienceHandler::Portal::Response.new(@params, data: {}).call
        end
      end
    end
  end
end
