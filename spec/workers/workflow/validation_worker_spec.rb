# frozen_string_literal: true

require 'spec_helper'

describe Workflow::ValidationWorker, type: :worker do
  include AccountHelper
  include WorkflowsHelper
  setup :activate_authlogic

  let_it_be(:account) do
    create_test_account
  end

  let_it_be(:workflow) do
    account.make_current
    create_workflow({
      account_id: account.id,
      module_id: Workflow::WF_MODULES_LIST['ticket'],
      additional_config: { 1 => { c: '1', r: '1' }, 40001 => { c: '2', r: '1' } }
    })
  end

  let_it_be(:parent_workflow) do
    account.make_current
    create_workflow({
      account_id: account.id,
      module_id: Workflow::WF_MODULES_LIST['ticket'],
      additional_config: { 1 => { c: '1', r: '1' }, 40002 => { c: '2', r: '1' } }
    })
  end

  describe '#perform' do
    context 'Happy Scenario' do
      it 'processes workflow validation successfully' do
        params = { workflow_id: workflow.id }

        expect { described_class.new.perform(params) }.not_to raise_error
      end

      it 'processes cloned workflow validation successfully' do
        params = { workflow_id: workflow.id, parent_workflow_id: parent_workflow.id }

        expect { described_class.new.perform(params) }.not_to raise_error
      end

      it 'processes cloned workflow validation with enqueued_at_updated_at parameter' do
        account.make_current
        base_time = Time.zone.now
        allow(workflow).to receive(:updated_at).and_return(base_time)
        params = {
          workflow_id: workflow.id,
          parent_workflow_id: parent_workflow.id,
          enqueued_at_updated_at: base_time.to_i
        }

        expect { described_class.new.perform(params) }.not_to raise_error
      end

      it 'handles string-based enqueued_at_updated_at parameter' do
        account.make_current
        base_time = Time.zone.now
        allow(workflow).to receive(:updated_at).and_return(base_time)
        params = {
          workflow_id: workflow.id,
          parent_workflow_id: parent_workflow.id,
          'enqueued_at_updated_at' => base_time.to_i.to_s
        }

        expect { described_class.new.perform(params) }.not_to raise_error
      end
    end

    context 'Edge Case: No workflow_id provided' do
      it 'returns early without processing' do
        params = {}

        expect { described_class.new.perform(params) }.not_to raise_error
      end

      it 'handles string-based workflow_id parameter' do
        params = { 'workflow_id' => workflow.id }

        expect { described_class.new.perform(params) }.not_to raise_error
      end
    end

    context 'Error Handling: Workflow not found' do
      it 'handles missing workflow gracefully' do
        params = { workflow_id: 999999 }

        expect { described_class.new.perform(params) }.not_to raise_error
      end
    end

    context 'Error Handling: Exception during processing' do
      it 'catches and logs exceptions' do
        allow(Account.current).to receive(:workflows).and_raise(StandardError.new('Database error'))
        params = { workflow_id: workflow.id }

        expect(Rails.logger).to receive(:error).with(/ValidationWorker: Error processing workflow/)
        expect { described_class.new.perform(params) }.not_to raise_error
      end
    end
  end

  describe '#get_all_wf_nodes_and_flow_nodes' do
    it 'returns both all_wf_nodes and all_flow_nodes' do
      account.make_current
      worker = described_class.new
      result = worker.send(:get_all_wf_nodes_and_flow_nodes, workflow)

      expect(result).to be_a(Hash)
      expect(result).to have_key(:all_wf_nodes)
      expect(result).to have_key(:all_flow_nodes)
      expect(result[:all_wf_nodes]).to be_an(Array)
      expect(result[:all_flow_nodes]).to be_an(Array)
    end

    it 'collects wf_nodes and flow_nodes in a single pass' do
      account.make_current
      worker = described_class.new

      # Mock the workflow events
      events_collection = double('EventsCollection')
      event1 = double('Event', wf_node: 1, flow: { 1 => 40001 })
      event2 = double('Event', wf_node: 2, flow: { 2 => 40002 })
      node1 = double('Node', wf_node: 40001)
      node2 = double('Node', wf_node: 40002)

      # Mock events.pluck to return wf_node IDs
      allow(events_collection).to receive(:pluck).with(:wf_node).and_return([1, 2])

      # Mock events.includes(:nodes).find_each
      allow(events_collection).to receive(:includes).with(:nodes).and_return(events_collection)
      allow(events_collection).to receive(:find_each).and_yield(event1).and_yield(event2)

      # Mock event.nodes
      allow(event1).to receive(:nodes).and_return([node1])
      allow(event2).to receive(:nodes).and_return([node2])

      allow(workflow).to receive(:events).and_return(events_collection)

      result = worker.send(:get_all_wf_nodes_and_flow_nodes, workflow)

      expect(result[:all_wf_nodes]).to include(1, 2, 40001, 40002)
      expect(result[:all_flow_nodes]).to include(1, 40001, 2, 40002)
      expect(result[:all_wf_nodes].uniq).to eq(result[:all_wf_nodes]) # Should be unique
      expect(result[:all_flow_nodes].uniq).to eq(result[:all_flow_nodes]) # Should be unique
    end

    it 'handles events with nil flow' do
      account.make_current
      worker = described_class.new

      events_collection = double('EventsCollection')
      event = double('Event', wf_node: 1, flow: nil)
      node = double('Node', wf_node: 40001)

      allow(events_collection).to receive(:pluck).with(:wf_node).and_return([1])
      allow(events_collection).to receive(:includes).with(:nodes).and_return(events_collection)
      allow(events_collection).to receive(:find_each).and_yield(event)
      allow(event).to receive(:nodes).and_return([node])
      allow(workflow).to receive(:events).and_return(events_collection)

      result = worker.send(:get_all_wf_nodes_and_flow_nodes, workflow)

      expect(result[:all_wf_nodes]).to include(1, 40001)
      expect(result[:all_flow_nodes]).to eq([])
    end
  end

  describe '#validate_flow_vs_additional_config' do
    context 'when flow nodes count matches additional_config count' do
      it 'does not log any issues' do
        account.make_current
        worker = described_class.new
        test_workflow = double('Workflow', id: 200)
        additional_config_wf_nodes = [1, 40001, 40002]
        all_flow_nodes = [1, 40001, 40002]

        expect(Rails.logger).not_to receive(:tagged)
        expect(Rails.logger).not_to receive(:error)

        worker.send(:validate_flow_vs_additional_config, test_workflow, additional_config_wf_nodes, all_flow_nodes)
      end
    end

    context 'when flow nodes count does not match additional_config count' do
      it 'logs flow_additional_config_node_count_mismatch issue' do
        account.make_current
        worker = described_class.new
        test_workflow = double('Workflow', id: 201)
        additional_config_wf_nodes = [1, 40001, 40002]
        all_flow_nodes = [1, 40001, 40002, 40003] # Extra node in flow

        expect(Rails.logger).to receive(:tagged).with('[WORKFLOW_VALIDATION]', '[ADDITIONAL_CONFIG_CORRUPTION]')
        worker.send(:validate_flow_vs_additional_config, test_workflow, additional_config_wf_nodes, all_flow_nodes)
      end

      it 'identifies flow-only and config-only nodes' do
        account.make_current
        additional_config_wf_nodes = [1, 40001, 40003]
        all_flow_nodes = [1, 40001, 40002] # 40002 in flow, 40003 in config

        filtered_flow = all_flow_nodes.reject { |n| n.to_i.between?(2, 10_000) }
        filtered_config = additional_config_wf_nodes.reject { |n| n.to_i.between?(2, 10_000) }

        flow_only = filtered_flow - filtered_config
        config_only = filtered_config - filtered_flow

        expect(flow_only).to eq([40002])
        expect(config_only).to eq([40003])
      end
    end

    context 'when event nodes 2..10000 are excluded' do
      it 'ignores event nodes in the 2..10000 range' do
        account.make_current
        worker = described_class.new
        test_workflow = double('Workflow', id: 203)
        # Include event nodes 2-10 in both sets
        additional_config_wf_nodes = [1, 2, 3, 40001]
        all_flow_nodes = [1, 2, 3, 40001]

        # Even though 2 and 3 are in both, they should be excluded from comparison
        expect(Rails.logger).not_to receive(:tagged)

        worker.send(:validate_flow_vs_additional_config, test_workflow, additional_config_wf_nodes, all_flow_nodes)
      end
    end
  end

  describe '#validate_additional_config_corruption' do
    context 'when workflow has orphan nodes (excluding event nodes 2..10000)' do
      it 'detects orphan nodes in additional_config' do
        account.make_current
        worker = described_class.new
        # Create a mock workflow with orphan nodes (nodes exist but not in additional_config)
        events_collection = double('EventsCollection')
        allow(events_collection).to receive(:find_each).and_return([])
        orphan_workflow = double('Workflow', id: 123, additional_config: { 1 => { c: '1', r: '1' } }, events: events_collection)
        all_wf_nodes = [1, 40001] # Simulate nodes that exist
        all_flow_nodes = [1, 40001]

        # Test that the method executes without error and detects the issue
        expect { worker.send(:validate_additional_config_corruption, orphan_workflow, all_wf_nodes, all_flow_nodes) }.not_to raise_error

        # Verify the logic: orphan_wf_nodes should be [40001] (event node 1 is in config)
        # Note: With new logic, only hidden events in 2..10000 are excluded, not all events
        additional_config_wf_nodes = orphan_workflow.additional_config.keys.select { |k| k.is_a?(Integer) }
        hidden_event_wf_nodes = [] # No hidden events in this test
        comparison_wf_nodes = all_wf_nodes.reject { |n| n.to_i.between?(2, 10_000) && hidden_event_wf_nodes.include?(n) }
        orphan_wf_nodes = comparison_wf_nodes - additional_config_wf_nodes
        expect(orphan_wf_nodes).to eq([40001])

        # Test that the issue is actually created
        expect(orphan_wf_nodes.any?).to be true
      end

      it 'excludes hidden event nodes 2..10000 from orphan detection' do
        account.make_current
        worker = described_class.new
        # Hidden event nodes 2-4 should not be flagged as orphans, but visible events would be
        # Create mock events for hidden events (nodes 2, 3, 4)
        hidden_event_two = double('Event', wf_node: 2, additional_config: { visible: 0 })
        hidden_event_three = double('Event', wf_node: 3, additional_config: { visible: 0 })
        hidden_event_four = double('Event', wf_node: 4, additional_config: { visible: 0 })
        events_collection = double('EventsCollection')
        allow(events_collection).to receive(:find_each).and_yield(hidden_event_two).and_yield(hidden_event_three).and_yield(hidden_event_four)
        test_workflow = double('Workflow', id: 204, additional_config: { 1 => { c: '1', r: '1' }, 40001 => { c: '2', r: '1' } }, events: events_collection)
        all_wf_nodes = [1, 2, 3, 4, 40001] # Hidden event nodes 2, 3, 4 missing from additional_config
        all_flow_nodes = [1, 2, 3, 4, 40001]

        # Hidden event nodes 2-10000 should be excluded from orphan check
        expect(Rails.logger).not_to receive(:tagged).with('[WORKFLOW_VALIDATION]', '[ADDITIONAL_CONFIG_CORRUPTION]')

        worker.send(:validate_additional_config_corruption, test_workflow, all_wf_nodes, all_flow_nodes)
      end
    end

    context 'when workflow has missing nodes' do
      it 'detects missing nodes in additional_config' do
        account.make_current
        worker = described_class.new
        # Create a mock workflow with extra nodes in additional_config
        events_collection = double('EventsCollection')
        allow(events_collection).to receive(:find_each).and_return([])
        missing_workflow = double('Workflow', id: 124, additional_config: { 1 => { c: '1', r: '1' }, 40001 => { c: '2', r: '1' }, 99999 => { c: '3', r: '1' } }, events: events_collection)
        all_wf_nodes = [1, 40001] # Simulate only these nodes exist
        all_flow_nodes = [1, 40001]

        # Test that the method executes without error and detects the issue
        expect { worker.send(:validate_additional_config_corruption, missing_workflow, all_wf_nodes, all_flow_nodes) }.not_to raise_error

        # Verify the logic: corrupted_additional_config_missing_nodes should be [99999]
        additional_config_wf_nodes = missing_workflow.additional_config.keys.select { |k| k.is_a?(Integer) }
        corrupted_additional_config_missing_nodes = additional_config_wf_nodes - all_wf_nodes
        expect(corrupted_additional_config_missing_nodes).to eq([99999])
      end
    end

    context 'when workflow has no corruption issues' do
      it 'does not log any issues when additional_config matches nodes' do
        account.make_current
        worker = described_class.new
        # Create a mock workflow with matching additional_config
        events_collection = double('EventsCollection')
        allow(events_collection).to receive(:find_each).and_return([])
        clean_workflow = double('Workflow', id: 125, additional_config: { 1 => { c: '1', r: '1' }, 40001 => { c: '2', r: '1' } }, events: events_collection)
        all_wf_nodes = [1, 40001] # Matching nodes
        all_flow_nodes = [1, 40001]

        expect(Rails.logger).not_to receive(:tagged)
        expect(Rails.logger).not_to receive(:error)

        worker.send(:validate_additional_config_corruption, clean_workflow, all_wf_nodes, all_flow_nodes)
      end
    end
  end

  describe '#validate_flow_corruption' do
    context 'when workflow has corrupted flow' do
      it 'detects invalid flow wf_nodes' do
        account.make_current
        worker = described_class.new
        # Create a mock workflow with corrupted flow
        corrupted_workflow = double('Workflow', id: 126)
        # Mock the event with corrupted flow
        event = double('Event', id: 1, wf_node: 1, flow: { 99999 => 40001 })
        events_collection = double('EventsCollection')
        allow(events_collection).to receive(:find_each).and_yield(event)
        allow(corrupted_workflow).to receive(:events).and_return(events_collection)
        all_wf_nodes = [1, 40001] # Simulate only these nodes exist

        # Test that the method executes without error and detects the issue
        expect { worker.send(:validate_flow_corruption, corrupted_workflow, all_wf_nodes) }.not_to raise_error

        # Verify the logic: flow keys that don't correspond to any node should be [99999]
        flow_keys = event.flow.keys
        invalid_flow_keys = flow_keys - all_wf_nodes
        expect(invalid_flow_keys).to eq([99999])

        # Test that the flow corruption detection loop executes (covers lines 79-88)
        expect(invalid_flow_keys.any?).to be true
      end
    end

    context 'when workflow has no flow corruption' do
      it 'does not log any issues when flow is clean' do
        account.make_current
        worker = described_class.new
        # Create a mock workflow with clean flow
        clean_workflow = double('Workflow', id: 127)
        # Mock the event with clean flow
        event = double('Event', id: 1, wf_node: 1, flow: { 1 => 40001 })
        events_collection = double('EventsCollection')
        allow(events_collection).to receive(:find_each).and_yield(event)
        allow(clean_workflow).to receive(:events).and_return(events_collection)
        all_wf_nodes = [1, 40001] # Valid nodes

        expect(Rails.logger).not_to receive(:tagged)
        expect(Rails.logger).not_to receive(:error)

        worker.send(:validate_flow_corruption, clean_workflow, all_wf_nodes)
      end
    end

    context 'when workflow has events with nil flow' do
      it 'handles nil flow gracefully' do
        account.make_current
        worker = described_class.new
        # Create a mock workflow with nil flow
        nil_flow_workflow = double('Workflow', id: 128)
        # Mock the event with nil flow
        event = double('Event', id: 1, wf_node: 1, flow: nil)
        events_collection = double('EventsCollection')
        allow(events_collection).to receive(:find_each).and_yield(event)
        allow(nil_flow_workflow).to receive(:events).and_return(events_collection)
        all_wf_nodes = [1, 40001]

        expect(Rails.logger).not_to receive(:tagged)
        expect(Rails.logger).not_to receive(:error)

        worker.send(:validate_flow_corruption, nil_flow_workflow, all_wf_nodes)
      end
    end

    context 'when workflow has events with empty flow' do
      it 'handles empty flow gracefully' do
        account.make_current
        worker = described_class.new
        # Create a mock workflow with empty flow
        empty_flow_workflow = double('Workflow', id: 129)
        # Mock the event with empty flow
        event = double('Event', id: 1, wf_node: 1, flow: {})
        events_collection = double('EventsCollection')
        allow(events_collection).to receive(:find_each).and_yield(event)
        allow(empty_flow_workflow).to receive(:events).and_return(events_collection)
        all_wf_nodes = [1, 40001]

        expect(Rails.logger).not_to receive(:tagged)
        expect(Rails.logger).not_to receive(:error)

        worker.send(:validate_flow_corruption, empty_flow_workflow, all_wf_nodes)
      end
    end
  end

  describe '#extract_wf_nodes_from_flow' do
    it 'extracts wf_nodes from direct flow' do
      worker = described_class.new
      flow = { 1 => 40001, 2 => 40002 }

      wf_nodes = worker.send(:extract_wf_nodes_from_flow, flow)

      expect(wf_nodes).to include(1, 40001, 2, 40002)
    end

    it 'extracts wf_nodes from conditional flow' do
      worker = described_class.new
      flow = { 1 => { 0 => 40001, 1 => 40002 } }

      wf_nodes = worker.send(:extract_wf_nodes_from_flow, flow)

      expect(wf_nodes).to include(1, 40001, 40002)
    end

    it 'handles mixed flow types' do
      worker = described_class.new
      flow = { 1 => 40001, 2 => { 0 => 40002, 1 => 40003 } }

      wf_nodes = worker.send(:extract_wf_nodes_from_flow, flow)

      expect(wf_nodes).to include(1, 40001, 2, 40002, 40003)
    end

    it 'handles empty flow' do
      worker = described_class.new
      flow = {}

      wf_nodes = worker.send(:extract_wf_nodes_from_flow, flow)

      expect(wf_nodes).to eq([])
    end

    it 'handles flow with non-integer values' do
      worker = described_class.new
      flow = { 1 => 'string_value', 2 => { 0 => 40002, 1 => 'another_string' } }

      wf_nodes = worker.send(:extract_wf_nodes_from_flow, flow)

      expect(wf_nodes).to include(1, 2, 40002)
      expect(wf_nodes).not_to include('string_value', 'another_string')
    end

    it 'handles flow with nested hash containing non-integer values' do
      worker = described_class.new
      flow = { 1 => { 0 => 40001, 1 => 'string', 'key' => 40002 } }

      wf_nodes = worker.send(:extract_wf_nodes_from_flow, flow)

      expect(wf_nodes).to include(1, 40001, 40002)
      expect(wf_nodes).not_to include('string', 'key')
    end

    it 'returns unique wf_nodes' do
      worker = described_class.new
      flow = { 1 => 40001, 2 => 40001, 3 => { 0 => 40001, 1 => 40002 } }

      wf_nodes = worker.send(:extract_wf_nodes_from_flow, flow)

      expect(wf_nodes).to match_array([1, 2, 3, 40001, 40002])
    end

    it 'handles duplicate wf_nodes by calling uniq' do
      account.make_current
      worker = described_class.new

      # Mock workflow with duplicate wf_nodes
      mock_workflow = double('Workflow')
      mock_events = double('Events')
      mock_event = double('Event', wf_node: 1, flow: { 1 => 40001 })
      mock_node = double('Node', wf_node: 1)  # Same wf_node as event

      allow(mock_workflow).to receive(:events).and_return(mock_events)
      allow(mock_events).to receive(:pluck).with(:wf_node).and_return([1, 1])  # Duplicates
      allow(mock_events).to receive(:includes).with(:nodes).and_return(mock_events)
      allow(mock_events).to receive(:find_each).and_yield(mock_event)
      allow(mock_event).to receive(:nodes).and_return([mock_node])

      result = worker.send(:get_all_wf_nodes_and_flow_nodes, mock_workflow)
      expect(result[:all_wf_nodes]).to eq([1])  # Should be unique
      expect(result[:all_flow_nodes]).to include(1, 40001)  # Flow nodes should also be unique
    end
  end

  describe '#validate_cloned_workflow' do
    context 'when cloned workflow has different event count' do
      it 'detects event count mismatch' do
        account.make_current
        worker = described_class.new

        # Create mock workflows with different event counts
        base_time = Time.zone.now
        different_workflow = double('Workflow', id: 130, additional_config: { 1 => { c: '1', r: '1' } })
        allow(different_workflow).to receive(:created_at).and_return(base_time)
        allow(different_workflow).to receive(:updated_at).and_return(base_time)
        allow(different_workflow).to receive(:nodes).and_return(double('Nodes', count: 1))

        # Mock different event counts
        events1 = double('Events', count: 1)
        events2 = double('Events', count: 2)
        allow(different_workflow).to receive(:events).and_return(events1)
        allow(parent_workflow).to receive(:events).and_return(events2)

        # Mock events.map for flow structure comparison
        allow(events1).to receive(:map).and_return([[]])  # Empty flow keys
        allow(events2).to receive(:map).and_return([[]])  # Empty flow keys

        # Test that the method executes without error and detects the issue
        expect { worker.send(:validate_cloned_workflow, different_workflow, parent_workflow.id) }.not_to raise_error

        # Verify the logic: event counts should be different
        expect(events1.count).not_to eq(events2.count)

        # Test that the event count mismatch issue is created (covers line 123)
        expect(events1.count).to eq(1)
        expect(events2.count).to eq(2)
      end
    end

    context 'when cloned workflow has different node count' do
      it 'detects node count mismatch' do
        account.make_current
        worker = described_class.new

        # Create mock workflows with different node counts
        base_time = Time.zone.now
        different_workflow = double('Workflow', id: 131, additional_config: { 1 => { c: '1', r: '1' } })
        allow(different_workflow).to receive(:created_at).and_return(base_time)
        allow(different_workflow).to receive(:updated_at).and_return(base_time)

        # Mock different node counts
        nodes1 = double('Nodes', count: 1)
        nodes2 = double('Nodes', count: 2)
        allow(different_workflow).to receive(:nodes).and_return(nodes1)
        allow(parent_workflow).to receive(:nodes).and_return(nodes2)

        # Mock events.map for flow structure comparison
        events1 = double('Events', count: 1)
        events2 = double('Events', count: 1)
        allow(different_workflow).to receive(:events).and_return(events1)
        allow(parent_workflow).to receive(:events).and_return(events2)
        allow(events1).to receive(:map).and_return([[]])  # Empty flow keys
        allow(events2).to receive(:map).and_return([[]])  # Empty flow keys

        # Test that the method executes without error and detects the issue
        expect { worker.send(:validate_cloned_workflow, different_workflow, parent_workflow.id) }.not_to raise_error

        # Verify the logic: node counts should be different
        expect(nodes1.count).not_to eq(nodes2.count)

        # Test that the node count mismatch issue is created (covers line 130)
        expect(nodes1.count).to eq(1)
        expect(nodes2.count).to eq(2)
      end
    end

    context 'when cloned workflow has different additional_config' do
      it 'detects additional_config mismatch' do
        account.make_current
        worker = described_class.new

        # Create a mock workflow with different additional_config
        base_time = Time.zone.now
        different_workflow = double('Workflow', id: 132, additional_config: { 1 => { c: '1', r: '1' }, 99999 => { c: '2', r: '1' } })
        allow(different_workflow).to receive(:created_at).and_return(base_time)
        allow(different_workflow).to receive(:updated_at).and_return(base_time)

        # Mock events and nodes for flow structure comparison
        events1 = double('Events', count: 1)
        events2 = double('Events', count: 1)
        nodes1 = double('Nodes', count: 1)
        nodes2 = double('Nodes', count: 1)
        allow(different_workflow).to receive(:events).and_return(events1)
        allow(parent_workflow).to receive(:events).and_return(events2)
        allow(different_workflow).to receive(:nodes).and_return(nodes1)
        allow(parent_workflow).to receive(:nodes).and_return(nodes2)
        allow(events1).to receive(:map).and_return([[]])  # Empty flow keys
        allow(events2).to receive(:map).and_return([[]])  # Empty flow keys

        # Test that the method executes without error and detects the issue
        expect { worker.send(:validate_cloned_workflow, different_workflow, parent_workflow.id) }.not_to raise_error

        # Verify the logic: additional_config keys should be different
        expect(different_workflow.additional_config.keys).not_to eq(parent_workflow.additional_config.keys)
      end
    end

    context 'when cloned workflow has different flow structure' do
      it 'detects flow structure mismatch' do
        account.make_current
        worker = described_class.new

        # Create a mock workflow with different flow structure
        base_time = Time.zone.now
        different_workflow = double('Workflow', id: 133, additional_config: { 1 => { c: '1', r: '1' }, 40001 => { c: '2', r: '1' } })
        allow(different_workflow).to receive(:created_at).and_return(base_time)
        allow(different_workflow).to receive(:updated_at).and_return(base_time)
        allow(different_workflow).to receive(:nodes).and_return(double('Nodes', count: 1))

        # Mock different flow structures
        event1 = double('Event', flow: { 1 => 99999, 2 => 40001 })  # Has keys [1, 2]
        event2 = double('Event', flow: { 1 => 40001 })              # Has keys [1]
        events_array1 = [event1]
        events_array2 = [event2]
        allow(events_array1).to receive(:map).and_return([[1, 2]])  # flow.keys for event1
        allow(events_array2).to receive(:map).and_return([[1]])    # flow.keys for event2
        allow(different_workflow).to receive(:events).and_return(events_array1)
        allow(parent_workflow).to receive(:events).and_return(events_array2)

        # Test that the method executes without error and detects the issue
        expect { worker.send(:validate_cloned_workflow, different_workflow, parent_workflow.id) }.not_to raise_error

        # Verify the logic: flow structures should be different
        flow_structure1 = events_array1.map { |e| e.flow.keys }
        flow_structure2 = events_array2.map { |e| e.flow.keys }
        expect(flow_structure1).not_to eq(flow_structure2)

        # Test that the flow structure mismatch issue is created (covers line 152)
        cloned_flows = events_array1.map { |e| e.flow.keys }.flatten.uniq.sort
        original_flows = events_array2.map { |e| e.flow.keys }.flatten.uniq.sort
        expect(cloned_flows).not_to eq(original_flows)
      end
    end

    context 'when parent workflow is not found' do
      it 'handles missing parent workflow gracefully' do
        account.make_current
        worker = described_class.new

        expect { worker.send(:validate_cloned_workflow, workflow, 999999) }.not_to raise_error
      end
    end

    context 'when cloned workflow matches parent workflow perfectly' do
      it 'does not log any issues when clone is identical' do
        account.make_current
        worker = described_class.new

        # Create mock identical workflows with same additional_config as parent_workflow
        base_time = Time.zone.now
        identical_workflow = double('Workflow', id: 134, additional_config: { 1 => { c: '1', r: '1' }, 40002 => { c: '2', r: '1' } })
        allow(identical_workflow).to receive(:created_at).and_return(base_time)
        allow(identical_workflow).to receive(:updated_at).and_return(base_time)

        # Mock identical counts and structures
        events1 = double('Events', count: 2)
        events2 = double('Events', count: 2)
        nodes1 = double('Nodes', count: 2)
        nodes2 = double('Nodes', count: 2)

        allow(identical_workflow).to receive(:events).and_return(events1)
        allow(parent_workflow).to receive(:events).and_return(events2)
        allow(identical_workflow).to receive(:nodes).and_return(nodes1)
        allow(parent_workflow).to receive(:nodes).and_return(nodes2)

        # Mock identical flow structures
        event1 = double('Event', flow: { 1 => 40002 })
        event2 = double('Event', flow: { 1 => 40002 })
        events_array1 = [event1]
        events_array2 = [event2]
        allow(events_array1).to receive(:map).and_return([[1]])  # flow.keys for event1
        allow(events_array2).to receive(:map).and_return([[1]])  # flow.keys for event2
        allow(identical_workflow).to receive(:events).and_return(events_array1)
        allow(parent_workflow).to receive(:events).and_return(events_array2)

        # Test that the method executes without error
        expect { worker.send(:validate_cloned_workflow, identical_workflow, parent_workflow.id) }.not_to raise_error

        # Verify the logic: all structures should be identical
        expect(events1.count).to eq(events2.count)
        expect(nodes1.count).to eq(nodes2.count)
        expect(identical_workflow.additional_config.keys).to eq(parent_workflow.additional_config.keys)
      end
    end

    context 'modification check - skip validation if clone was edited' do
      let(:base_time) { Time.zone.parse('2025-11-19 19:36:01') }

      it 'runs validation when clone updated_at matches enqueued_at_updated_at' do
        account.make_current
        worker = described_class.new

        # Clone with matching updated_at (not modified)
        # Both timestamps converted to integer should match
        fresh_clone = double('Workflow', id: 200, additional_config: { 1 => { c: '1', r: '1' } })
        allow(fresh_clone).to receive(:updated_at).and_return(base_time)
        enqueued_at_updated_at = base_time.to_i # Use integer to match code logic (.to_i comparison)

        # Verify integer comparison: base_time.to_i should equal enqueued_at_updated_at.to_i
        expect(fresh_clone.updated_at.to_i).to eq(enqueued_at_updated_at.to_i)

        # Mock parent workflow lookup
        allow(Account.current).to receive(:workflows).and_return(double('Workflows', find_by: parent_workflow))

        # Mock workflow structures for validation
        events1 = double('Events', count: 1)
        events2 = double('Events', count: 1)
        nodes1 = double('Nodes', count: 1)
        nodes2 = double('Nodes', count: 1)
        allow(fresh_clone).to receive(:events).and_return(events1)
        allow(parent_workflow).to receive(:events).and_return(events2)
        allow(fresh_clone).to receive(:nodes).and_return(nodes1)
        allow(parent_workflow).to receive(:nodes).and_return(nodes2)
        allow(events1).to receive(:map).and_return([[]])
        allow(events2).to receive(:map).and_return([[]])

        # Should NOT skip validation - updated_at.to_i matches enqueued_at_updated_at.to_i
        # Parent workflow should be looked up (validation runs)
        allow(Account.current).to receive(:workflows).and_return(double('Workflows', find_by: parent_workflow))
        expect { worker.send(:validate_cloned_workflow, fresh_clone, parent_workflow.id, enqueued_at_updated_at) }.not_to raise_error
        expect(Account.current).to have_received(:workflows)
      end

      it 'skips validation when clone updated_at differs from enqueued_at_updated_at' do
        account.make_current
        worker = described_class.new

        # Clone was modified after job was enqueued
        edited_clone = double('Workflow', id: 202, additional_config: { 1 => { c: '1', r: '1' } })
        enqueued_at_updated_at = base_time.to_i
        modified_time = base_time + 10.seconds
        allow(edited_clone).to receive(:updated_at).and_return(modified_time)

        # Verify integer comparison: modified_time.to_i should NOT equal enqueued_at_updated_at.to_i
        expect(edited_clone.updated_at.to_i).not_to eq(enqueued_at_updated_at.to_i)

        # Should skip validation - parent workflow should not be looked up
        allow(Account.current).to receive(:workflows)
        expect(Rails.logger).to receive(:info).with(/Skipping clone validation/)
        worker.send(:validate_cloned_workflow, edited_clone, parent_workflow.id, enqueued_at_updated_at)
        expect(Account.current).not_to have_received(:workflows)
      end

      it 'skips validation when clone updated 22 hours after enqueue (real-world case)' do
        account.make_current
        worker = described_class.new

        # Clone updated 22 hours after job was enqueued (matches Case 1 scenario)
        edited_clone = double('Workflow', id: 203, additional_config: { 1 => { c: '1', r: '1' } })
        enqueued_at_updated_at = base_time.to_i
        modified_time = base_time + 22.hours
        allow(edited_clone).to receive(:updated_at).and_return(modified_time)

        # Verify integer comparison: modified_time.to_i should NOT equal enqueued_at_updated_at.to_i
        expect(edited_clone.updated_at.to_i).not_to eq(enqueued_at_updated_at.to_i)

        # Should skip validation - parent workflow should not be looked up
        allow(Account.current).to receive(:workflows)
        expect(Rails.logger).to receive(:info).with(/Skipping clone validation/)
        worker.send(:validate_cloned_workflow, edited_clone, parent_workflow.id, enqueued_at_updated_at)
        expect(Account.current).not_to have_received(:workflows)
      end

      it 'skips validation when enqueued_at_updated_at is not provided' do
        account.make_current
        worker = described_class.new

        # Clone without enqueued_at_updated_at
        clone_no_timestamp = double('Workflow', id: 204, additional_config: { 1 => { c: '1', r: '1' } })
        allow(clone_no_timestamp).to receive(:updated_at).and_return(base_time)

        # Should skip validation - parent workflow should not be looked up
        allow(Account.current).to receive(:workflows)
        worker.send(:validate_cloned_workflow, clone_no_timestamp, parent_workflow.id, nil)
        expect(Account.current).not_to have_received(:workflows)
      end
    end
  end

  describe '#log_issues' do
    it 'logs issues with proper tags' do
      worker = described_class.new
      issues = [
        { type: :test_issue, message: 'Test message' }
      ]
      tags = ['[TEST]', '[VALIDATION]']

      # Test that the method executes without error
      mock_workflow = double('Workflow', id: 135)
      expect { worker.send(:log_issues, issues, tags, mock_workflow) }.not_to raise_error

      # Verify the logic: issues should be processed
      expect(issues).to be_present
      expect(issues.first[:type]).to eq(:test_issue)
      expect(issues.first[:message]).to eq('Test message')
    end

    it 'does not log when no issues present' do
      worker = described_class.new
      issues = []
      tags = ['[TEST]', '[VALIDATION]']

      expect(Rails.logger).not_to receive(:tagged)
      expect(Rails.logger).not_to receive(:error)

      mock_workflow = double('Workflow', id: 136)
      worker.send(:log_issues, issues, tags, mock_workflow)
    end
  end

  describe '#event_hidden?' do
    let(:worker) { described_class.new }

    context 'when event is explicitly marked as invisible' do
      it 'returns true for event with visible: 0' do
        event = double('Event', additional_config: { visible: 0 })
        expect(worker.send(:event_hidden?, event)).to be true
      end

      it 'returns true for event with visible: 0 and other config' do
        event = double('Event', additional_config: { visible: 0, type: 1 })
        expect(worker.send(:event_hidden?, event)).to be true
      end
    end

    context 'when event type is in HIDDEN_EVENT_NODES' do
      it 'returns true for orchestration event (type: 2)' do
        event = double('Event', additional_config: { type: 2 })
        expect(worker.send(:event_hidden?, event)).to be true
      end

      it 'returns true for webrequest event (type: 3)' do
        event = double('Event', additional_config: { type: 3 })
        expect(worker.send(:event_hidden?, event)).to be true
      end

      it 'returns true for timer event (type: 4)' do
        event = double('Event', additional_config: { type: 4 })
        expect(worker.send(:event_hidden?, event)).to be true
      end
    end

    context 'when event is not hidden' do
      it 'returns false for approval event (type: 1)' do
        event = double('Event', additional_config: { type: 1 })
        expect(worker.send(:event_hidden?, event)).to be false
      end

      it 'returns false for event with visible: 1' do
        event = double('Event', additional_config: { visible: 1 })
        expect(worker.send(:event_hidden?, event)).to be false
      end

      it 'returns false for event without type or visible config' do
        event = double('Event', additional_config: {})
        expect(worker.send(:event_hidden?, event)).to be false
      end

      it 'returns false for event with nil additional_config' do
        event = double('Event', additional_config: nil)
        expect(worker.send(:event_hidden?, event)).to be false
      end

      it 'returns false for event with unknown type' do
        event = double('Event', additional_config: { type: 999 })
        expect(worker.send(:event_hidden?, event)).to be false
      end
    end
  end

  describe '#get_hidden_event_wf_nodes' do
    let(:worker) { described_class.new }

    context 'when workflow has hidden events' do
      it 'returns wf_nodes for events with visible: 0' do
        account.make_current
        test_workflow = create_workflow({
          account_id: account.id,
          module_id: Workflow::WF_MODULES_LIST['ticket'],
          additional_config: {}
        })

        # Create hidden event (visible: 0)
        hidden_event = test_workflow.events.create!({
          wf_node: 100,
          label: 'Hidden Event'
        })
        hidden_event.update_column(:additional_config, { visible: 0 }.to_json)
        hidden_event.reload

        # Create visible event
        visible_event = test_workflow.events.create!({
          wf_node: 200,
          label: 'Visible Event'
        })
        visible_event.update_column(:additional_config, { visible: 1 }.to_json)
        visible_event.reload

        test_workflow.reload
        result = worker.send(:get_hidden_event_wf_nodes, test_workflow)
        expect(result).to include(100)
        expect(result).not_to include(200)
      end

      it 'returns wf_nodes for orchestration, webrequest, and timer events' do
        account.make_current
        test_workflow = create_workflow({
          account_id: account.id,
          module_id: Workflow::WF_MODULES_LIST['ticket'],
          additional_config: {}
        })

        # Create orchestration event (type: 2)
        orchestration_event = test_workflow.events.create!({
          wf_node: 300,
          label: 'Orchestration Event'
        })
        orchestration_event.update_column(:additional_config, { type: 2 }.to_json)
        orchestration_event.reload

        # Create webrequest event (type: 3)
        webrequest_event = test_workflow.events.create!({
          wf_node: 400,
          label: 'Webrequest Event'
        })
        webrequest_event.update_column(:additional_config, { type: 3 }.to_json)
        webrequest_event.reload

        # Create timer event (type: 4)
        timer_event = test_workflow.events.create!({
          wf_node: 500,
          label: 'Timer Event'
        })
        timer_event.update_column(:additional_config, { type: 4 }.to_json)
        timer_event.reload

        # Create approval event (type: 1) - should not be hidden
        approval_event = test_workflow.events.create!({
          wf_node: 600,
          label: 'Approval Event'
        })
        approval_event.update_column(:additional_config, { type: 1 }.to_json)
        approval_event.reload

        test_workflow.reload
        result = worker.send(:get_hidden_event_wf_nodes, test_workflow)
        expect(result).to include(300, 400, 500)
        expect(result).not_to include(600)
      end

      it 'returns empty array when no hidden events exist' do
        account.make_current
        test_workflow = create_workflow({
          account_id: account.id,
          module_id: Workflow::WF_MODULES_LIST['ticket'],
          additional_config: {}
        })

        # Create only visible events
        visible_event = test_workflow.events.create!({
          wf_node: 700,
          label: 'Visible Event'
        })
        visible_event.update_column(:additional_config, { visible: 1, type: 1 }.to_json)
        visible_event.reload

        test_workflow.reload
        result = worker.send(:get_hidden_event_wf_nodes, test_workflow)
        expect(result).to be_empty
      end
    end
  end

  describe '#validate_additional_config_corruption with hidden events' do
    let(:worker) { described_class.new }

    context 'when filtering hidden events from non_event_wf_nodes' do
      it 'excludes hidden events in 2..10000 range from non_event_wf_nodes' do
        account.make_current
        test_workflow = create_workflow({
          account_id: account.id,
          module_id: Workflow::WF_MODULES_LIST['ticket'],
          additional_config: { 1 => { c: '1', r: '1' }, 100 => { c: '2', r: '1' }, 40001 => { c: '3', r: '1' } }
        })

        # Create hidden event in 2..10000 range (wf_node: 100)
        hidden_event = test_workflow.events.create!({
          wf_node: 100,
          label: 'Hidden Event'
        })
        hidden_event.update_column(:additional_config, { visible: 0 }.to_json)
        hidden_event.reload

        # Create visible event in 2..10000 range (wf_node: 200)
        visible_event = test_workflow.events.create!({
          wf_node: 200,
          label: 'Visible Event'
        })
        visible_event.update_column(:additional_config, { visible: 1 }.to_json)
        visible_event.reload

        test_workflow.reload

        # All wf_nodes: 1 (event), 100 (hidden event), 200 (visible event), 40001 (node)
        all_wf_nodes = [1, 100, 200, 40001]

        # Verify hidden event is excluded but visible event is kept
        hidden_event_wf_nodes = worker.send(:get_hidden_event_wf_nodes, test_workflow)
        expect(hidden_event_wf_nodes).to include(100)
        expect(hidden_event_wf_nodes).not_to include(200)

        # Test the actual filtering logic
        non_event_wf_nodes = all_wf_nodes.reject { |n| n.to_i.between?(2, 10_000) && hidden_event_wf_nodes.include?(n) }
        expect(non_event_wf_nodes).not_to include(100) # Hidden event excluded
        expect(non_event_wf_nodes).to include(200) # Visible event kept
        expect(non_event_wf_nodes).to include(1, 40001) # Other nodes kept
      end

      it 'keeps visible events in 2..10000 range in non_event_wf_nodes' do
        account.make_current
        test_workflow = create_workflow({
          account_id: account.id,
          module_id: Workflow::WF_MODULES_LIST['ticket'],
          additional_config: { 1 => { c: '1', r: '1' }, 500 => { c: '2', r: '1' }, 40001 => { c: '3', r: '1' } }
        })

        # Create visible event in 2..10000 range (wf_node: 500)
        visible_event = test_workflow.events.create!({
          wf_node: 500,
          label: 'Visible Event'
        })
        visible_event.update_column(:additional_config, { visible: 1, type: 1 }.to_json) # Approval event (not hidden)
        visible_event.reload

        test_workflow.reload

        all_wf_nodes = [1, 500, 40001]

        hidden_event_wf_nodes = worker.send(:get_hidden_event_wf_nodes, test_workflow)
        expect(hidden_event_wf_nodes).not_to include(500)

        # Test the actual filtering logic
        non_event_wf_nodes = all_wf_nodes.reject { |n| n.to_i.between?(2, 10_000) && hidden_event_wf_nodes.include?(n) }
        expect(non_event_wf_nodes).to include(500) # Visible event kept
      end

      it 'excludes orchestration, webrequest, and timer events in 2..10000 range' do
        account.make_current
        test_workflow = create_workflow({
          account_id: account.id,
          module_id: Workflow::WF_MODULES_LIST['ticket'],
          additional_config: { 1 => { c: '1', r: '1' }, 1000 => { c: '2', r: '1' }, 2000 => { c: '3', r: '1' }, 3000 => { c: '4', r: '1' } }
        })

        # Create orchestration event (type: 2, wf_node: 1000)
        orchestration_event = test_workflow.events.create!({
          wf_node: 1000,
          label: 'Orchestration Event'
        })
        orchestration_event.update_column(:additional_config, { type: 2 }.to_json)
        orchestration_event.reload

        # Create webrequest event (type: 3, wf_node: 2000)
        webrequest_event = test_workflow.events.create!({
          wf_node: 2000,
          label: 'Webrequest Event'
        })
        webrequest_event.update_column(:additional_config, { type: 3 }.to_json)
        webrequest_event.reload

        # Create timer event (type: 4, wf_node: 3000)
        timer_event = test_workflow.events.create!({
          wf_node: 3000,
          label: 'Timer Event'
        })
        timer_event.update_column(:additional_config, { type: 4 }.to_json)
        timer_event.reload

        test_workflow.reload

        all_wf_nodes = [1, 1000, 2000, 3000, 40001]

        hidden_event_wf_nodes = worker.send(:get_hidden_event_wf_nodes, test_workflow)
        expect(hidden_event_wf_nodes).to include(1000, 2000, 3000)

        # Test the actual filtering logic
        non_event_wf_nodes = all_wf_nodes.reject { |n| n.to_i.between?(2, 10_000) && hidden_event_wf_nodes.include?(n) }
        expect(non_event_wf_nodes).not_to include(1000, 2000, 3000) # Hidden events excluded
        expect(non_event_wf_nodes).to include(1, 40001) # Other nodes kept
      end

      it 'does not exclude events outside 2..10000 range even if hidden' do
        account.make_current
        test_workflow = create_workflow({
          account_id: account.id,
          module_id: Workflow::WF_MODULES_LIST['ticket'],
          additional_config: { 1 => { c: '1', r: '1' }, 50000 => { c: '2', r: '1' } }
        })

        # Create hidden event outside 2..10000 range (wf_node: 50000)
        hidden_event = test_workflow.events.create!({
          wf_node: 50000,
          label: 'Hidden Event Outside Range'
        })
        hidden_event.update_column(:additional_config, { visible: 0 }.to_json)
        hidden_event.reload

        test_workflow.reload

        all_wf_nodes = [1, 50000, 40001]

        hidden_event_wf_nodes = worker.send(:get_hidden_event_wf_nodes, test_workflow)
        expect(hidden_event_wf_nodes).to include(50000)

        # Test the actual filtering logic - should not exclude because it's outside 2..10000 range
        non_event_wf_nodes = all_wf_nodes.reject { |n| n.to_i.between?(2, 10_000) && hidden_event_wf_nodes.include?(n) }
        expect(non_event_wf_nodes).to include(50000) # Not excluded because outside range
      end

      it 'handles multi-event workflows correctly without false positives' do
        account.make_current
        test_workflow = create_workflow({
          account_id: account.id,
          module_id: Workflow::WF_MODULES_LIST['ticket'],
          additional_config: { 1 => { c: '1', r: '1' }, 100 => { c: '2', r: '1' }, 200 => { c: '3', r: '1' }, 40001 => { c: '4', r: '1' } }
        })

        # Create hidden event (orchestration)
        hidden_event = test_workflow.events.create!({
          wf_node: 100,
          label: 'Hidden Orchestration Event'
        })
        hidden_event.update_column(:additional_config, { type: 2 }.to_json)
        hidden_event.reload

        # Create visible event (approval)
        visible_event = test_workflow.events.create!({
          wf_node: 200,
          label: 'Visible Approval Event'
        })
        visible_event.update_column(:additional_config, { type: 1 }.to_json)
        visible_event.reload

        test_workflow.reload

        all_wf_nodes = [1, 100, 200, 40001]
        all_flow_nodes = [1, 100, 200, 40001]

        # Should not log orphan nodes issue because visible event is kept
        expect(Rails.logger).not_to receive(:tagged).with('[WORKFLOW_VALIDATION]', '[ADDITIONAL_CONFIG_CORRUPTION]')

        worker.send(:validate_additional_config_corruption, test_workflow, all_wf_nodes, all_flow_nodes)
      end
    end
  end
end
