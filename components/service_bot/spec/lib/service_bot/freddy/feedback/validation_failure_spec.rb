# frozen_string_literal: true

require 'spec_helper'
RSpec.describe ServiceBot::Freddy::Feedback::ValidationFailure do
  describe '#call' do
    it 'enqueues the sidekiq job' do
      expected_payload = {
        event_data: {
        },
        event_source: "freshchannels::slack",
        event_source_data: {
        },
        product: "freshservice",
        account_id: "1",
        conversation_id: 1234,
        feedback_type: "advice",
        event_type: "form_filling_validation_failure",
        is_helpful: false,
        group_id: 1234,
        message_id: 1234
      }
      allow(SidekiqWorker).to receive(:enqueue).with(ServiceBot::FreddyFeedbackWorker, feedback_data: hash_including(expected_payload)).and_return('success')
      output = ServiceBot::Freddy::Feedback::ValidationFailure.new(
        params: ActionController::Parameters.new(
          channel_context: {
            channel_type: 'SLACK'
          },
          event_source: "freshchannels::slack",
          group_id: 1234,
          conversation_id: 1234,
          message_id: 1234,
          is_helpful: false
        ),
        trace_id:'1234'
      ).call
      expect(output).to eq('success')
    end
  end
end
