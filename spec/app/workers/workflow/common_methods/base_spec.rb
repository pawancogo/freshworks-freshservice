# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Workflow::CommonMethods::Base, type: :module do
  include WorkflowsHelper

  # Test class that includes the module
  let(:test_class) do
    Class.new do
      include Workflow::CommonMethods::Base
    end
  end

  let(:test_instance) { test_class.new }

  before_all do
    @account = create_test_account
    @account.make_current
  end

  describe '#node_type' do
    # Happy Scenario: Tests for standard workflow node types
    context 'when curr_node matches WORKFLOW_CONSTANTS ranges' do
      it 'returns :event for node in event range' do
        # Test boundary values and middle values
        expect(test_instance.node_type(1)).to eq(:event)
        expect(test_instance.node_type(5000)).to eq(:event)
        expect(test_instance.node_type(10000)).to eq(:event)
      end

      it 'returns :condition for node in condition range' do
        expect(test_instance.node_type(20001)).to eq(:condition)
        expect(test_instance.node_type(25000)).to eq(:condition)
        expect(test_instance.node_type(30000)).to eq(:condition)
      end

      it 'returns :action for node in action range' do
        expect(test_instance.node_type(40001)).to eq(:action)
        expect(test_instance.node_type(45000)).to eq(:action)
        expect(test_instance.node_type(50000)).to eq(:action)
      end

      it 'returns :parser for node in parser range' do
        expect(test_instance.node_type(50001)).to eq(:parser)
        expect(test_instance.node_type(52500)).to eq(:parser)
        expect(test_instance.node_type(55000)).to eq(:parser)
      end

      it 'returns :webrequest for node in webrequest range' do
        expect(test_instance.node_type(55001)).to eq(:webrequest)
        expect(test_instance.node_type(57500)).to eq(:webrequest)
        expect(test_instance.node_type(60000)).to eq(:webrequest)
      end

      it 'returns :reader for node in reader range' do
        expect(test_instance.node_type(60001)).to eq(:reader)
        expect(test_instance.node_type(62500)).to eq(:reader)
        expect(test_instance.node_type(65000)).to eq(:reader)
      end

      it 'returns :expression for node in expression range' do
        expect(test_instance.node_type(65001)).to eq(:expression)
        expect(test_instance.node_type(67500)).to eq(:expression)
        expect(test_instance.node_type(70000)).to eq(:expression)
      end

      it 'returns :orchestration for node in orchestration range' do
        expect(test_instance.node_type(70001)).to eq(:orchestration)
        expect(test_instance.node_type(72500)).to eq(:orchestration)
        expect(test_instance.node_type(75000)).to eq(:orchestration)
      end

      it 'returns :timer for node in timer range' do
        expect(test_instance.node_type(80001)).to eq(:timer)
        expect(test_instance.node_type(82500)).to eq(:timer)
        expect(test_instance.node_type(85000)).to eq(:timer)
      end

      it 'returns :loop_block for node in loop_block range' do
        expect(test_instance.node_type(85001)).to eq(:loop_block)
        expect(test_instance.node_type(87500)).to eq(:loop_block)
        expect(test_instance.node_type(90000)).to eq(:loop_block)
      end

      it 'returns :subflow for node in subflow range' do
        expect(test_instance.node_type(90001)).to eq(:subflow)
        expect(test_instance.node_type(92500)).to eq(:subflow)
        expect(test_instance.node_type(95000)).to eq(:subflow)
      end
    end

    # Happy Scenario: Tests for SubflowDef types
    context 'when curr_node matches SubflowDef::TYPES values' do
      it 'returns :subflow_def for subflow type' do
        expect(test_instance.node_type(11001)).to eq(:subflow_def)
      end

      it 'returns :subflow_def for for_loop type' do
        expect(test_instance.node_type(11002)).to eq(:subflow_def)
      end

      it 'returns :subflow_def for do_while_loop type' do
        expect(test_instance.node_type(11003)).to eq(:subflow_def)
      end
    end

    # Edge Case: Tests for boundary conditions and invalid inputs
    context 'when curr_node does not match any range' do
      it 'returns nil for nodes outside all ranges' do
        expect(test_instance.node_type(0)).to be_nil
        expect(test_instance.node_type(15000)).to be_nil
        expect(test_instance.node_type(19999)).to be_nil
        expect(test_instance.node_type(100000)).to be_nil
      end

      it 'returns nil for negative numbers' do
        expect(test_instance.node_type(-1)).to be_nil
        expect(test_instance.node_type(-100)).to be_nil
      end
    end

    # Edge Case: Tests for string input conversion
    context 'when curr_node is a string' do
      it 'converts string to integer and returns correct type' do
        expect(test_instance.node_type('1')).to eq(:event)
        expect(test_instance.node_type('20001')).to eq(:condition)
        expect(test_instance.node_type('11001')).to eq(:subflow_def)
      end

      it 'handles invalid string inputs gracefully' do
        expect(test_instance.node_type('invalid')).to be_nil
        expect(test_instance.node_type('')).to be_nil
      end
    end

    # Edge Case: Tests for nil and edge inputs
    context 'when curr_node is nil or unusual input' do
      it 'handles nil input gracefully' do
        expect(test_instance.node_type(nil)).to be_nil
      end

      it 'handles float inputs by converting to integer' do
        expect(test_instance.node_type(1.9)).to eq(:event)
        expect(test_instance.node_type(20001.5)).to eq(:condition)
      end
    end

    # Edge Case: Tests for range boundaries
    context 'when curr_node is at range boundaries' do
      it 'correctly identifies nodes at the start of ranges' do
        expect(test_instance.node_type(1)).to eq(:event)
        expect(test_instance.node_type(20001)).to eq(:condition)
        expect(test_instance.node_type(40001)).to eq(:action)
      end

      it 'correctly identifies nodes at the end of ranges' do
        expect(test_instance.node_type(10000)).to eq(:event)
        expect(test_instance.node_type(30000)).to eq(:condition)
        expect(test_instance.node_type(50000)).to eq(:action)
      end

      it 'returns nil for nodes just outside ranges' do
        expect(test_instance.node_type(10001)).to be_nil
        expect(test_instance.node_type(20000)).to be_nil
        expect(test_instance.node_type(30001)).to be_nil
      end
    end
  end
end
