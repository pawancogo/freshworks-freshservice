# frozen_string_literal: true
require 'spec_helper'
RSpec.describe Copilot::AutoTranslateMetricsHandler do
  describe '#call' do
    let(:params) do
      {
        module_name: 'Ticket',
        module_id: 1,
        event_type: 'auto_translate',
        agent_id: 1,
        auto_translate_disabled: true
      }
    end

    context 'when user has no copilot role' do
      it 'does not send metrics to analytics' do
        allow(User).to receive(:current).and_return(double('User', id: 1, copilot_abilities_role?: false))
        expect_any_instance_of(VirtualAgent::Metrics).to_not receive(:call)
        Copilot::AutoTranslateMetricsHandler.new(params: params).call
      end
    end

    context 'when user has copilot role' do
      it 'sends metrics to both VirtualAgent and Copilot' do
        allow(User).to receive(:current).and_return(double('User', id: 1, copilot_abilities_role?: true))
        expect_any_instance_of(VirtualAgent::Metrics).to receive(:logging_text).and_call_original
        expect_any_instance_of(Copilot::Metrics).to receive(:logging_text).and_call_original
        Copilot::AutoTranslateMetricsHandler.new(params: params).call
      end
      it 'sends module id as nil for coverage' do
        allow(User).to receive(:current).and_return(double('User', id: 1, copilot_abilities_role?: true))
        expect_any_instance_of(VirtualAgent::Metrics).to receive(:logging_text).and_call_original
        expect_any_instance_of(Copilot::Metrics).to receive(:logging_text).and_call_original
        params[:module_id] = nil
        Copilot::AutoTranslateMetricsHandler.new(params: params).call
      end
      it 'sends ticket id instead of module id for coverage' do
        allow(User).to receive(:current).and_return(double('User', id: 1, copilot_abilities_role?: true))
        expect_any_instance_of(VirtualAgent::Metrics).to receive(:logging_text).and_call_original
        expect_any_instance_of(Copilot::Metrics).to receive(:logging_text).and_call_original
        params[:ticket_id] = 1
        Copilot::AutoTranslateMetricsHandler.new(params: params).call
      end
      it 'sends different module for coverage' do
        allow(User).to receive(:current).and_return(double('User', id: 1, copilot_abilities_role?: true))
        expect_any_instance_of(VirtualAgent::Metrics).to receive(:logging_text).and_call_original
        expect_any_instance_of(Copilot::Metrics).to receive(:logging_text).and_call_original
        params[:module_name] = 'Sample'
        Copilot::AutoTranslateMetricsHandler.new(params: params).call
      end
    end
  end
end
