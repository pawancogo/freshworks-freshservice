# frozen_string_literal: true

require 'spec_helper'
RSpec.describe ServiceBot::Freddy::Feedback::SolutionSuggestionsFeedback do

  def expected_keys
    %i(event_timestamp event_data event_source event_source_data product account_id action_epoch message_id feedback_type event_type is_helpful conversation_id va_v3_enabled)
  end

  def trace_id
    '5a64bdfe-4e1d-4023-9e4f-e9f045d5a34d'
  end

  def params
    { event_source: ServiceBot::EVENT_SOURCE[:slack], is_helpful: true }
  end

  def output_payload(params:)
    {
      event_timestamp: nil,
      action_epoch: nil,
      event_data: {
      },
      event_source: params[:event_source],
      event_source_data: {
      },
      product: 'freshservice',
      account_id: @account.id.to_s,
      message_id: trace_id,
      conversation_id: nil,
      feedback_type: 'advice',
      event_type: 'user_direct_feedback',
      is_helpful: params[:is_helpful],
      va_v3_enabled: false
    }
  end

  describe '#call' do
    it 'sends feedback' do
      @account.make_current
      solution_suggestions_feedback = ServiceBot::Freddy::Feedback::SolutionSuggestionsFeedback.new(trace_id: trace_id, params: params)
      expect(solution_suggestions_feedback.call).to be_truthy
    end

    it 'sends the feedback payload' do
      @account.make_current
      solution_suggestions_feedback = ServiceBot::Freddy::Feedback::SolutionSuggestionsFeedback.new(trace_id: trace_id, params: params)
      output = solution_suggestions_feedback.send(:payload)
      expected_output = output_payload(params: params)
      expect(output.keys).to match_array(expected_output.keys)
      output_without_timestamp = output.slice(*(expected_output.keys - [:event_timestamp, :action_epoch]))
      expect(output_without_timestamp).to eq(expected_output.except(:event_timestamp, :action_epoch))
    end
  end
end
