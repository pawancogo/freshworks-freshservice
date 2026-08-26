# frozen_string_literal: true

require 'rails_helper'

RSpec.describe ServiceBot::Freddy::Feedback::ClickAgentLiveHelp, type: :unit do
  let(:params) { { is_helpful: true } }
  let(:trace_id) { 'trace-123' }
  let(:account) { double('Account') }
  let(:default_payload) { { trace_id: trace_id, user_id: 42 } }
  let(:payload_result) do
    {
      trace_id: trace_id,
      user_id: 42,
      feedback_type: 'advice',
      event_type: 'agent_handover',
      is_helpful: true
    }
  end

  subject(:click_feedback) { described_class.new(params: params, trace_id: trace_id) }

  before do
    # mock Account.current
    allow(Account).to receive(:current).and_return(account)

    # stub the default_payload mixin method
    allow(click_feedback).to receive(:default_payload).and_return(default_payload)
  end

  describe '#initialize' do
    it 'sets @params, @account, and @trace_id correctly' do
      instance = described_class.new(params: params, trace_id: trace_id)
      expect(instance.instance_variable_get(:@params)).to eq(params)
      expect(instance.instance_variable_get(:@account)).to eq(account)
      expect(instance.instance_variable_get(:@trace_id)).to eq(trace_id)
    end
  end

  describe '#call' do
    it 'enqueues feedback with the correct payload' do
      expect(SidekiqWorker).to receive(:enqueue).with(
        ServiceBot::FreddyFeedbackWorker,
        feedback_data: payload_result
      )
      click_feedback.call
    end
  end

  describe 'private #payload' do
    it 'merges default_payload with feedback attributes' do
      result = click_feedback.send(:payload)
      expect(result).to include(
        feedback_type: 'advice',
        event_type: 'agent_handover',
        is_helpful: true
      )
      expect(result).to include(default_payload)
    end
  end
end
