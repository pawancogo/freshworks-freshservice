# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::Freddy::Feedback do
  describe '#call' do
    context 'when event is click_raise_ticket' do
      it 'calls ServiceBot::Freddy::Feedback::ClickRaiseTicket' do
        # stub
        allow_any_instance_of(ServiceBot::Freddy::Feedback::ClickRaiseTicket).to receive(:call).and_return('success')
        allow_any_instance_of(ServiceBot::Freddy::Trace).to receive(:valid?).and_return(true)
        allow_any_instance_of(ServiceBot::Freddy::Trace).to receive(:feedback_sent!).and_return('feedback sent')
        # stub
        feedback = ServiceBot::Freddy::Feedback.new(trace_id: '28a3fc04-a2a4-4a83-a0a2-3e2102d02783', property: :click_raise_ticket, params: { is_helpful: false })
        expect(feedback.call).to eq('feedback sent')
      end

      it 'calls ServiceBot::Freddy::Feedback::SearchOnPortal' do
        # stub
        allow_any_instance_of(ServiceBot::Freddy::Feedback::SearchOnPortal).to receive(:call).and_return('success')
        allow_any_instance_of(ServiceBot::Freddy::Trace).to receive(:valid?).and_return(true)
        allow_any_instance_of(ServiceBot::Freddy::Trace).to receive(:feedback_sent!).and_return('feedback sent')
        # stub
        feedback = ServiceBot::Freddy::Feedback.new(trace_id: '28a3fc04-a2a4-4a83-a0a2-3e2102d02783', property: :search_on_portal, params: { is_helpful: false })
        expect(feedback.call).to eq('feedback sent')
      end
    end
    context 'when exception is raised' do
      it 'raises the error' do
        # stub
        allow_any_instance_of(ServiceBot::Freddy::Trace).to receive(:valid?).and_raise(StandardError)
        # stub
        feedback = ServiceBot::Freddy::Feedback.new(trace_id: '28a3fc04-a2a4-4a83-a0a2-3e2102d02783', property: :click_raise_ticket, params: { is_helpful: false })
        expect { feedback.call }.to raise_error(StandardError)
      end
    end
  end
end
