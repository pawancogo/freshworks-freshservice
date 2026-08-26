# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Va::Evaluators::EvaluatorContextMixin, type: :unit do
  let(:test_class) do
    Class.new do
      include Va::Evaluators::EvaluatorContextMixin
    end
  end

  describe '#initialize' do
    it 'initializes with all parameters' do
      flow_root = double('flow_root')
      workflow = double('workflow')
      evaluate_on = double('evaluate_on')
      doer = double('doer')
      execution_job_id = 'job_123'

      instance = test_class.new(flow_root, workflow, evaluate_on, doer, execution_job_id)

      expect(instance.flow_root).to eq(flow_root)
      expect(instance.workflow).to eq(workflow)
      expect(instance.evaluate_on).to eq(evaluate_on)
      expect(instance.doer).to eq(doer)
      expect(instance.execution_job_id).to eq(execution_job_id)
    end

    it 'initializes with nil parameters' do
      instance = test_class.new

      expect(instance.flow_root).to be_nil
      expect(instance.workflow).to be_nil
      expect(instance.evaluate_on).to be_nil
      expect(instance.doer).to be_nil
      expect(instance.execution_job_id).to be_nil
    end

    it 'initializes with partial parameters' do
      flow_root = double('flow_root')
      workflow = double('workflow')

      instance = test_class.new(flow_root, workflow)

      expect(instance.flow_root).to eq(flow_root)
      expect(instance.workflow).to eq(workflow)
      expect(instance.evaluate_on).to be_nil
      expect(instance.doer).to be_nil
      expect(instance.execution_job_id).to be_nil
    end

    it 'initializes with some parameters as nil' do
      flow_root = double('flow_root')
      evaluate_on = double('evaluate_on')

      instance = test_class.new(flow_root, nil, evaluate_on)

      expect(instance.flow_root).to eq(flow_root)
      expect(instance.workflow).to be_nil
      expect(instance.evaluate_on).to eq(evaluate_on)
      expect(instance.doer).to be_nil
      expect(instance.execution_job_id).to be_nil
    end
  end

  describe 'attr_reader methods' do
    let(:instance) do
      flow_root = double('flow_root')
      workflow = double('workflow')
      evaluate_on = double('evaluate_on')
      doer = double('doer')
      execution_job_id = 'job_123'

      test_class.new(flow_root, workflow, evaluate_on, doer, execution_job_id)
    end

    it 'provides flow_root accessor' do
      expect(instance.flow_root).to be_present
      expect(instance.flow_root).to respond_to(:to_s)
    end

    it 'provides workflow accessor' do
      expect(instance.workflow).to be_present
      expect(instance.workflow).to respond_to(:to_s)
    end

    it 'provides evaluate_on accessor' do
      expect(instance.evaluate_on).to be_present
      expect(instance.evaluate_on).to respond_to(:to_s)
    end

    it 'provides doer accessor' do
      expect(instance.doer).to be_present
      expect(instance.doer).to respond_to(:to_s)
    end

    it 'provides execution_job_id accessor' do
      expect(instance.execution_job_id).to eq('job_123')
      expect(instance.execution_job_id).to be_a(String)
    end
  end

  describe 'mixin functionality' do
    it 'can be included in other classes' do
      custom_class = Class.new do
        include Va::Evaluators::EvaluatorContextMixin

        def custom_method
          "custom_#{evaluate_on}"
        end
      end

      instance = custom_class.new(nil, nil, 'test_context')

      expect(instance.custom_method).to eq('custom_test_context')
    end

    it 'maintains separate instances' do
      instance1 = test_class.new('flow1', 'workflow1', 'context1')
      instance2 = test_class.new('flow2', 'workflow2', 'context2')

      expect(instance1.flow_root).to eq('flow1')
      expect(instance2.flow_root).to eq('flow2')
      expect(instance1.evaluate_on).to eq('context1')
      expect(instance2.evaluate_on).to eq('context2')
    end
  end

  describe 'edge cases' do
    it 'handles empty string parameters' do
      instance = test_class.new('', '', '', '', '')

      expect(instance.flow_root).to eq('')
      expect(instance.workflow).to eq('')
      expect(instance.evaluate_on).to eq('')
      expect(instance.doer).to eq('')
      expect(instance.execution_job_id).to eq('')
    end

    it 'handles numeric parameters' do
      instance = test_class.new(1, 2, 3, 4, 5)

      expect(instance.flow_root).to eq(1)
      expect(instance.workflow).to eq(2)
      expect(instance.evaluate_on).to eq(3)
      expect(instance.doer).to eq(4)
      expect(instance.execution_job_id).to eq(5)
    end

    it 'handles boolean parameters' do
      instance = test_class.new(true, false, true, false, 'job_123')

      expect(instance.flow_root).to be true
      expect(instance.workflow).to be false
      expect(instance.evaluate_on).to be true
      expect(instance.doer).to be false
      expect(instance.execution_job_id).to eq('job_123')
    end
  end
end
