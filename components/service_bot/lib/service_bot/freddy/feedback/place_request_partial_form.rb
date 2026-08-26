# frozen_string_literal: true

module ServiceBot
  module Freddy
    class Feedback
      class PlaceRequestPartialForm
        include ServiceBot::Freddy::Feedback::DefaultPayload

        def initialize(params:, trace_id:)
          @params = params
          @account = Account.current
          @trace_id = trace_id
        end

        def call
          Rails.logger.info(" FREDDY_VALIDATION_FAILURE_PAYLOAD uuid: #{Thread.current[:message_uuid]} payload: #{payload}")
          SidekiqWorker.enqueue(ServiceBot::FreddyFeedbackWorker, feedback_data: payload)
        end

        private

        def payload
          default_payload.merge(feedback_type: 'advice', event_type: 'partial_form_filling', is_helpful: nil)
        end
      end
    end
  end
end
