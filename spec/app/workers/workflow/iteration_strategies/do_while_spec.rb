# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Workflow::IterationStrategies::DoWhile, type: :unit do
  include ActiveSupport::Testing::TimeHelpers
  let(:account) { double('Account', id: 1) }
  let(:workflow) { double('Workflow', id: 100, account: account) }
  let(:evaluate_on) { double('Ticket', id: 999, account: account) }
  let(:subflow_def) { double('SubflowDef', loop_data: loop_data) }
  let(:node) { double('Node', wf_node: 11003) }
  let(:context_manager) { double('ContextManager') }
  let(:base_context_manager) { double('BaseContextManager') }
  let(:execution_job_id) { 'test_job_123' }
  let(:flow_root) { double('FlowRoot', workflow: workflow) }
  let(:loop_data) { { attempts: 5, interval: 10 } }

  let(:instance) do
    described_class.new(
      flow_root: flow_root,
      workflow: workflow,
      evaluate_on: evaluate_on,
      doer: nil,
      execution_job_id: execution_job_id,
      subflow_def: subflow_def,
      node: node,
      context_manager: context_manager,
      base_context_manager: base_context_manager
    )
  end

  before do
    allow(Account).to receive(:current).and_return(account)
    allow(::Utils::TaggedLogger).to receive(:info)
    allow(evaluate_on).to receive(:instance_variable_set)
    allow(evaluate_on).to receive(:instance_variable_get).and_return(nil)
  end

  describe '#initialize' do
    it 'converts loop_data to HashWithIndifferentAccess allowing both symbol and string key access' do
      expect(instance.instance_variable_get(:@loop_data)).to be_a(HashWithIndifferentAccess)
      expect(instance.instance_variable_get(:@loop_data)[:attempts]).to eq(5)
      expect(instance.instance_variable_get(:@loop_data)['attempts']).to eq(5)
    end
  end

  describe '#log_iteration_invoked' do
    it 'logs start index, user_max_iterations, system_max_iterations, and effective_max_iterations' do
      expect(::Utils::TaggedLogger).to receive(:info).with(
        /DoWhile Iteration Invoked.*user_max_iterations = 5.*system_max_iterations.*effective_max_iterations = 5/,
        described_class.name,
        execution_job_id,
        sout: 1
      )
      instance.send(:log_iteration_invoked, 0)
    end
  end

  describe '#max_iteration' do
    context 'when attempts is specified and below system limit' do
      it 'returns the user-specified attempts value' do
        expect(instance.send(:max_iteration)).to eq(5)
      end
    end

    context 'when attempts is nil or missing' do
      let(:loop_data) { { attempts: nil, interval: 10 } }

      it 'falls back to system MAX_ITERATION_COUNT using || operator' do
        expect(instance.send(:max_iteration)).to eq(described_class::MAX_ITERATION_COUNT)
      end
    end
  end

  describe '#enqueue_time' do
    it 'returns ISO8601 UTC timestamp of interval minutes from now' do
      travel_to Time.zone.parse('2025-01-01 12:00:00 UTC') do
        result = instance.send(:enqueue_time)
        expect(result).to eq(10.minutes.from_now.utc.iso8601)
        expect(result).to match(/2025-01-01T12:10:00Z/)
      end
    end
  end
end
