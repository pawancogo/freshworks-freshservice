# frozen_string_literal: true

module ServiceBot
  module Freddy
    class Feedback
      class ValidationFailure
        include ServiceBot::Freddy::Feedback::DefaultPayload

        def initialize(params:, trace_id:)
          @params = params
          @account = Account.current
          @trace_id = nil
        end

        def call
          Rails.logger.info(" FREDDY_VALIDATION_FAILURE_PAYLOAD uuid: #{Thread.current[:message_uuid]} payload: #{payload}")
          SidekiqWorker.enqueue(ServiceBot::FreddyFeedbackWorker, feedback_data: payload)
        end

        private

        def payload
          default_payload.merge(
            event_source: "freshchannels::#{ServiceBot::FreddyCallback.channel_type(@params)}",
            feedback_type: 'advice',
            event_type: 'form_filling_validation_failure',
            is_helpful: false,
            group_id: @params[:group_id],
            conversation_id: @params[:conversation_id],
            message_id: @params[:message_id],
          )
        end
      end
    end
  end
end
