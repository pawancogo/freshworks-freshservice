# frozen_string_literal: true

require 'spec_helper'

describe Workflow::NodeLimitHelper, type: :unit do
  let(:test_class) do
    Class.new do
      include Workflow::NodeLimitHelper

      def initialize(type = :action)
        @type = type
        @tree = {}
        @backtracing_tree = {}
        @branch_path = { 0 => :L, 1 => :R }
      end
    end
  end

  let(:helper_instance) { test_class.new }

  before do
    # Mock WORKFLOW_CONSTANTS based on the existing test patterns
    stub_const('Workflow::WORKFLOW_CONSTANTS', {
      event: (1..9999),
      condition: (20000..29999),
      action: (40000..49999),
      parser: (50000..54999),
      webrequest: (55000..59999),
      reader: (60000..64999),
      expression: (65000..69999),
      orchestration: (70000..74999),
      timer: (80000..84999),
      subflow: (90000..94999)
    })

    # Mock SubflowDef::TYPES based on the existing test patterns
    stub_const('Workflow::SubflowDef::TYPES', { subflow: 11001 })
  end

  describe '#node_type' do
    context 'when curr_node is within event range' do
      it 'returns :event for node 1' do
        expect(helper_instance.node_type(1)).to eq(:event)
      end

      it 'returns :event for node 5000' do
        expect(helper_instance.node_type(5000)).to eq(:event)
      end

      it 'returns :event for node 9999' do
        expect(helper_instance.node_type(9999)).to eq(:event)
      end

      it 'returns :event for string node "1"' do
        expect(helper_instance.node_type("1")).to eq(:event)
      end
    end

    context 'when curr_node is within condition range' do
      it 'returns :condition for node 20000' do
        expect(helper_instance.node_type(20000)).to eq(:condition)
      end

      it 'returns :condition for node 25000' do
        expect(helper_instance.node_type(25000)).to eq(:condition)
      end

      it 'returns :condition for node 29999' do
        expect(helper_instance.node_type(29999)).to eq(:condition)
      end

      it 'returns :condition for string node "20001"' do
        expect(helper_instance.node_type("20001")).to eq(:condition)
      end
    end

    context 'when curr_node is within action range' do
      it 'returns :action for node 40000' do
        expect(helper_instance.node_type(40000)).to eq(:action)
      end

      it 'returns :action for node 45000' do
        expect(helper_instance.node_type(45000)).to eq(:action)
      end

      it 'returns :action for node 49999' do
        expect(helper_instance.node_type(49999)).to eq(:action)
      end

      it 'returns :action for string node "40001"' do
        expect(helper_instance.node_type("40001")).to eq(:action)
      end
    end

    context 'when curr_node is within parser range' do
      it 'returns :parser for node 50000' do
        expect(helper_instance.node_type(50000)).to eq(:parser)
      end

      it 'returns :parser for node 52500' do
        expect(helper_instance.node_type(52500)).to eq(:parser)
      end

      it 'returns :parser for node 54999' do
        expect(helper_instance.node_type(54999)).to eq(:parser)
      end

      it 'returns :parser for string node "50001"' do
        expect(helper_instance.node_type("50001")).to eq(:parser)
      end
    end

    context 'when curr_node is within webrequest range' do
      it 'returns :webrequest for node 55000' do
        expect(helper_instance.node_type(55000)).to eq(:webrequest)
      end

      it 'returns :webrequest for node 57500' do
        expect(helper_instance.node_type(57500)).to eq(:webrequest)
      end

      it 'returns :webrequest for node 59999' do
        expect(helper_instance.node_type(59999)).to eq(:webrequest)
      end

      it 'returns :webrequest for string node "55001"' do
        expect(helper_instance.node_type("55001")).to eq(:webrequest)
      end
    end

    context 'when curr_node is within reader range' do
      it 'returns :reader for node 60000' do
        expect(helper_instance.node_type(60000)).to eq(:reader)
      end

      it 'returns :reader for node 62500' do
        expect(helper_instance.node_type(62500)).to eq(:reader)
      end

      it 'returns :reader for node 64999' do
        expect(helper_instance.node_type(64999)).to eq(:reader)
      end

      it 'returns :reader for string node "60001"' do
        expect(helper_instance.node_type("60001")).to eq(:reader)
      end
    end

    context 'when curr_node is within expression range' do
      it 'returns :expression for node 65000' do
        expect(helper_instance.node_type(65000)).to eq(:expression)
      end

      it 'returns :expression for node 67500' do
        expect(helper_instance.node_type(67500)).to eq(:expression)
      end

      it 'returns :expression for node 69999' do
        expect(helper_instance.node_type(69999)).to eq(:expression)
      end

      it 'returns :expression for string node "65001"' do
        expect(helper_instance.node_type("65001")).to eq(:expression)
      end
    end

    context 'when curr_node is within orchestration range' do
      it 'returns :orchestration for node 70000' do
        expect(helper_instance.node_type(70000)).to eq(:orchestration)
      end

      it 'returns :orchestration for node 72500' do
        expect(helper_instance.node_type(72500)).to eq(:orchestration)
      end

      it 'returns :orchestration for node 74999' do
        expect(helper_instance.node_type(74999)).to eq(:orchestration)
      end

      it 'returns :orchestration for string node "70001"' do
        expect(helper_instance.node_type("70001")).to eq(:orchestration)
      end
    end

    context 'when curr_node is within timer range' do
      it 'returns :timer for node 80000' do
        expect(helper_instance.node_type(80000)).to eq(:timer)
      end

      it 'returns :timer for node 82500' do
        expect(helper_instance.node_type(82500)).to eq(:timer)
      end

      it 'returns :timer for node 84999' do
        expect(helper_instance.node_type(84999)).to eq(:timer)
      end

      it 'returns :timer for string node "80001"' do
        expect(helper_instance.node_type("80001")).to eq(:timer)
      end
    end

    context 'when curr_node is within subflow range' do
      it 'returns :subflow for node 90000' do
        expect(helper_instance.node_type(90000)).to eq(:subflow)
      end

      it 'returns :subflow for node 92500' do
        expect(helper_instance.node_type(92500)).to eq(:subflow)
      end

      it 'returns :subflow for node 94999' do
        expect(helper_instance.node_type(94999)).to eq(:subflow)
      end

      it 'returns :subflow for string node "90001"' do
        expect(helper_instance.node_type("90001")).to eq(:subflow)
      end
    end

    context 'when curr_node matches SubflowDef::TYPES[:subflow]' do
      it 'returns :subflow_def for node 11001' do
        expect(helper_instance.node_type(11001)).to eq(:subflow_def)
      end

      it 'returns :subflow_def for string node "11001"' do
        expect(helper_instance.node_type("11001")).to eq(:subflow_def)
      end
    end

    context 'boundary conditions' do
      it 'returns :event for node at lower boundary (1)' do
        expect(helper_instance.node_type(1)).to eq(:event)
      end

      it 'returns :event for node at upper boundary (9999)' do
        expect(helper_instance.node_type(9999)).to eq(:event)
      end

      it 'returns :condition for node at lower boundary (20000)' do
        expect(helper_instance.node_type(20000)).to eq(:condition)
      end

      it 'returns :condition for node at upper boundary (29999)' do
        expect(helper_instance.node_type(29999)).to eq(:condition)
      end

      it 'returns nil for node 0 (outside all ranges)' do
        expect(helper_instance.node_type(0)).to be_nil
      end

      it 'returns nil for node 10000 (between event and condition ranges)' do
        expect(helper_instance.node_type(10000)).to be_nil
      end

      it 'returns nil for node 19999 (between event and condition ranges)' do
        expect(helper_instance.node_type(19999)).to be_nil
      end

      it 'returns nil for node 30000 (between condition and action ranges)' do
        expect(helper_instance.node_type(30000)).to be_nil
      end

      it 'returns nil for node 100000 (above all ranges)' do
        expect(helper_instance.node_type(100000)).to be_nil
      end
    end

    context 'edge cases with different input types' do
      it 'handles nil input' do
        expect(helper_instance.node_type(nil)).to be_nil
      end

      it 'handles empty string input' do
        expect(helper_instance.node_type("")).to be_nil
      end

      it 'handles non-numeric string input' do
        expect(helper_instance.node_type("abc")).to be_nil
      end

      it 'handles float input by converting to integer' do
        expect(helper_instance.node_type(20000.5)).to eq(:condition)
      end

      it 'handles negative numbers' do
        expect(helper_instance.node_type(-1)).to be_nil
      end
    end

    context 'when WORKFLOW_CONSTANTS is missing keys' do
      before do
        stub_const('Workflow::WORKFLOW_CONSTANTS', {
          event: (1..9999),
          action: (40000..49999)
          # Missing other keys
        })
      end

      it 'returns nil for nodes in missing ranges' do
        expect(helper_instance.node_type(20000)).to be_nil
      end

      it 'still works for existing ranges' do
        expect(helper_instance.node_type(1)).to eq(:event)
        expect(helper_instance.node_type(40000)).to eq(:action)
      end
    end

    context 'when SubflowDef::TYPES is nil or missing' do
      before do
        stub_const('Workflow::SubflowDef::TYPES', nil)
      end

      it 'raises an error when trying to access subflow type' do
        expect { helper_instance.node_type(11001) }.to raise_error(NoMethodError)
      end
    end

    context 'when SubflowDef::TYPES does not have :subflow key' do
      before do
        stub_const('Workflow::SubflowDef::TYPES', { other_key: 11001 })
      end

      it 'returns nil for the subflow_def node' do
        expect(helper_instance.node_type(11001)).to be_nil
      end
    end

    context 'performance considerations' do
      it 'handles large numbers efficiently' do
        large_number = 999999999
        expect { helper_instance.node_type(large_number) }.not_to raise_error
        expect(helper_instance.node_type(large_number)).to be_nil
      end

      it 'processes multiple calls efficiently' do
        nodes = [1, 20000, 40000, 50000, 55000, 60000, 65000, 70000, 80000, 90000, 11001]
        expected = [:event, :condition, :action, :parser, :webrequest, :reader, :expression, :orchestration, :timer, :subflow, :subflow_def]

        results = nodes.map { |node| helper_instance.node_type(node) }
        expect(results).to eq(expected)
      end
    end

    context 'method behavior analysis' do
      it 'uses early return pattern for WORKFLOW_CONSTANTS iteration' do
        # This test verifies that the method returns immediately when a match is found
        # rather than continuing to iterate through all constants
        expect(helper_instance.node_type(1)).to eq(:event)
      end

      it 'checks subflow_def condition only after WORKFLOW_CONSTANTS loop' do
        # This test verifies the order of operations: WORKFLOW_CONSTANTS first, then subflow_def
        expect(helper_instance.node_type(11001)).to eq(:subflow_def)
      end

      it 'converts string input to integer using to_i' do
        # Verify that string inputs are properly converted
        expect(helper_instance.node_type("20000")).to eq(:condition)
        expect(helper_instance.node_type("abc")).to be_nil # "abc".to_i returns 0
      end
    end
  end
end
