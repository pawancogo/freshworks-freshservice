# frozen_string_literal: true
require 'rails_helper'

RSpec.describe Workflow::Executors::ConditionExecutor, type: :worker do
  let(:executor) { described_class.allocate }

  describe '#resolve_rhs_placeholder_value' do
    let(:evaluate_on) { double('evaluate_on') }
    let(:condition) { { name: 'associated_journey', value: 'origin' } }
    let(:cond_nonjourney) { { name: 'not_journey_name', value: 'other' } }
    let(:cond_obj_journey) { { data: { any: [condition] } } }
    let(:cond_obj_nonjourney) { { data: { any: [cond_nonjourney] } } }
    before do
      allow(executor).to receive(:extract_condition_list).and_call_original # let it walk real logic
      allow(executor).to receive(:resolvable?).and_return(false)
      allow(executor).to receive(:resolve_placeholder_value)
    end
    context 'when esm_workflow_journeyid_migration is disabled' do
      before do
        allow(Account.current).to receive(:esm_workflow_journeyid_migration?).and_return(false)
      end

      it 'calls resolve_journey_placeholder_value for associated_journey' do
        allow(executor).to receive(:resolve_journey_placeholder_value)
        expect(executor).to receive(:resolve_journey_placeholder_value).with(condition)
        executor.send(:resolve_rhs_placeholder_value, cond_obj_journey, evaluate_on)
      end
    end

    context 'when esm_workflow_journeyid_migration is enabled' do
      before do
        allow(Account.current).to receive(:esm_workflow_journeyid_migration?).and_return(true)
      end

      it 'skips resolve_journey_placeholder_value for associated_journey' do
        allow(executor).to receive(:resolve_journey_placeholder_value)
        expect(executor).not_to receive(:resolve_journey_placeholder_value)
        executor.send(:resolve_rhs_placeholder_value, cond_obj_journey, evaluate_on)
      end
    end

    it 'does not call resolve_journey_placeholder_value for non-journey name' do
      allow(executor).to receive(:resolve_journey_placeholder_value)
      expect(executor).not_to receive(:resolve_journey_placeholder_value)
      executor.send(:resolve_rhs_placeholder_value, cond_obj_nonjourney, evaluate_on)
    end
  end

  describe '#resolve_journey_placeholder_value' do
    let(:condition) { { name: 'associated_journey', value: %w[j1 j2] } }
    before do
      stub_const('JourneyService::Utils', Class.new)
      allow(JourneyService::Utils).to receive(:get_associated_journey_ids).and_return([101, 102])
    end
    it 'sets condition[:value] as array of string ids if original is array' do
      executor.send(:resolve_journey_placeholder_value, condition)
      expect(condition[:value]).to eq(%w[101 102])
    end
    it 'sets condition[:value] as single string id if original is not array' do
      condition[:value] = 'single_journey'
      allow(JourneyService::Utils).to receive(:get_associated_journey_ids).and_return([555])
      executor.send(:resolve_journey_placeholder_value, condition)
      expect(condition[:value]).to eq('555')
    end
  end
end
