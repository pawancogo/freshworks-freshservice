# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Copilot::TicketFieldSuggesterMetricsHandler, type: :unit do
  describe '#call' do
    let(:ticket_id) { 123 }
    let(:params) do
      {
        metric_type: 'group_accepted',
        module_id: ticket_id
      }
    end

    context 'when user has copilot abilities role' do
      let(:user) { double('User', id: 1, copilot_abilities_role?: true, collect_properties_v2: {}) }

      before do
        allow(User).to receive(:current).and_return(user)
        allow(Freddy::GenerativeAi::PushToCentral).to receive(:new).and_return(double('PushToCentral', call: nil))
      end

      it 'logs copilot metrics' do
        handler = described_class.new(params: params)
        expect(handler).to receive(:log_copilot_metrics).with(
          event_type: 'group_accepted',
          context_type: 'ticket_field_suggester',
          ticket_ids: ticket_id
        )
        handler.call
      end

      described_class::METRICS.each do |metric_type|
        context "when metric_type is #{metric_type}" do
          let(:params) { { metric_type: metric_type, module_id: ticket_id } }

          it 'sends central analytics' do
            expect(Freddy::CopilotReportsGenerate).to receive(:new).with(
              params: hash_including(
                action: metric_type,
                context_type: 'ticket_field_suggester',
                ticket_id: ticket_id,
                user_id: user.id
              )
            ).and_call_original

            described_class.new(params: params).call
          end
        end
      end

      context 'when metric_type is not in METRICS' do
        let(:params) { { metric_type: 'unknown_metric', module_id: ticket_id } }

        it 'does not send central analytics' do
          expect(Freddy::CopilotReportsGenerate).not_to receive(:new)
          described_class.new(params: params).call
        end
      end
    end

    context 'when user does not have copilot abilities role' do
      let(:user) { double('User', id: 1, copilot_abilities_role?: false, collect_properties_v2: {}) }

      before do
        allow(User).to receive(:current).and_return(user)
      end

      it 'does not log copilot metrics' do
        handler = described_class.new(params: params)
        expect(handler).not_to receive(:log_copilot_metrics)
        handler.call
      end

      it 'does not send central analytics' do
        expect(Freddy::CopilotReportsGenerate).not_to receive(:new)
        described_class.new(params: params).call
      end
    end

    context 'when user is nil' do
      before do
        allow(User).to receive(:current).and_return(nil)
      end

      it 'does not log copilot metrics' do
        handler = described_class.new(params: params)
        expect(handler).not_to receive(:log_copilot_metrics)
        handler.call
      end

      it 'does not send central analytics' do
        expect(Freddy::CopilotReportsGenerate).not_to receive(:new)
        described_class.new(params: params).call
      end
    end
  end
end
