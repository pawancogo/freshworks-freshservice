# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Copilot::ResponseSuggesterMetricsHandler, type: :unit do
  describe '#call' do
    let(:params) do
      {
        metric_type: 'response_suggester',
        module_id: 123,
        extra: 'value'
      }
    end

    context 'when user has copilot abilities role' do
      it 'sends metrics to analytics' do
        user = double('User', copilot_abilities_role?: true, privilege?: true)
        allow(User).to receive(:current).and_return(user)
        handler = described_class.new(params: params)
        expect(handler).to receive(:log_copilot_metrics)
        handler.call
      end

      it 'does not send metrics if metric_type is copilot_user_with_trs_access and user lacks reply_suggester privilege' do
        user = double('User', copilot_abilities_role?: true, privilege?: false)
        allow(User).to receive(:current).and_return(user)
        handler = described_class.new(params: params.merge(metric_type: 'copilot_user_with_trs_access'))
        expect(handler).not_to receive(:log_copilot_metrics)
        handler.call
      end
    end

    context 'when user does not have copilot abilities role' do
      it 'does not send metrics to analytics' do
        user = double('User', copilot_abilities_role?: false)
        allow(User).to receive(:current).and_return(user)
        handler = described_class.new(params: params)
        expect(handler).not_to receive(:log_copilot_metrics)
        handler.call
      end
    end

    context 'when metric_type is in METRICS (send_copilot_analytics past guard)' do
      let(:user) { double('User', id: 42, copilot_abilities_role?: true, privilege?: true) }
      let(:module_id) { 999 }

      before do
        allow(User).to receive(:current).and_return(user)
        allow(Freddy::CopilotReportsGenerate).to receive(:new).and_return(instance_double(Freddy::CopilotReportsGenerate, call: nil))
      end

      described_class::METRICS.each do |metric_type|
        context "with #{metric_type}" do
          let(:params) do
            {
              metric_type: metric_type,
              module_id: module_id,
              'intent' => 'test_intent'
            }
          end

          it 'calls CopilotReportsGenerate including intent when present' do
            expect(Freddy::CopilotReportsGenerate).to receive(:new).with(
              params: hash_including(
                action: metric_type,
                context_type: 'response_suggester',
                ticket_id: module_id,
                user_id: user.id,
                intent: 'test_intent'
              )
            ).and_return(instance_double(Freddy::CopilotReportsGenerate, call: nil))

            described_class.new(params: params).call
          end
        end
      end

      context 'without intent in params' do
        let(:params) { { metric_type: 'reply_using_ai_button_click', module_id: module_id } }

        it 'calls CopilotReportsGenerate without intent key' do
          expect(Freddy::CopilotReportsGenerate).to receive(:new) do |kwargs|
            expect(kwargs[:params]).not_to have_key(:intent)
            instance_double(Freddy::CopilotReportsGenerate, call: nil)
          end

          described_class.new(params: params).call
        end
      end
    end
  end
end
