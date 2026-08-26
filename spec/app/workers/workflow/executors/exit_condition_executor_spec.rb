# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Workflow::Executors::ExitConditionExecutor, type: :unit do
  let(:evaluate_on) { double('Ticket', id: 1) }
  let(:workflow) { double('Workflow', id: 100) }
  let(:context_manager) { double('ContextManager') }
  let(:subflow_def) { double('SubflowDef', loop_data: loop_data) }
  let(:execution_job_id) { 'test_job_123' }

  let(:options) do
    {
      evaluate_on: evaluate_on,
      workflow: workflow,
      context_manager: context_manager,
      subflow_def: subflow_def,
      execution_job_id: execution_job_id
    }
  end

  describe '#initialize' do
    context 'when loop_data contains nested condition.data hash with string keys' do
      let(:loop_data) do
        {
          'condition' => {
            'data' => {
              'all' => [{ 'name' => 'status', 'operator' => 'is', 'value' => 'resolved' }]
            }
          }
        }
      end

      it 'converts to indifferent access, digs for condition.data, and symbolizes keys to set @condition_obj' do
        instance = described_class.new(options)
        condition_obj = instance.instance_variable_get(:@condition_obj)

        expect(condition_obj).to be_a(Hash)
        expect(condition_obj).to have_key(:all)
        expect(condition_obj[:all]).to be_an(Array)
      end
    end

    context 'when loop_data is missing the condition key' do
      let(:loop_data) { { 'attempts' => 5 } }

      it 'safely handles nil from dig using &. operator and sets @condition_obj to nil' do
        instance = described_class.new(options)
        condition_obj = instance.instance_variable_get(:@condition_obj)

        expect(condition_obj).to be_nil
      end
    end

    context 'when condition key exists but nested data key is missing' do
      let(:loop_data) { { 'condition' => {} } }

      it 'safely handles nil from dig().symbolize_keys using &. operator and sets @condition_obj to nil' do
        instance = described_class.new(options)
        condition_obj = instance.instance_variable_get(:@condition_obj)

        expect(condition_obj).to be_nil
      end
    end
  end
end
