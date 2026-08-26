# frozen_string_literal: true
require 'rails_helper'

RSpec.describe Va::Evaluators::ProblemFieldEvaluator, type: :unit do
  let(:evaluator) { described_class.new }
  let(:account) { instance_double('Account') }
  let(:workspace) { instance_double('Workspace') }
  let(:evaluate_on) { double }
  let(:field_names) { ['priority'] }

  before do
    allow(Account).to receive(:current).and_return(account)
    allow(Workspace).to receive(:current).and_return(workspace)
  end

  describe '#field_collection_name' do
    it 'returns problem' do
      expect(evaluator.send(:field_collection_name)).to eq('problem')
    end
  end

  describe '#default_entity_type' do
    it 'returns problem' do
      expect(evaluator.send(:default_entity_type)).to eq('problem')
    end
  end

  describe '#get_field_options' do
    it 'handles problem-specific field types' do
      problem_field = double(field_type: 'default_priority')
      allow(evaluator).to receive(:get_common_field_options).and_return(nil)
      allow(evaluator).to receive(:handle_problem_specific_field).and_return([['High', 1], ['Medium', 2]])
      result = evaluator.send(:get_field_options, problem_field, account, workspace)
      expect(result).to eq([['High', 1], ['Medium', 2]])
    end

    it 'calls get_field_options with common_options mocked to nil and validates the returns' do
      problem_field = double(field_type: 'default_priority')
      allow(evaluator).to receive(:get_common_field_options).and_return(nil)
      allow(evaluator).to receive(:handle_problem_specific_field).and_return([['High', 1], ['Medium', 2]])

      result = evaluator.send(:get_field_options, problem_field, account, workspace)

      expect(evaluator).to have_received(:get_common_field_options).with('default_priority', problem_field, account, workspace, 'problem')
      expect(evaluator).to have_received(:handle_problem_specific_field).with('default_priority')
      expect(result).to eq([['High', 1], ['Medium', 2]])
    end

    it 'returns common options when available' do
      problem_field = double(field_type: 'default_priority')
      common_options = [['Option1', 1], ['Option2', 2]]
      allow(evaluator).to receive(:get_common_field_options).and_return(common_options)

      result = evaluator.send(:get_field_options, problem_field, account, workspace)

      expect(evaluator).to have_received(:get_common_field_options).with('default_priority', problem_field, account, workspace, 'problem')
      expect(result).to eq(common_options)
    end

    it 'falls back to handle_problem_specific_field when common_options is empty' do
      problem_field = double(field_type: 'default_priority')
      allow(evaluator).to receive(:get_common_field_options).and_return([])
      allow(evaluator).to receive(:handle_problem_specific_field).with('default_priority').and_return([['High', 1], ['Medium', 2]])

      result = evaluator.send(:get_field_options, problem_field, account, workspace)

      expect(evaluator).to have_received(:get_common_field_options).with('default_priority', problem_field, account, workspace, 'problem')
      expect(evaluator).to have_received(:handle_problem_specific_field).with('default_priority')
      expect(result).to eq([['High', 1], ['Medium', 2]])
    end
  end

  describe '#handle_problem_specific_field' do
    it 'returns priority options for priority field type' do
      allow(Itil::ProblemConstants).to receive(:priorities_list_name).and_return([[1, "Low"], [2, "Medium"], [3, "High"], [4, "Urgent"]])
      result = evaluator.send(:handle_problem_specific_field, 'default_priority')
      expect(result).to eq([[1, "Low"], [2, "Medium"], [3, "High"], [4, "Urgent"]])
    end

    it 'returns impact options for impact field type' do
      allow(Itil::ProblemConstants).to receive(:impact_list_name).and_return([[1, "Low"], [2, "Medium"], [3, "High"]])
      result = evaluator.send(:handle_problem_specific_field, 'default_impact')
      expect(result).to eq([[1, "Low"], [2, "Medium"], [3, "High"]])
    end

    it 'returns empty array for unknown field type' do
      result = evaluator.send(:handle_problem_specific_field, 'unknown')
      expect(result).to eq([])
    end
  end

  describe '#get_problem_constant_options' do
    it 'stubs Itil::ProblemConstants to nil and validates [] return' do
      # Temporarily hide the constant
      original_const = Itil::ProblemConstants if defined?(Itil::ProblemConstants)
      hide_const('Itil::ProblemConstants')

      result = evaluator.send(:get_problem_constant_options, :priorities_list_name)
      expect(result).to eq([])

      # Restore the constant
      Itil.const_set(:ProblemConstants, original_const) if original_const
    end

    it 'passes constant_method as nil and validates [] return' do
      allow(Itil::ProblemConstants).to receive(:respond_to?).with(nil).and_return(false)

      result = evaluator.send(:get_problem_constant_options, nil)
      expect(result).to eq([])
    end

    it 'stubs Itil::ProblemConstants.send to throw exception and validates logger is called and returns []' do
      allow(Itil::ProblemConstants).to receive(:respond_to?).with(:priorities_list_name).and_return(true)
      allow(Itil::ProblemConstants).to receive(:send).with(:priorities_list_name).and_raise(StandardError.new('Test error'))
      allow(Rails.logger).to receive(:warn)

      result = evaluator.send(:get_problem_constant_options, :priorities_list_name)

      expect(Rails.logger).to have_received(:warn).with('Failed to get problem constant options for priorities_list_name: Test error')
      expect(result).to eq([])
    end

    it 'returns options when constant method exists and works correctly' do
      allow(Itil::ProblemConstants).to receive(:respond_to?).with(:priorities_list_name).and_return(true)
      allow(Itil::ProblemConstants).to receive(:send).with(:priorities_list_name).and_return([['High', 1], ['Medium', 2]])

      result = evaluator.send(:get_problem_constant_options, :priorities_list_name)

      expect(result).to eq([['High', 1], ['Medium', 2]])
    end
  end

  # Additional test cases for problem field evaluator coverage
  describe 'ProblemFieldEvaluator additional coverage' do
    let(:test_field) { double('TestField') }
    let(:test_account) { double('TestAccount') }
    let(:test_workspace) { double('TestWorkspace') }

    before do
      allow(evaluator).to receive(:get_common_field_options).and_return(nil)
      # Use stub_const to safely create the constant for testing
      stub_const('Itil::ProblemConstants', Class.new)
    end

    it 'handles problem-specific field types' do
      allow(test_field).to receive(:field_type).and_return('default_priority')
      allow(Itil::ProblemConstants).to receive(:respond_to?).with(:priorities_list_name).and_return(true)
      allow(Itil::ProblemConstants).to receive(:priorities_list_name).and_return([['High', 1], ['Low', 2]])
      allow(evaluator).to receive(:get_common_field_options).with('default_priority', test_field, test_account, test_workspace, 'problem').and_return(nil)

      result = evaluator.send(:get_field_options, test_field, test_account, test_workspace)
      expect(result).to eq([['High', 1], ['Low', 2]])
    end

    it 'handles undefined Itil::ProblemConstants' do
      allow(test_field).to receive(:field_type).and_return('default_priority')

      # Test the scenario where Itil::ProblemConstants doesn't respond to the method
      allow(Itil::ProblemConstants).to receive(:respond_to?).with(:priorities_list_name).and_return(false)

      result = evaluator.send(:get_field_options, test_field, test_account, test_workspace)
      expect(result).to eq([])
    end

    it 'handles missing method in Itil::ProblemConstants' do
      allow(test_field).to receive(:field_type).and_return('default_priority')
      allow(Itil::ProblemConstants).to receive(:respond_to?).with(:priorities_list_name).and_return(false)

      result = evaluator.send(:get_field_options, test_field, test_account, test_workspace)
      expect(result).to eq([])
    end

    it 'handles exception in Itil::ProblemConstants method call' do
      allow(test_field).to receive(:field_type).and_return('default_priority')
      allow(Itil::ProblemConstants).to receive(:respond_to?).with(:priorities_list_name).and_return(true)
      allow(Itil::ProblemConstants).to receive(:send).with(:priorities_list_name).and_raise(StandardError.new('Test error'))
      allow(Rails.logger).to receive(:warn)

      result = evaluator.send(:get_field_options, test_field, test_account, test_workspace)
      expect(Rails.logger).to have_received(:warn).with('Failed to get problem constant options for priorities_list_name: Test error')
      expect(result).to eq([])
    end
  end
end
