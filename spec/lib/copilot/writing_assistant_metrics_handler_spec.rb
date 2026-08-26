# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Copilot::WritingAssistantMetricsHandler, type: :unit do
  describe '#call' do
    let(:ticket_id) { 123 }
    let(:params) do
      {
        metric_type: 'suggested_response_accepted',
        module_id: ticket_id,
        intent: 'expand_text'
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
          event_type: 'suggested_response_accepted',
          context_type: 'writing_assistant',
          ticket_ids: ticket_id,
          extra_params: params
        )
        handler.call
      end

      described_class::METRICS.each do |metric_type|
        context "when metric_type is #{metric_type}" do
          let(:params) { { metric_type: metric_type, module_id: ticket_id, intent: 'expand_text' } }

          it 'sends central analytics' do
            expect(Freddy::CopilotReportsGenerate).to receive(:new).with(
              params: hash_including(
                action: metric_type,
                context_type: 'writing_assistant',
                ticket_id: ticket_id,
                user_id: user.id
              )
            ).and_call_original

            described_class.new(params: params).call
          end
        end
      end

      describe 'CopilotReportsGenerate params (article_id branch in #send_copilot_analytics)' do
        before do
          @captured_copilot_params = nil
          allow(Freddy::CopilotReportsGenerate).to receive(:new) do |**kwargs|
            @captured_copilot_params = kwargs[:params]
            instance_double(Freddy::CopilotReportsGenerate, call: nil)
          end
        end

        it 'when params[:article_id] is present, passes article_id to CopilotReportsGenerate' do
          article_id = 34_855
          described_class.new(
            params: {
              metric_type: 'suggested_response_accepted',
              article_id: article_id,
              intent: 'rephrase_text'
            }
          ).call

          expect(@captured_copilot_params).to include(
            action: 'suggested_response_accepted',
            context_type: 'writing_assistant',
            ticket_id: nil,
            user_id: user.id,
            intent: 'rephrase_text',
            article_id: article_id
          )
        end

        it 'when params[:article_id] is absent, does not set article_id on CopilotReportsGenerate params' do
          described_class.new(
            params: {
              metric_type: 'suggested_response_accepted',
              module_id: ticket_id,
              intent: 'expand_text'
            }
          ).call

          expect(@captured_copilot_params).to include(
            action: 'suggested_response_accepted',
            context_type: 'writing_assistant',
            ticket_id: ticket_id,
            user_id: user.id,
            intent: 'expand_text'
          )
          expect(@captured_copilot_params).not_to have_key(:article_id)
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

    context 'when User.current is nil' do
      before do
        allow(User).to receive(:current).and_return(nil)
      end

      it 'does not log copilot metrics or send analytics' do
        expect(VirtualAgent::Metrics).not_to receive(:new)
        expect(Freddy::CopilotReportsGenerate).not_to receive(:new)
        described_class.new(params: params).call
      end
    end

    context 'when user has copilot abilities role and metrics concern runs' do
      let(:user) { double('User', id: 1, copilot_abilities_role?: true, collect_properties_v2: {}) }

      before do
        allow(User).to receive(:current).and_return(user)
        allow(VirtualAgent::Metrics).to receive(:new).and_return(double('VA', call: nil))
        allow(Copilot::Metrics).to receive(:new).and_return(double('CM', call: nil))
        allow(Freddy::CopilotReportsGenerate).to receive(:new).and_return(double('CRG', call: nil))
      end

      it 'invokes log_copilot_metrics without stubbing the handler method' do
        described_class.new(params: params).call
        expect(VirtualAgent::Metrics).to have_received(:new)
        expect(Copilot::Metrics).to have_received(:new)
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
  end
end
