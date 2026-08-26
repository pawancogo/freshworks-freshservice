# frozen_string_literal: true
module UserFeedback
  class PostFeedbackService
    def initialize(params)
      @params = params
    end

    def call
      SidekiqWorker.enqueue(FreddyFeedbackWorker, feedback_data: payload, payload_version: Central::RuleSetConstant::PAYLOAD_VERSION["#{@params[:feedback_type]}"] || "1.0.0")
      success_message
    end

    private

    def payload
      base_payload = {
        "account_id": Account.current.id,
        "user_id": User.current.id,
        "prompt_io_trace_id": @params[:prompt_io_trace_id],
        "sentiment": @params[:sentiment],
        "selected_feedback": @params[:selected_feedback],
        "feedback_type": @params[:feedback_type],
        "additional_feedback": @params[:additional_feedback],
        "event_timestamp": Time.now.utc.iso8601(3)
      }
      base_payload.merge!(module_fields)
      base_payload
    end

    def module_fields
      {
        "module_id": @params[:module_id],
        "module_name": @params[:module_name]
      }
    end

    def success_message
      {
        message: I18n.t('validation.feedback_thank_you_message'),
        status: "created"
      }
    end
  end
end
