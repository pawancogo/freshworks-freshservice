# frozen_string_literal: true

require 'spec_helper'
RSpec.describe ServiceBot::Freddy::Feedback::PlaceRequestPartialForm do
  describe '#call' do
    it 'enqueues the sidekiq job with the feedback payload' do
      expected_payload = {
        event_data: {},
        event_source: 'freshchannels::slack',
        event_source_data: {},
        product: 'freshservice',
        account_id: '1',
        conversation_id: 1234,
        feedback_type: 'advice',
        event_type: 'partial_form_filling',
        is_helpful: nil,
        va_v3_enabled: false,
        message_id: '1234'
      }
      allow(SidekiqWorker).to receive(:enqueue).with(ServiceBot::FreddyFeedbackWorker, feedback_data: hash_including(expected_payload)).and_return('success')
      output = ServiceBot::Freddy::Feedback::PlaceRequestPartialForm.new(params: ActionController::Parameters.new(event_source: 'freshchannels::slack', conversation_id: 1234), trace_id: '1234').call
      expect(output).to eq('success')
    end
  end
end
