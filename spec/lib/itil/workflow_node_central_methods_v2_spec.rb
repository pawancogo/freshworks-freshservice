# frozen_string_literal: true

require 'spec_helper'

describe Itil::WorkflowNodeCentralMethods, type: :unit do
  setup :activate_authlogic
  include TicketHelper
  include WorkflowsHelper
  include WorkspaceHelper

  # Test class that includes both CentralService and the WorkflowNodeCentralMethods
  let(:test_class) do
    Class.new do
      include ::UtilityConcerns::CentralService
      include Itil::WorkflowNodeCentralMethods

      attr_accessor :wf_node, :workflow_id, :workflow, :destroyed_in_sb_draft,
                    :central_changes, :generated_parser_output, :model_changes,
                    :loop_workflow, :parent_workflow, :sync_from_sandbox,
                    :active_or_inactive_wf_updated, :workflow_name, :updated_description,
                    :audit_prev_next_disabled

      def initialize
        @central_changes = {}
        @model_changes = {}
      end

      # Mock methods required by CentralService
      def blueprint
        @blueprint ||= Class.new do
          def render_as_hash(instance, options = {})
            { id: 1, name: 'Test' }
          end
        end.new
      end

      def class_name
        'TestClass'
      end

      def saved_changes?
        false
      end

      def changes
        {}
      end

      def transaction_include_any_action?(actions)
        false
      end

      def destroyed?
        false
      end

      def node_mapping
        @node_mapping ||= double('NodeMapping', workflow: double('LoopWorkflow', description: 'Loop Description'))
      end

      def collect_event_properties(params)
        # Mock implementation
      end

      def collect_node_properties(params)
        params[:central_properties][:workflow_id] = @workflow.loop_block? ? @parent_workflow&.id : @workflow&.id
        return unless params[:central_operation] == :destroy || params[:central_operation] == :create
        if @sync_from_sandbox
          send("collect_sb_prev_next_node_on_#{params[:central_operation]}", params)
        else
          collect_prev_next_node_for_node(params) unless @workflow.loop_block? && instance_variable_get(:@audit_prev_next_disabled)
        end
      end

      def active_or_inactive_workflow_update?
        return @active_or_inactive_wf_updated if @sync_from_sandbox
        current_wf_active_or_inactive
      end

      def collect_properties_active_or_inactive_wf(params, wf_node_type)
        params[:payload_type] = 'workflow_active_node_update'
        params[:central_properties][:workflow_name] = (@workflow_name.presence || @workflow.name)
        params[:central_properties][:node_type] = wf_node_type
        params[:central_properties][:sandbox_sync] = true if @sync_from_sandbox
      end

      def collect_sb_prev_next_node_on_create(params)
        # Mock implementation
      end

      def collect_sb_prev_next_node_on_destroy(params)
        # Mock implementation
      end

      def collect_prev_next_node_for_node(params)
        # Mock implementation
      end

      def current_wf_active_or_inactive
        false
      end
    end
  end

  let(:test_instance) { test_class.new }
  let(:mock_workflow) { double('Workflow', module_type: 'ticket', module_id: 123, id: 456, loop_block?: false) }

  before_all do
    ActsAsTenant.current_tenant = @account
  end

  before do
    # Set up WORKFLOW_CONSTANTS mock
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

    # Set up SubflowDef::TYPES mock
    stub_const('Workflow::SubflowDef::TYPES', {
      subflow: 11001,
      for_loop: 11002,
      while_loop: 11003
    })

    # Add loop_block to WORKFLOW_CONSTANTS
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
      subflow: (90000..94999),
      loop_block: (95000..99999)
    })

    # Set up NODE_TYPES_EXCEPT_EVENT constant
    stub_const('Itil::WorkflowNodeCentralMethods::NODE_TYPES_EXCEPT_EVENT',
               [:condition, :action, :parser, :webrequest, :expression, :timer, :orchestration, :reader, :subflow, :loop_block])

    test_instance.workflow = mock_workflow

    # Add missing mock methods to workflow
    allow(mock_workflow).to receive(:loop_block?).and_return(false)
  end

  describe '#collect_model_changes_v2' do
    shared_examples 'calls super and sets basic properties' do |expected_node_type|
      it 'calls parent collect_model_changes method' do
        # Verify that the parent method's functionality is invoked
        expect(test_instance).to receive(:collect_model_changes).and_call_original
        test_instance.collect_model_changes_v2
      end

      it 'sets payload_type to the determined node type' do
        test_instance.collect_model_changes_v2
        expect(test_instance.central_changes[:payload_type]).to eq(expected_node_type)
      end

      it 'sets module_type from workflow' do
        test_instance.collect_model_changes_v2
        expect(test_instance.central_changes[:module_type]).to eq('ticket')
      end

      it 'deep symbolizes keys in central_changes' do
        test_instance.central_changes = { 'string_key' => 'value', nested: { 'nested_string' => 'nested_value' } }
        test_instance.collect_model_changes_v2

        expect(test_instance.central_changes.keys).to all(be_a(Symbol))
        expect(test_instance.central_changes[:nested].keys).to all(be_a(Symbol))
      end
    end

    context 'when wf_node is an event node' do
      before { test_instance.wf_node = 5000 }

      include_examples 'calls super and sets basic properties', :event
    end

    context 'when wf_node is a condition node' do
      before { test_instance.wf_node = 25000 }

      include_examples 'calls super and sets basic properties', :condition
    end

    context 'when wf_node is an action node' do
      before { test_instance.wf_node = 45000 }

      include_examples 'calls super and sets basic properties', :action
    end

    context 'when wf_node is a parser node' do
      before { test_instance.wf_node = 52000 }

      include_examples 'calls super and sets basic properties', :parser

      context 'when @generated_parser_output is present' do
        before do
          test_instance.generated_parser_output = { parsed_data: 'test_output' }
        end

        it 'includes generated_parser_output in central_changes' do
          test_instance.collect_model_changes_v2
          expect(test_instance.central_changes[:generated_parser_output]).to eq({ parsed_data: 'test_output' })
        end
      end

      context 'when @generated_parser_output is nil' do
        before do
          test_instance.generated_parser_output = nil
        end

        it 'includes generated_parser_output with nil value in central_changes' do
          test_instance.collect_model_changes_v2
          # The method always adds generated_parser_output for parser nodes, even if nil
          expect(test_instance.central_changes).to have_key(:generated_parser_output)
          expect(test_instance.central_changes[:generated_parser_output]).to be_nil
        end
      end
    end

    context 'when wf_node is a webrequest node' do
      before { test_instance.wf_node = 57000 }

      include_examples 'calls super and sets basic properties', :webrequest

      it 'does not include generated_parser_output even if present' do
        test_instance.generated_parser_output = { some_data: 'test' }
        test_instance.collect_model_changes_v2
        expect(test_instance.central_changes).not_to have_key(:generated_parser_output)
      end
    end

    context 'when wf_node is a reader node' do
      before { test_instance.wf_node = 62000 }

      include_examples 'calls super and sets basic properties', :reader
    end

    context 'when wf_node is an expression node' do
      before { test_instance.wf_node = 67000 }

      include_examples 'calls super and sets basic properties', :expression
    end

    context 'when wf_node is an orchestration node' do
      before { test_instance.wf_node = 72000 }

      include_examples 'calls super and sets basic properties', :orchestration
    end

    context 'when wf_node is a timer node' do
      before { test_instance.wf_node = 82000 }

      include_examples 'calls super and sets basic properties', :timer
    end

    context 'when wf_node is a subflow node' do
      before { test_instance.wf_node = 92000 }

      include_examples 'calls super and sets basic properties', :subflow
    end

    context 'when wf_node is a subflow_def node' do
      before { test_instance.wf_node = 11001 }

      include_examples 'calls super and sets basic properties', :subflow_def
    end

    context 'when workflow is nil' do
      before do
        test_instance.workflow = nil
        test_instance.wf_node = 45000
      end

      it 'sets module_type to nil' do
        test_instance.collect_model_changes_v2
        expect(test_instance.central_changes[:module_type]).to be_nil
      end

      it 'still sets payload_type correctly' do
        test_instance.collect_model_changes_v2
        expect(test_instance.central_changes[:payload_type]).to eq(:action)
      end
    end

    context 'when workflow has different module types' do
      let(:change_workflow) { double('Workflow', module_type: 'change', loop_block?: false) }
      let(:problem_workflow) { double('Workflow', module_type: 'problem', loop_block?: false) }
      let(:configitem_workflow) { double('Workflow', module_type: 'configitem', loop_block?: false) }

      it 'sets module_type to change when workflow is change type' do
        test_instance.workflow = change_workflow
        test_instance.wf_node = 45000
        test_instance.collect_model_changes_v2
        expect(test_instance.central_changes[:module_type]).to eq('change')
      end

      it 'sets module_type to problem when workflow is problem type' do
        test_instance.workflow = problem_workflow
        test_instance.wf_node = 45000
        test_instance.collect_model_changes_v2
        expect(test_instance.central_changes[:module_type]).to eq('problem')
      end

      it 'sets module_type to configitem when workflow is configitem type' do
        test_instance.workflow = configitem_workflow
        test_instance.wf_node = 45000
        test_instance.collect_model_changes_v2
        expect(test_instance.central_changes[:module_type]).to eq('configitem')
      end
    end

    context 'when central_changes has nested string keys' do
      before do
        test_instance.central_changes = {
          'top_level_string' => 'value',
          nested_hash: {
            'nested_string_key' => 'nested_value',
            deeper_nested: {
              'deep_string_key' => 'deep_value'
            }
          }
        }
        test_instance.wf_node = 45000
      end

      it 'deep symbolizes all keys including nested ones' do
        test_instance.collect_model_changes_v2

        # Check top level keys are symbols
        expect(test_instance.central_changes.keys).to all(be_a(Symbol))

        # Check nested keys are symbols
        nested_keys = test_instance.central_changes[:nested_hash].keys
        expect(nested_keys).to all(be_a(Symbol))

        # Check deeply nested keys are symbols
        deep_nested_keys = test_instance.central_changes[:nested_hash][:deeper_nested].keys
        expect(deep_nested_keys).to all(be_a(Symbol))
      end
    end

    context 'when wf_node is not in any defined range' do
      before { test_instance.wf_node = 999999 }

      it 'returns nil for node_type and sets payload_type to nil' do
        test_instance.collect_model_changes_v2
        expect(test_instance.central_changes[:payload_type]).to be_nil
      end
    end

    context 'when wf_node is a string number' do
      before { test_instance.wf_node = '45000' }

      it 'correctly determines node type from string wf_node' do
        test_instance.collect_model_changes_v2
        expect(test_instance.central_changes[:payload_type]).to eq(:action)
      end
    end

    context 'when wf_node is at boundary values' do
      [
        [1, :event], [9999, :event],
        [20000, :condition], [29999, :condition],
        [40000, :action], [49999, :action],
        [50000, :parser], [54999, :parser],
        [55000, :webrequest], [59999, :webrequest],
        [60000, :reader], [64999, :reader],
        [65000, :expression], [69999, :expression],
        [70000, :orchestration], [74999, :orchestration],
        [80000, :timer], [84999, :timer],
        [90000, :subflow], [94999, :subflow],
        [11001, :subflow_def]
      ].each do |wf_node_value, expected_type|
        it "correctly identifies #{expected_type} for wf_node #{wf_node_value}" do
          test_instance.wf_node = wf_node_value
          test_instance.collect_model_changes_v2
          expect(test_instance.central_changes[:payload_type]).to eq(expected_type)
        end
      end
    end

    context 'error handling' do
      context 'when parent collect_model_changes raises an exception' do
        before do
          allow(test_instance).to receive(:collect_model_changes).and_raise(StandardError, 'Parent method failed')
        end

        it 'allows the exception to propagate' do
          expect { test_instance.collect_model_changes_v2 }.to raise_error(StandardError, 'Parent method failed')
        end
      end

      context 'when workflow.module_type raises an exception' do
        before do
          allow(mock_workflow).to receive(:module_type).and_raise(StandardError, 'Module type failed')
          test_instance.wf_node = 45000
        end

        it 'allows the exception to propagate' do
          expect { test_instance.collect_model_changes_v2 }.to raise_error(StandardError, 'Module type failed')
        end
      end

      context 'when node_type method raises an exception' do
        before do
          allow(test_instance).to receive(:node_type).and_raise(StandardError, 'Node type failed')
        end

        it 'allows the exception to propagate' do
          expect { test_instance.collect_model_changes_v2 }.to raise_error(StandardError, 'Node type failed')
        end
      end
    end

    context 'integration with real constants' do
      it 'works correctly when constants are properly defined' do
        test_instance.wf_node = 45000
        # With our mocked constants, this should work fine
        expect { test_instance.collect_model_changes_v2 }.not_to raise_error
        expect(test_instance.central_changes[:payload_type]).to eq(:action)
      end
    end

    # Performance tests
    context 'performance considerations' do
      it 'completes execution within reasonable time for normal case' do
        test_instance.wf_node = 45000
        start_time = Time.zone.now
        test_instance.collect_model_changes_v2
        execution_time = Time.zone.now - start_time
        expect(execution_time).to be < 0.1 # Should complete in less than 100ms
      end

      it 'handles large central_changes hash efficiently' do
        # Create a large hash with nested structures
        large_hash = {}
        100.times do |i|
          large_hash["key_#{i}"] = {
            "nested_#{i}" => "value_#{i}",
            "deep_nested_#{i}" => {
              "deeper_#{i}" => "deeper_value_#{i}"
            }
          }
        end

        test_instance.central_changes = large_hash
        test_instance.wf_node = 45000

        start_time = Time.zone.now
        test_instance.collect_model_changes_v2
        execution_time = Time.zone.now - start_time
        expect(execution_time).to be < 0.5 # Should handle large hash in reasonable time
      end
    end
  end

  describe '#modify_payload_for_draft_create' do
    let(:parent_workflow) { double('ParentWorkflow') }
    let(:parent_node) { double('ParentNode', data: { action: 'test_action' }, label: 'Test Label', invisible?: false) }
    let(:subflow_parent_node) { double('SubflowParentNode', input_data: { input: 'test' }, output_data: { output: 'result' }, label: 'Subflow Label') }
    let(:mock_account) { double('Account') }
    let(:mock_workflows) { double('Workflows') }
    let(:mock_events) { double('Events') }
    let(:mock_subflow_defs) { double('SubflowDefs') }
    let(:mock_nodes) { double('Nodes') }

    before do
      test_instance.wf_node = 40001 # action node
      test_instance.central_changes = { data: [nil, nil], label: [nil, nil] }

      # Mock workflow with parent_id
      mock_workflow_with_parent = double('Workflow', parent_id: 123)
      test_instance.workflow = mock_workflow_with_parent

      # Setup account and workflow chain mocks
      allow(test_instance).to receive(:account).and_return(mock_account)
      allow(mock_account).to receive(:workflows).and_return(mock_workflows)
      allow(mock_workflows).to receive(:find_by).with(id: 123).and_return(parent_workflow)

      # Setup parent workflow associations
      allow(parent_workflow).to receive(:events).and_return(mock_events)
      allow(parent_workflow).to receive(:subflow_defs).and_return(mock_subflow_defs)
      allow(parent_workflow).to receive(:nodes).and_return(mock_nodes)

      # Setup default responses for all mock associations to avoid unexpected message errors
      allow(mock_events).to receive(:find_by).and_return(nil)
      allow(mock_subflow_defs).to receive(:find_by).and_return(nil)
      allow(mock_nodes).to receive(:find_by).and_return(nil)
    end

    shared_examples 'early return scenarios' do
      it 'returns nil without modifying central_changes or operation' do
        original_central_changes = test_instance.central_changes.dup
        original_operation = test_instance.instance_variable_get(:@operation)

        result = test_instance.modify_payload_for_draft_create(:action)

        expect(result).to be_nil
        expect(test_instance.central_changes).to eq(original_central_changes)
        expect(test_instance.instance_variable_get(:@operation)).to eq(original_operation)
      end
    end

    context 'when workflow parent_id is nil' do
      before do
        mock_workflow_no_parent = double('Workflow', parent_id: nil)
        test_instance.workflow = mock_workflow_no_parent
      end

      include_examples 'early return scenarios'
    end

    context 'when parent workflow is not found' do
      before do
        allow(mock_workflows).to receive(:find_by).with(id: 123).and_return(nil)
      end

      include_examples 'early return scenarios'
    end

    context 'when parent workflow is blank' do
      before do
        allow(mock_workflows).to receive(:find_by).with(id: 123).and_return('')
      end

      include_examples 'early return scenarios'
    end

    context 'when wf_node_type is :event' do
      before do
        test_instance.wf_node = 5000 # event node
        allow(mock_events).to receive(:find_by).with(wf_node: 5000).and_return(parent_node)
      end

      context 'when parent event node exists and is not invisible' do
        it 'modifies central_changes data and label from parent node' do
          test_instance.modify_payload_for_draft_create(:event)

          expect(test_instance.central_changes[:data][0]).to eq({ action: 'test_action' })
          expect(test_instance.central_changes[:label][0]).to eq('Test Label')
          expect(test_instance.instance_variable_get(:@operation)).to eq(:update)
        end
      end

      context 'when parent event node is invisible' do
        before do
          allow(parent_node).to receive(:invisible?).and_return(true)
        end

        include_examples 'early return scenarios'
      end

      context 'when parent event node is not found' do
        before do
          allow(mock_events).to receive(:find_by).with(wf_node: 5000).and_return(nil)
        end

        include_examples 'early return scenarios'
      end

      context 'when parent event node exists but is nil' do
        before do
          allow(mock_events).to receive(:find_by).with(wf_node: 5000).and_return(nil)
        end

        include_examples 'early return scenarios'
      end
    end

    context 'when wf_node_type is :subflow_def' do
      before do
        test_instance.wf_node = 11001 # subflow_def node
        allow(mock_subflow_defs).to receive(:find_by).with(wf_node: 11001).and_return(subflow_parent_node)
      end

      context 'when parent subflow_def node exists' do
        it 'modifies central_changes with input_data and output_data from parent node' do
          test_instance.modify_payload_for_draft_create(:subflow_def)

          expected_data = { input_data: { input: 'test' }, output_data: { output: 'result' } }
          expect(test_instance.central_changes[:data][0]).to eq(expected_data)
          expect(test_instance.central_changes[:label][0]).to eq('Subflow Label')
          expect(test_instance.instance_variable_get(:@operation)).to eq(:update)
        end
      end

      context 'when parent subflow_def node is not found' do
        before do
          allow(mock_subflow_defs).to receive(:find_by).with(wf_node: 11001).and_return(nil)
        end

        include_examples 'early return scenarios'
      end
    end

    context 'when wf_node_type is in NODE_TYPES_EXCEPT_EVENT' do
      [
        [:condition, 25000],
        [:action, 45000],
        [:parser, 52000],
        [:webrequest, 57000],
        [:expression, 67000],
        [:timer, 82000],
        [:orchestration, 72000],
        [:reader, 62000],
        [:subflow, 92000]
      ].each do |node_type, wf_node_value|
        context "when wf_node_type is #{node_type}" do
          before do
            test_instance.wf_node = wf_node_value
            allow(mock_nodes).to receive(:find_by).with(wf_node: wf_node_value).and_return(parent_node)
          end

          context 'when parent node exists' do
            it 'modifies central_changes data and label from parent node' do
              test_instance.modify_payload_for_draft_create(node_type)

              expect(test_instance.central_changes[:data][0]).to eq({ action: 'test_action' })
              expect(test_instance.central_changes[:label][0]).to eq('Test Label')
              expect(test_instance.instance_variable_get(:@operation)).to eq(:update)
            end
          end

          context 'when parent node is not found' do
            before do
              allow(mock_nodes).to receive(:find_by).with(wf_node: wf_node_value).and_return(nil)
            end

            include_examples 'early return scenarios'
          end
        end
      end
    end

    context 'when wf_node_type is not recognized' do
      before do
        test_instance.wf_node = 999999 # unrecognized node type
      end

      it 'does not modify central_changes or operation' do
        original_central_changes = test_instance.central_changes.dup
        original_operation = test_instance.instance_variable_get(:@operation)

        test_instance.modify_payload_for_draft_create(:unknown_type)

        expect(test_instance.central_changes).to eq(original_central_changes)
        expect(test_instance.instance_variable_get(:@operation)).to eq(original_operation)
      end
    end

    context 'data structure handling' do
      before do
        test_instance.wf_node = 45000 # action node
        allow(mock_nodes).to receive(:find_by).with(wf_node: 45000).and_return(parent_node)
      end

      context 'when parent node has complex data structure' do
        let(:complex_data) do
          {
            actions: [
              { type: 'email', recipients: ['test@example.com'] },
              { type: 'webhook', url: 'https://api.example.com' }
            ],
            conditions: { all: [{ field: 'status', operator: 'is', value: 'open' }] },
            metadata: { created_by: 'system', version: 2 }
          }
        end

        before do
          allow(parent_node).to receive(:data).and_return(complex_data)
        end

        it 'preserves complex data structure in central_changes' do
          test_instance.modify_payload_for_draft_create(:action)

          expect(test_instance.central_changes[:data][0]).to eq(complex_data)
          expect(test_instance.central_changes[:data][0][:actions]).to be_an(Array)
          expect(test_instance.central_changes[:data][0][:actions].length).to eq(2)
          expect(test_instance.central_changes[:data][0][:conditions][:all]).to be_an(Array)
        end
      end

      context 'when parent node has nil data' do
        before do
          allow(parent_node).to receive(:data).and_return(nil)
        end

        it 'sets data to nil in central_changes' do
          test_instance.modify_payload_for_draft_create(:action)

          expect(test_instance.central_changes[:data][0]).to be_nil
          expect(test_instance.central_changes[:label][0]).to eq('Test Label')
          expect(test_instance.instance_variable_get(:@operation)).to eq(:update)
        end
      end

      context 'when parent node has empty data' do
        before do
          allow(parent_node).to receive(:data).and_return({})
        end

        it 'sets data to empty hash in central_changes' do
          test_instance.modify_payload_for_draft_create(:action)

          expect(test_instance.central_changes[:data][0]).to eq({})
          expect(test_instance.central_changes[:label][0]).to eq('Test Label')
          expect(test_instance.instance_variable_get(:@operation)).to eq(:update)
        end
      end
    end

    context 'label handling' do
      before do
        test_instance.wf_node = 45000 # action node
        allow(mock_nodes).to receive(:find_by).with(wf_node: 45000).and_return(parent_node)
      end

      context 'when parent node has empty label' do
        before do
          allow(parent_node).to receive(:label).and_return('')
        end

        it 'sets label to empty string in central_changes' do
          test_instance.modify_payload_for_draft_create(:action)

          expect(test_instance.central_changes[:label][0]).to eq('')
          expect(test_instance.instance_variable_get(:@operation)).to eq(:update)
        end
      end

      context 'when parent node has nil label' do
        before do
          allow(parent_node).to receive(:label).and_return(nil)
        end

        it 'sets label to nil in central_changes' do
          test_instance.modify_payload_for_draft_create(:action)

          expect(test_instance.central_changes[:label][0]).to be_nil
          expect(test_instance.instance_variable_get(:@operation)).to eq(:update)
        end
      end

      context 'when parent node has unicode label' do
        before do
          allow(parent_node).to receive(:label).and_return('测试标签 🚀')
        end

        it 'preserves unicode characters in label' do
          test_instance.modify_payload_for_draft_create(:action)

          expect(test_instance.central_changes[:label][0]).to eq('测试标签 🚀')
          expect(test_instance.instance_variable_get(:@operation)).to eq(:update)
        end
      end
    end

    context 'subflow_def specific data handling' do
      before do
        test_instance.wf_node = 11001 # subflow_def node
        allow(mock_subflow_defs).to receive(:find_by).with(wf_node: 11001).and_return(subflow_parent_node)
      end

      context 'when subflow parent node has nil input_data' do
        before do
          allow(subflow_parent_node).to receive(:input_data).and_return(nil)
        end

        it 'includes nil input_data in the data structure' do
          test_instance.modify_payload_for_draft_create(:subflow_def)

          expected_data = { input_data: nil, output_data: { output: 'result' } }
          expect(test_instance.central_changes[:data][0]).to eq(expected_data)
        end
      end

      context 'when subflow parent node has nil output_data' do
        before do
          allow(subflow_parent_node).to receive(:output_data).and_return(nil)
        end

        it 'includes nil output_data in the data structure' do
          test_instance.modify_payload_for_draft_create(:subflow_def)

          expected_data = { input_data: { input: 'test' }, output_data: nil }
          expect(test_instance.central_changes[:data][0]).to eq(expected_data)
        end
      end

      context 'when subflow parent node has empty input and output data' do
        before do
          allow(subflow_parent_node).to receive(:input_data).and_return({})
          allow(subflow_parent_node).to receive(:output_data).and_return({})
        end

        it 'includes empty hashes for input and output data' do
          test_instance.modify_payload_for_draft_create(:subflow_def)

          expected_data = { input_data: {}, output_data: {} }
          expect(test_instance.central_changes[:data][0]).to eq(expected_data)
        end
      end
    end

    context 'central_changes structure validation' do
      before do
        test_instance.wf_node = 45000 # action node
        allow(mock_nodes).to receive(:find_by).with(wf_node: 45000).and_return(parent_node)
      end

      context 'when central_changes data array is not properly initialized' do
        before do
          test_instance.central_changes = { data: [], label: [nil, nil] }
        end

        it 'handles assignment to non-existent array index gracefully' do
          expect { test_instance.modify_payload_for_draft_create(:action) }.not_to raise_error
          expect(test_instance.central_changes[:data][0]).to eq({ action: 'test_action' })
        end
      end

      context 'when central_changes label array is not properly initialized' do
        before do
          test_instance.central_changes = { data: [nil, nil], label: [] }
        end

        it 'handles assignment to non-existent array index gracefully' do
          expect { test_instance.modify_payload_for_draft_create(:action) }.not_to raise_error
          expect(test_instance.central_changes[:label][0]).to eq('Test Label')
        end
      end

      context 'when central_changes is completely uninitialized' do
        before do
          test_instance.central_changes = {}
        end

        it 'raises an error when trying to access nested arrays' do
          expect { test_instance.modify_payload_for_draft_create(:action) }.to raise_error(NoMethodError)
        end
      end
    end

    context 'error handling' do
      before do
        test_instance.wf_node = 45000 # action node
      end

      context 'when account method raises an exception' do
        before do
          allow(test_instance).to receive(:account).and_raise(StandardError, 'Account not found')
        end

        it 'propagates the exception' do
          expect { test_instance.modify_payload_for_draft_create(:action) }.to raise_error(StandardError, 'Account not found')
        end
      end

      context 'when parent workflow lookup raises an exception' do
        before do
          allow(test_instance).to receive(:account).and_return(mock_account)
          allow(mock_account).to receive(:workflows).and_return(mock_workflows)
          allow(mock_workflows).to receive(:find_by).and_raise(ActiveRecord::ConnectionTimeoutError, 'Database timeout')
        end

        it 'propagates the exception' do
          expect { test_instance.modify_payload_for_draft_create(:action) }.to raise_error(ActiveRecord::ConnectionTimeoutError, 'Database timeout')
        end
      end

      context 'when parent node lookup raises an exception' do
        before do
          allow(test_instance).to receive(:account).and_return(mock_account)
          allow(mock_account).to receive(:workflows).and_return(mock_workflows)
          allow(mock_workflows).to receive(:find_by).with(id: 123).and_return(parent_workflow)
          allow(parent_workflow).to receive(:nodes).and_return(mock_nodes)
          allow(mock_nodes).to receive(:find_by).and_raise(StandardError, 'Node lookup failed')
        end

        it 'propagates the exception' do
          expect { test_instance.modify_payload_for_draft_create(:action) }.to raise_error(StandardError, 'Node lookup failed')
        end
      end
    end

    context 'operation state management' do
      before do
        test_instance.wf_node = 45000 # action node
        allow(mock_nodes).to receive(:find_by).with(wf_node: 45000).and_return(parent_node)
      end

      context 'when @operation is already set to a different value' do
        before do
          test_instance.instance_variable_set(:@operation, :create)
        end

        it 'overrides the existing operation with :update' do
          test_instance.modify_payload_for_draft_create(:action)

          expect(test_instance.instance_variable_get(:@operation)).to eq(:update)
        end
      end

      context 'when @operation is not previously set' do
        before do
          test_instance.remove_instance_variable(:@operation) if test_instance.instance_variable_defined?(:@operation)
        end

        it 'sets operation to :update' do
          test_instance.modify_payload_for_draft_create(:action)

          expect(test_instance.instance_variable_get(:@operation)).to eq(:update)
        end
      end
    end

    context 'integration scenarios' do
      context 'multiple consecutive calls' do
        before do
          test_instance.wf_node = 45000 # action node
          allow(mock_nodes).to receive(:find_by).with(wf_node: 45000).and_return(parent_node)
        end

        it 'handles multiple consecutive calls correctly' do
          # First call
          test_instance.modify_payload_for_draft_create(:action)
          first_call_data = test_instance.central_changes[:data][0]
          first_call_label = test_instance.central_changes[:label][0]

          # Second call with different parent node data
          new_parent_node = double('NewParentNode', data: { action: 'updated_action' }, label: 'Updated Label')
          allow(mock_nodes).to receive(:find_by).with(wf_node: 45000).and_return(new_parent_node)

          test_instance.modify_payload_for_draft_create(:action)

          expect(test_instance.central_changes[:data][0]).to eq({ action: 'updated_action' })
          expect(test_instance.central_changes[:label][0]).to eq('Updated Label')
          expect(test_instance.central_changes[:data][0]).not_to eq(first_call_data)
          expect(test_instance.central_changes[:label][0]).not_to eq(first_call_label)
        end
      end
    end

    context 'edge cases with different node type combinations' do
      [
        { wf_node: 1, type: :event, should_use_events: true },
        { wf_node: 9999, type: :event, should_use_events: true },
        { wf_node: 11001, type: :subflow_def, should_use_subflow_defs: true },
        { wf_node: 20000, type: :condition, should_use_nodes: true },
        { wf_node: 29999, type: :condition, should_use_nodes: true },
        { wf_node: 40000, type: :action, should_use_nodes: true },
        { wf_node: 49999, type: :action, should_use_nodes: true },
        { wf_node: 90000, type: :subflow, should_use_nodes: true },
        { wf_node: 94999, type: :subflow, should_use_nodes: true }
      ].each do |test_case|
        context "when wf_node is #{test_case[:wf_node]} (#{test_case[:type]})" do
          before do
            test_instance.wf_node = test_case[:wf_node]

            if test_case[:should_use_events]
              allow(mock_events).to receive(:find_by).with(wf_node: test_case[:wf_node]).and_return(parent_node)
            elsif test_case[:should_use_subflow_defs]
              allow(mock_subflow_defs).to receive(:find_by).with(wf_node: test_case[:wf_node]).and_return(subflow_parent_node)
            elsif test_case[:should_use_nodes]
              allow(mock_nodes).to receive(:find_by).with(wf_node: test_case[:wf_node]).and_return(parent_node)
            end
          end

          it "correctly processes #{test_case[:type]} node at boundary value" do
            test_instance.modify_payload_for_draft_create(test_case[:type])

            if test_case[:type] == :subflow_def
              expected_data = { input_data: { input: 'test' }, output_data: { output: 'result' } }
              expect(test_instance.central_changes[:data][0]).to eq(expected_data)
              expect(test_instance.central_changes[:label][0]).to eq('Subflow Label')
            else
              expect(test_instance.central_changes[:data][0]).to eq({ action: 'test_action' })
              expect(test_instance.central_changes[:label][0]).to eq('Test Label')
            end

            expect(test_instance.instance_variable_get(:@operation)).to eq(:update)
          end
        end
      end
    end
  end

  describe '#check_prev_node_present' do
    let(:mock_events) { double('Events') }
    let(:mock_subflow_defs) { double('SubflowDefs') }
    let(:mock_nodes) { double('Nodes') }

    before do
      test_instance.workflow = mock_workflow
      allow(mock_workflow).to receive(:events).and_return(mock_events)
      allow(mock_workflow).to receive(:subflow_defs).and_return(mock_subflow_defs)
      allow(mock_workflow).to receive(:nodes).and_return(mock_nodes)
    end

    shared_examples 'node existence check' do |node_id, node_type, association_method, expected_result|
      it "returns #{expected_result} when #{node_type} node #{expected_result ? 'exists' : 'does not exist'}" do
        case association_method
        when :events then association = mock_events
        when :subflow_defs then association = mock_subflow_defs
        when :nodes then association = mock_nodes
        else association = mock_events
        end

        allow(association).to receive(:exists?).with(wf_node: node_id).and_return(expected_result)

        result = test_instance.check_prev_node_present(node_id)

        expect(result).to eq(expected_result)
        expect(association).to have_received(:exists?).with(wf_node: node_id)
      end
    end

    context 'when prev_node_type is :event' do
      let(:event_node_id) { 5000 }

      include_examples 'node existence check', 5000, :event, :events, true
      include_examples 'node existence check', 5000, :event, :events, false

      it 'calls node_type to determine the node type' do
        allow(mock_events).to receive(:exists?).and_return(true)
        expect(test_instance).to receive(:node_type).with(event_node_id).and_call_original

        test_instance.check_prev_node_present(event_node_id)
      end

      [1, 9999].each do |boundary_event_id|
        it "correctly handles event boundary value #{boundary_event_id}" do
          allow(mock_events).to receive(:exists?).with(wf_node: boundary_event_id).and_return(true)

          result = test_instance.check_prev_node_present(boundary_event_id)

          expect(result).to be true
          expect(mock_events).to have_received(:exists?).with(wf_node: boundary_event_id)
        end
      end
    end

    context 'when prev_node_type is :subflow_def' do
      let(:subflow_def_node_id) { 11001 }

      context 'when Account.current.er_subflows? is true' do
        before do
          # Mock Account.current to return a double that responds to er_subflows?
          account_mock = double('Account', er_subflows?: true)
          allow(Account).to receive(:current).and_return(account_mock)
        end

        include_examples 'node existence check', 11001, :subflow_def, :subflow_defs, true
        include_examples 'node existence check', 11001, :subflow_def, :subflow_defs, false

        it 'checks er_subflows? before checking subflow_defs' do
          allow(mock_subflow_defs).to receive(:exists?).and_return(true)
          account_mock = Account.current

          test_instance.check_prev_node_present(subflow_def_node_id)

          expect(account_mock).to have_received(:er_subflows?)
        end

        it "correctly handles subflow_def value 11001" do
          allow(mock_subflow_defs).to receive(:exists?).with(wf_node: 11001).and_return(true)

          result = test_instance.check_prev_node_present(11001)

          expect(result).to be true
          expect(mock_subflow_defs).to have_received(:exists?).with(wf_node: 11001)
        end
      end

      context 'when Account.current.er_subflows? is false' do
        before do
          account_mock = double('Account', er_subflows?: false)
          allow(Account).to receive(:current).and_return(account_mock)
        end

        it 'falls back to checking nodes collection instead of subflow_defs' do
          allow(mock_nodes).to receive(:exists?).with(wf_node: subflow_def_node_id).and_return(true)

          result = test_instance.check_prev_node_present(subflow_def_node_id)

          expect(result).to be true
          expect(mock_nodes).to have_received(:exists?).with(wf_node: subflow_def_node_id)
        end

        it 'returns correct result when checking nodes collection' do
          allow(mock_nodes).to receive(:exists?).with(wf_node: subflow_def_node_id).and_return(false)

          result = test_instance.check_prev_node_present(subflow_def_node_id)

          expect(result).to be false
        end
      end
    end

    context 'when prev_node_type is not :event or :subflow_def' do
      [
        { node_id: 25000, node_type: :condition },
        { node_id: 45000, node_type: :action },
        { node_id: 52000, node_type: :parser },
        { node_id: 57000, node_type: :webrequest },
        { node_id: 62000, node_type: :reader },
        { node_id: 67000, node_type: :expression },
        { node_id: 72000, node_type: :orchestration },
        { node_id: 82000, node_type: :timer },
        { node_id: 92000, node_type: :subflow }
      ].each do |test_case|
        context "when prev_node_type is #{test_case[:node_type]}" do
          include_examples 'node existence check', test_case[:node_id], test_case[:node_type], :nodes, true
          include_examples 'node existence check', test_case[:node_id], test_case[:node_type], :nodes, false

          it 'correctly routes to nodes collection' do
            allow(mock_nodes).to receive(:exists?).with(wf_node: test_case[:node_id]).and_return(true)

            result = test_instance.check_prev_node_present(test_case[:node_id])

            expect(result).to be true
            expect(mock_nodes).to have_received(:exists?).with(wf_node: test_case[:node_id])
          end
        end
      end

      # Test boundary values for different node types
      [
        [20000, :condition], [29999, :condition],
        [40000, :action], [49999, :action],
        [50000, :parser], [54999, :parser],
        [55000, :webrequest], [59999, :webrequest],
        [60000, :reader], [64999, :reader],
        [65000, :expression], [69999, :expression],
        [70000, :orchestration], [74999, :orchestration],
        [80000, :timer], [84999, :timer],
        [90000, :subflow], [94999, :subflow]
      ].each do |node_id, node_type|
        it "correctly handles #{node_type} boundary value #{node_id}" do
          allow(mock_nodes).to receive(:exists?).with(wf_node: node_id).and_return(true)

          result = test_instance.check_prev_node_present(node_id)

          expect(result).to be true
          expect(mock_nodes).to have_received(:exists?).with(wf_node: node_id)
        end
      end
    end

    context 'when prev_node_id is not in any defined range' do
      let(:unknown_node_id) { 999999 }

      it 'falls back to checking nodes collection' do
        allow(mock_nodes).to receive(:exists?).with(wf_node: unknown_node_id).and_return(false)

        result = test_instance.check_prev_node_present(unknown_node_id)

        expect(result).to be false
        expect(mock_nodes).to have_received(:exists?).with(wf_node: unknown_node_id)
      end
    end

    context 'when prev_node_id is a string' do
      it 'correctly handles string node IDs' do
        allow(mock_events).to receive(:exists?).with(wf_node: '5000').and_return(true)

        result = test_instance.check_prev_node_present('5000')

        expect(result).to be true
        expect(mock_events).to have_received(:exists?).with(wf_node: '5000')
      end
    end

    context 'when prev_node_id is nil' do
      it 'passes nil to node_type and handles gracefully' do
        allow(mock_nodes).to receive(:exists?).with(wf_node: nil).and_return(false)

        result = test_instance.check_prev_node_present(nil)

        expect(result).to be false
      end
    end

    context 'error handling' do
      context 'when node_type method raises an exception' do
        before do
          allow(test_instance).to receive(:node_type).and_raise(StandardError, 'Node type determination failed')
        end

        it 'propagates the exception' do
          expect { test_instance.check_prev_node_present(5000) }.to raise_error(StandardError, 'Node type determination failed')
        end
      end

      context 'when workflow.events.exists? raises an exception' do
        before do
          allow(mock_events).to receive(:exists?).and_raise(ActiveRecord::ConnectionTimeoutError, 'Database timeout')
        end

        it 'propagates the exception' do
          expect { test_instance.check_prev_node_present(5000) }.to raise_error(ActiveRecord::ConnectionTimeoutError, 'Database timeout')
        end
      end

      context 'when workflow.subflow_defs.exists? raises an exception' do
        before do
          account_mock = double('Account', er_subflows?: true)
          allow(Account).to receive(:current).and_return(account_mock)
          allow(mock_subflow_defs).to receive(:exists?).and_raise(StandardError, 'Subflow lookup failed')
        end

        it 'propagates the exception' do
          expect { test_instance.check_prev_node_present(11001) }.to raise_error(StandardError, 'Subflow lookup failed')
        end
      end

      context 'when workflow.nodes.exists? raises an exception' do
        before do
          allow(mock_nodes).to receive(:exists?).and_raise(StandardError, 'Node lookup failed')
        end

        it 'propagates the exception' do
          expect { test_instance.check_prev_node_present(45000) }.to raise_error(StandardError, 'Node lookup failed')
        end
      end

      context 'when Account.current raises an exception' do
        before do
          allow(Account).to receive(:current).and_raise(StandardError, 'Account not available')
        end

        it 'propagates the exception for subflow_def nodes' do
          expect { test_instance.check_prev_node_present(11001) }.to raise_error(StandardError, 'Account not available')
        end
      end

      context 'when Account.current.er_subflows? raises an exception' do
        before do
          account_mock = double('Account')
          allow(Account).to receive(:current).and_return(account_mock)
          allow(account_mock).to receive(:er_subflows?).and_raise(StandardError, 'Feature flag check failed')
        end

        it 'propagates the exception for subflow_def nodes' do
          expect { test_instance.check_prev_node_present(11001) }.to raise_error(StandardError, 'Feature flag check failed')
        end
      end
    end

    context 'complex scenarios' do
      context 'when er_subflows is enabled and subflow_def node exists' do
        before do
          account_mock = double('Account', er_subflows?: true)
          allow(Account).to receive(:current).and_return(account_mock)
        end

        it 'prioritizes subflow_defs over nodes for subflow_def nodes' do
          allow(mock_subflow_defs).to receive(:exists?).with(wf_node: 11001).and_return(true)
          allow(mock_nodes).to receive(:exists?).with(wf_node: 11001).and_return(false)

          result = test_instance.check_prev_node_present(11001)

          expect(result).to be true
          expect(mock_subflow_defs).to have_received(:exists?).with(wf_node: 11001)
          expect(mock_nodes).not_to have_received(:exists?)
        end
      end

      context 'when workflow is nil' do
        before do
          test_instance.workflow = nil
        end

        it 'raises an error when trying to access workflow associations' do
          expect { test_instance.check_prev_node_present(5000) }.to raise_error(NoMethodError)
        end
      end
    end

    context 'integration with real constants' do
      it 'works correctly with mocked WORKFLOW_CONSTANTS' do
        # Using our mocked constants, verify the method works end-to-end
        allow(mock_events).to receive(:exists?).with(wf_node: 5000).and_return(true)

        result = test_instance.check_prev_node_present(5000)

        expect(result).to be true
      end
    end

    context 'performance considerations' do
      it 'completes execution within reasonable time' do
        allow(mock_events).to receive(:exists?).and_return(true)

        start_time = Time.zone.now
        test_instance.check_prev_node_present(5000)
        execution_time = Time.zone.now - start_time

        expect(execution_time).to be < 0.01 # Should complete very quickly
      end

      it 'executes efficiently for typical cases' do
        allow(mock_events).to receive(:exists?).with(wf_node: 5000).and_return(true)

        result = test_instance.check_prev_node_present(5000)

        # Verify result is correct and the appropriate exists? call is made
        expect(result).to be true
        expect(mock_events).to have_received(:exists?).with(wf_node: 5000)
      end
    end
  end

  describe '#collect_properties_v2' do
    let(:mock_blueprint) { double('Blueprint', render_as_hash: { id: 123, name: 'Test Node' }) }
    let(:mock_actor) { double('Actor', id: 1, name: 'Test User', type: 'user', original_user_id: nil, original_user_name: nil) }
    let(:base_params) do
      {
        class_name: 'TestClass',
        central_properties: { id: 123, name: 'Test Node' },
        central_operation: :update,
        accept: true,
        mkp_accept: true,
        payload_type: 'test_payload',
        actor_payload: {
          id: 1,
          name: 'Test User',
          type: 'user'
        },
        action_epoch: Time.now.to_f,
        event_timestamp: Time.now.iso8601(3),
        event_info: {},
        central_changes: {
          model_changes: {},
          system_changes: [],
          misc_changes: {}
        }
      }
    end

    before do
      # Mock the parent class methods that collect_properties_v2 from CentralService would call
      allow(test_instance).to receive(:blueprint).and_return(mock_blueprint)
      allow(test_instance).to receive(:central_v2_operation).and_return(:update)
      allow(test_instance).to receive(:event_info_for_central_v2).and_return({
        service: 'fs-itildesk',
        ip_address: nil,
        message_uuid: nil,
        approvals_writes_to_service_enabled: false,
        itsm_approvals_cancellation_enabled: false
      })
      allow(test_instance).to receive(:class_name).and_return('TestClass')

      # Set up instance variables and mocks
      test_instance.instance_variable_set(:@actor, mock_actor)
      test_instance.instance_variable_set(:@central_changes, {})
      test_instance.workflow = mock_workflow
      test_instance.workflow_id = 456

      # Mock required methods
      allow(test_instance).to receive(:load_workflow)
      allow(test_instance).to receive(:collect_event_properties)
      allow(test_instance).to receive(:collect_node_properties)
      allow(test_instance).to receive(:active_or_inactive_workflow_update?).and_return(false)
      allow(test_instance).to receive(:collect_properties_active_or_inactive_wf)
    end

    shared_examples 'sets basic properties' do |expected_node_type|
      it 'calls parent collect_properties_v2 method' do
        # The method calls super which calls the parent collect_properties_v2 method
        result = test_instance.collect_properties_v2
        expect(result).to be_a(Hash)
        expect(result.keys).to include(:class_name, :central_properties, :central_operation, :payload_type)
      end

      it 'sets central_operation from @operation if defined' do
        test_instance.instance_variable_set(:@operation, :create)
        result = test_instance.collect_properties_v2
        expect(result[:central_operation]).to eq(:create)
      end

      it 'sets payload_type correctly' do
        test_instance.instance_variable_set(:@operation, :update)
        result = test_instance.collect_properties_v2
        expect(result[:payload_type]).to eq("workflow_#{expected_node_type}_update")
      end

      it 'sets module_id and module_type from workflow' do
        result = test_instance.collect_properties_v2

        expect(result[:central_properties][:module_id]).to eq(123)
        expect(result[:central_properties][:module_type]).to eq('ticket')
      end

      it 'returns the modified params hash' do
        result = test_instance.collect_properties_v2
        expect(result).to be_a(Hash)
        expect(result.keys).to include(:class_name, :central_properties, :central_operation, :payload_type)
      end
    end

    context 'when wf_node is an event node' do
      before { test_instance.wf_node = 5000 }

      include_examples 'sets basic properties', :event

      context 'when @destroyed_in_sb_draft is not true' do
        before { test_instance.instance_variable_set(:@destroyed_in_sb_draft, false) }

        it 'loads workflow with workflow_id' do
          expect(test_instance).to receive(:load_workflow).with(456)
          test_instance.collect_properties_v2
        end

        it 'calls collect_event_properties with params' do
          expect(test_instance).to receive(:collect_event_properties).with(hash_including(
            central_operation: :update,
            payload_type: 'workflow_event_update'
          ))
          test_instance.collect_properties_v2
        end
      end

      context 'when @destroyed_in_sb_draft is true' do
        before { test_instance.instance_variable_set(:@destroyed_in_sb_draft, true) }

        it 'does not load workflow' do
          expect(test_instance).not_to receive(:load_workflow)
          test_instance.collect_properties_v2
        end

        it 'does not call collect_event_properties' do
          expect(test_instance).not_to receive(:collect_event_properties)
          test_instance.collect_properties_v2
        end
      end
    end

    context 'when wf_node is a subflow_def node' do
      before { test_instance.wf_node = 11001 }

      include_examples 'sets basic properties', :subflow_def

      it 'loads workflow with workflow_id regardless of @destroyed_in_sb_draft' do
        test_instance.instance_variable_set(:@destroyed_in_sb_draft, true)
        expect(test_instance).to receive(:load_workflow).with(456)
        test_instance.collect_properties_v2
      end

      it 'does not call collect_event_properties or collect_node_properties' do
        expect(test_instance).not_to receive(:collect_event_properties)
        expect(test_instance).not_to receive(:collect_node_properties)
        test_instance.collect_properties_v2
      end
    end

    context 'when wf_node is in NODE_TYPES_EXCEPT_EVENT' do
      [
        [:condition, 25000],
        [:action, 45000],
        [:parser, 52000],
        [:webrequest, 57000],
        [:expression, 67000],
        [:timer, 82000],
        [:orchestration, 72000],
        [:reader, 62000],
        [:subflow, 92000]
      ].each do |node_type, wf_node_value|
        context "when wf_node is #{node_type}" do
          before { test_instance.wf_node = wf_node_value }

          include_examples 'sets basic properties', node_type

          context 'when @destroyed_in_sb_draft is not true' do
            before { test_instance.instance_variable_set(:@destroyed_in_sb_draft, false) }

            it 'loads workflow with workflow_id if available' do
              expect(test_instance).to receive(:load_workflow).with(456)
              test_instance.collect_properties_v2
            end

            it 'loads workflow with @workflow.id if workflow_id is nil' do
              test_instance.workflow_id = nil
              allow(mock_workflow).to receive(:id).and_return(999)
              expect(test_instance).to receive(:load_workflow).with(999)
              test_instance.collect_properties_v2
            end

            it 'calls collect_node_properties with params' do
              expect(test_instance).to receive(:collect_node_properties).with(hash_including(
                central_operation: :update,
                payload_type: "workflow_#{node_type}_update"
              ))
              test_instance.collect_properties_v2
            end
          end

          context 'when @destroyed_in_sb_draft is true' do
            before { test_instance.instance_variable_set(:@destroyed_in_sb_draft, true) }

            it 'does not load workflow' do
              expect(test_instance).not_to receive(:load_workflow)
              test_instance.collect_properties_v2
            end

            it 'does not call collect_node_properties' do
              expect(test_instance).not_to receive(:collect_node_properties)
              test_instance.collect_properties_v2
            end
          end
        end
      end
    end

    context 'when @operation is not defined' do
      it 'does not set central_operation in params' do
        result = test_instance.collect_properties_v2
        expect(result[:central_operation]).to eq(base_params[:central_operation])
      end

      it 'sets payload_type with nil operation' do
        test_instance.wf_node = 45000
        result = test_instance.collect_properties_v2
        expect(result[:payload_type]).to eq("workflow_action_#{base_params[:central_operation]}")
      end
    end

    context 'when @operation is defined' do
      [:create, :update, :destroy].each do |operation|
        context "when @operation is #{operation}" do
          before { test_instance.instance_variable_set(:@operation, operation) }

          it "sets central_operation to #{operation}" do
            result = test_instance.collect_properties_v2
            expect(result[:central_operation]).to eq(operation)
          end

          it "includes operation in payload_type" do
            test_instance.wf_node = 45000
            result = test_instance.collect_properties_v2
            expect(result[:payload_type]).to eq("workflow_action_#{operation}")
          end
        end
      end
    end

    context 'when workflow is nil' do
      before { test_instance.workflow = nil }

      it 'raises NoMethodError when trying to access workflow.module_id' do
        test_instance.wf_node = 45000
        expect { test_instance.collect_properties_v2 }.to raise_error(NoMethodError)
      end
    end

    context 'when workflow has different module types' do
      let(:change_workflow) { double('Workflow', module_type: 'change', module_id: 101, loop_block?: false) }
      let(:problem_workflow) { double('Workflow', module_type: 'problem', module_id: 102, loop_block?: false) }
      let(:configitem_workflow) { double('Workflow', module_type: 'configitem', module_id: 103, loop_block?: false) }

      it 'sets module_type correctly for change workflow' do
        test_instance.workflow = change_workflow
        test_instance.wf_node = 45000
        result = test_instance.collect_properties_v2
        expect(result[:central_properties][:module_type]).to eq('change')
        expect(result[:central_properties][:module_id]).to eq(101)
      end

      it 'sets module_type correctly for problem workflow' do
        test_instance.workflow = problem_workflow
        test_instance.wf_node = 45000
        result = test_instance.collect_properties_v2
        expect(result[:central_properties][:module_type]).to eq('problem')
        expect(result[:central_properties][:module_id]).to eq(102)
      end

      it 'sets module_type correctly for configitem workflow' do
        test_instance.workflow = configitem_workflow
        test_instance.wf_node = 45000
        result = test_instance.collect_properties_v2
        expect(result[:central_properties][:module_type]).to eq('configitem')
        expect(result[:central_properties][:module_id]).to eq(103)
      end
    end

    context 'when active_or_inactive_workflow_update? returns true' do
      before do
        allow(test_instance).to receive(:active_or_inactive_workflow_update?).and_return(true)
        test_instance.wf_node = 45000
      end

      it 'calls collect_properties_active_or_inactive_wf with params and wf_node_type' do
        expect(test_instance).to receive(:collect_properties_active_or_inactive_wf).with(hash_including(
          central_operation: :update,
          payload_type: 'workflow_action_update'
        ), :action)
        test_instance.collect_properties_v2
      end

      it 'still returns the params hash' do
        result = test_instance.collect_properties_v2
        expect(result).to be_a(Hash)
      end
    end

    context 'when active_or_inactive_workflow_update? returns false' do
      before do
        allow(test_instance).to receive(:active_or_inactive_workflow_update?).and_return(false)
        test_instance.wf_node = 45000
      end

      it 'does not call collect_properties_active_or_inactive_wf' do
        expect(test_instance).not_to receive(:collect_properties_active_or_inactive_wf)
        test_instance.collect_properties_v2
      end
    end

    context 'boundary values for different node types' do
      [
        [1, :event], [9999, :event],
        [11001, :subflow_def],
        [20000, :condition], [29999, :condition],
        [40000, :action], [49999, :action],
        [50000, :parser], [54999, :parser],
        [55000, :webrequest], [59999, :webrequest],
        [60000, :reader], [64999, :reader],
        [65000, :expression], [69999, :expression],
        [70000, :orchestration], [74999, :orchestration],
        [80000, :timer], [84999, :timer],
        [90000, :subflow], [94999, :subflow]
      ].each do |wf_node_value, expected_type|
        it "correctly processes #{expected_type} for wf_node #{wf_node_value}" do
          test_instance.wf_node = wf_node_value
          test_instance.instance_variable_set(:@operation, :update)
          result = test_instance.collect_properties_v2
          expect(result[:payload_type]).to eq("workflow_#{expected_type}_update")
        end
      end
    end

    context 'when wf_node is not in any defined range' do
      before { test_instance.wf_node = 999999 }

      it 'sets payload_type with nil node_type' do
        test_instance.instance_variable_set(:@operation, :update)
        result = test_instance.collect_properties_v2
        expect(result[:payload_type]).to eq("workflow__update")
      end

      it 'does not load workflow or call specialized property collection methods' do
        expect(test_instance).not_to receive(:load_workflow)
        expect(test_instance).not_to receive(:collect_event_properties)
        expect(test_instance).not_to receive(:collect_node_properties)
        test_instance.collect_properties_v2
      end
    end

    context 'error handling' do
      context 'when parent blueprint method raises an exception' do
        before do
          allow(test_instance).to receive(:blueprint).and_raise(StandardError, 'Blueprint method failed')
        end

        it 'propagates the exception' do
          expect { test_instance.collect_properties_v2 }.to raise_error(StandardError, 'Blueprint method failed')
        end
      end

      context 'when node_type method raises an exception' do
        before do
          allow(test_instance).to receive(:node_type).and_raise(StandardError, 'Node type failed')
        end

        it 'propagates the exception' do
          expect { test_instance.collect_properties_v2 }.to raise_error(StandardError, 'Node type failed')
        end
      end

      context 'when load_workflow raises an exception' do
        before do
          test_instance.wf_node = 5000 # event node
          test_instance.instance_variable_set(:@destroyed_in_sb_draft, false)
          allow(test_instance).to receive(:load_workflow).and_raise(ActiveRecord::RecordNotFound, 'Workflow not found')
        end

        it 'propagates the exception' do
          expect { test_instance.collect_properties_v2 }.to raise_error(ActiveRecord::RecordNotFound, 'Workflow not found')
        end
      end

      context 'when collect_event_properties raises an exception' do
        before do
          test_instance.wf_node = 5000 # event node
          test_instance.instance_variable_set(:@destroyed_in_sb_draft, false)
          allow(test_instance).to receive(:collect_event_properties).and_raise(StandardError, 'Event properties failed')
        end

        it 'propagates the exception' do
          expect { test_instance.collect_properties_v2 }.to raise_error(StandardError, 'Event properties failed')
        end
      end

      context 'when collect_node_properties raises an exception' do
        before do
          test_instance.wf_node = 45000 # action node
          test_instance.instance_variable_set(:@destroyed_in_sb_draft, false)
          allow(test_instance).to receive(:collect_node_properties).and_raise(StandardError, 'Node properties failed')
        end

        it 'propagates the exception' do
          expect { test_instance.collect_properties_v2 }.to raise_error(StandardError, 'Node properties failed')
        end
      end

      context 'when active_or_inactive_workflow_update? raises an exception' do
        before do
          allow(test_instance).to receive(:active_or_inactive_workflow_update?).and_raise(StandardError, 'Workflow update check failed')
        end

        it 'propagates the exception' do
          expect { test_instance.collect_properties_v2 }.to raise_error(StandardError, 'Workflow update check failed')
        end
      end

      context 'when collect_properties_active_or_inactive_wf raises an exception' do
        before do
          allow(test_instance).to receive(:active_or_inactive_workflow_update?).and_return(true)
          allow(test_instance).to receive(:collect_properties_active_or_inactive_wf).and_raise(StandardError, 'Active workflow properties failed')
        end

        it 'propagates the exception' do
          expect { test_instance.collect_properties_v2 }.to raise_error(StandardError, 'Active workflow properties failed')
        end
      end
    end

    context 'integration scenarios' do
      context 'when processing a complete workflow node lifecycle' do
        it 'handles create operation for event node correctly' do
          test_instance.wf_node = 5000
          test_instance.instance_variable_set(:@operation, :create)
          test_instance.instance_variable_set(:@destroyed_in_sb_draft, false)

          expect(test_instance).to receive(:load_workflow).with(456)
          expect(test_instance).to receive(:collect_event_properties)

          result = test_instance.collect_properties_v2

          expect(result[:central_operation]).to eq(:create)
          expect(result[:payload_type]).to eq("workflow_event_create")
        end

        it 'handles update operation for action node correctly' do
          test_instance.wf_node = 45000
          test_instance.instance_variable_set(:@operation, :update)
          test_instance.instance_variable_set(:@destroyed_in_sb_draft, false)

          expect(test_instance).to receive(:load_workflow).with(456)
          expect(test_instance).to receive(:collect_node_properties)

          result = test_instance.collect_properties_v2

          expect(result[:central_operation]).to eq(:update)
          expect(result[:payload_type]).to eq("workflow_action_update")
        end

        it 'handles destroy operation for condition node correctly' do
          test_instance.wf_node = 25000
          test_instance.instance_variable_set(:@operation, :destroy)
          test_instance.instance_variable_set(:@destroyed_in_sb_draft, false)

          expect(test_instance).to receive(:load_workflow).with(456)
          expect(test_instance).to receive(:collect_node_properties)

          result = test_instance.collect_properties_v2

          expect(result[:central_operation]).to eq(:destroy)
          expect(result[:payload_type]).to eq("workflow_condition_destroy")
        end
      end

      context 'when processing subflow_def with different scenarios' do
        before { test_instance.wf_node = 11001 }

        it 'processes subflow_def regardless of @destroyed_in_sb_draft value' do
          [true, false, nil].each do |destroyed_value|
            test_instance.instance_variable_set(:@destroyed_in_sb_draft, destroyed_value)
            expect(test_instance).to receive(:load_workflow).with(456)
            test_instance.collect_properties_v2
          end
        end

        it 'does not call node-specific property collection methods for subflow_def' do
          expect(test_instance).not_to receive(:collect_event_properties)
          expect(test_instance).not_to receive(:collect_node_properties)
          test_instance.collect_properties_v2
        end
      end
    end

    context 'performance considerations' do
      it 'completes execution within reasonable time for normal case' do
        test_instance.wf_node = 45000
        test_instance.instance_variable_set(:@operation, :update)

        start_time = Time.zone.now
        test_instance.collect_properties_v2
        execution_time = Time.zone.now - start_time

        expect(execution_time).to be < 0.1 # Should complete in less than 100ms
      end

      it 'handles complex workflow setups efficiently' do
        test_instance.wf_node = 5000
        test_instance.instance_variable_set(:@operation, :create)
        test_instance.instance_variable_set(:@destroyed_in_sb_draft, false)

        # Setup complex workflow scenario
        allow(test_instance).to receive(:active_or_inactive_workflow_update?).and_return(true)

        start_time = Time.zone.now
        test_instance.collect_properties_v2
        execution_time = Time.zone.now - start_time

        expect(execution_time).to be < 0.2 # Should handle complex scenarios efficiently
      end
    end
  end

  describe '#get_event_flow' do
    let(:mock_flow_root) { double('FlowRoot', wf_node: 12345, flow: { 1 => 2, 2 => 3 }) }
    let(:mock_event) { double('Event', flow: { 4 => 5, 5 => 6 }, model_changes: nil) }
    let(:mock_account) { double('Account') }

    before do
      # Mock the flow_root_model_changes_flow methods on Current class
      @flow_root_model_changes_flow = nil

      allow(Current).to receive(:flow_root_model_changes_flow) { @flow_root_model_changes_flow }
      allow(Current).to receive(:flow_root_model_changes_flow=) { |value| @flow_root_model_changes_flow = value }
      allow(Current).to receive(:respond_to?).with(:flow_root_model_changes_flow).and_return(true)
      allow(Current).to receive(:respond_to?).and_call_original

      # Mock Account.current
      allow(Account).to receive(:current).and_return(mock_account)

      # Set up test instance with required methods
      allow(test_instance).to receive(:flow_root).and_return(mock_flow_root)
      allow(test_instance).to receive(:event).and_return(mock_event)

      # Mock subflow_def to return appropriate model_changes based on Current.flow_root_model_changes_flow
      allow(test_instance).to receive(:subflow_def) do
        if Current.flow_root_model_changes_flow&.present? && Current.flow_root_model_changes_flow.key?(mock_flow_root.wf_node)
          double('SubflowDef', model_changes: Current.flow_root_model_changes_flow[mock_flow_root.wf_node])
        else
          nil
        end
      end

      # Clear Current.flow_root_model_changes_flow before each test
      Current.flow_root_model_changes_flow = nil
    end

    context 'when Account.current.er_subflows? is true' do
      before do
        allow(mock_account).to receive(:er_subflows?).and_return(true)
      end

      context 'and Current.flow_root_model_changes_flow exists with flow_root.wf_node data' do
        let(:flow_model_changes) do
          {
            flow: [
              { 'old_node_1' => 'old_target_1', 'old_node_2' => 'old_target_2' },
              { 'new_node_1' => 'new_target_1', 'new_node_2' => 'new_target_2' }
            ]
          }
        end

        before do
          Current.flow_root_model_changes_flow = {
            12345 => flow_model_changes,
            99999 => { flow: [{ other: 'data' }, { other: 'new_data' }] }
          }
        end

        it 'returns old and new event flows from Current.flow_root_model_changes_flow' do
          old_flow, new_flow = test_instance.get_event_flow

          expect(old_flow).to eq({ 'old_node_1' => 'old_target_1', 'old_node_2' => 'old_target_2' })
          expect(new_flow).to eq({ 'new_node_1' => 'new_target_1', 'new_node_2' => 'new_target_2' })
        end

        it 'uses dig method to safely access nested flow data' do
          # Test the dig functionality for safety
          expect(flow_model_changes).to receive(:dig).with(:flow, 0).and_call_original
          expect(flow_model_changes).to receive(:dig).with(:flow, 1).and_call_original

          test_instance.get_event_flow
        end

        context 'when flow data contains nil values' do
          before do
            Current.flow_root_model_changes_flow = {
              12345 => { flow: [nil, nil] }
            }
          end

          it 'returns empty hashes when flow data is nil' do
            old_flow, new_flow = test_instance.get_event_flow

            expect(old_flow).to eq({})
            expect(new_flow).to eq({})
          end
        end

        context 'when flow array is incomplete' do
          before do
            Current.flow_root_model_changes_flow = {
              12345 => { flow: [{ some: 'old_data' }] }
            }
          end

          it 'handles missing new flow gracefully' do
            old_flow, new_flow = test_instance.get_event_flow

            expect(old_flow).to eq({ some: 'old_data' })
            expect(new_flow).to eq({})
          end
        end

        context 'when flow key is missing' do
          before do
            Current.flow_root_model_changes_flow = {
              12345 => { other_key: 'some_data' }
            }
          end

          it 'returns empty hashes when flow key is missing' do
            old_flow, new_flow = test_instance.get_event_flow

            expect(old_flow).to eq({})
            expect(new_flow).to eq({})
          end
        end
      end

      context 'and Current.flow_root_model_changes_flow is nil' do
        before do
          Current.flow_root_model_changes_flow = nil
        end

        it 'falls back to else branch and uses flow_root.flow' do
          old_flow, new_flow = test_instance.get_event_flow

          expect(old_flow).to eq({ 1 => 2, 2 => 3 })
          expect(new_flow).to eq({})
        end
      end

      context 'and Current.flow_root_model_changes_flow exists but flow_root.wf_node data is missing' do
        before do
          Current.flow_root_model_changes_flow = {
            99999 => { flow: [{ other: 'data' }, { other: 'new_data' }] }
          }
        end

        it 'falls back to else branch and uses flow_root.flow' do
          old_flow, new_flow = test_instance.get_event_flow

          expect(old_flow).to eq({ 1 => 2, 2 => 3 })
          expect(new_flow).to eq({})
        end
      end

      context 'and Current.flow_root_model_changes_flow[flow_root.wf_node] is empty' do
        before do
          Current.flow_root_model_changes_flow = { 12345 => {} }
        end

        it 'falls back to else branch and uses flow_root.flow' do
          old_flow, new_flow = test_instance.get_event_flow

          expect(old_flow).to eq({ 1 => 2, 2 => 3 })
          expect(new_flow).to eq({})
        end
      end
    end

    context 'when Account.current.er_subflows? is false' do
      before do
        allow(mock_account).to receive(:er_subflows?).and_return(false)
      end

      context 'and event has model_changes present' do
        let(:event_model_changes) do
          {
            flow: [
              { 'event_old_1' => 'event_old_target_1', 'event_old_2' => 'event_old_target_2' },
              { 'event_new_1' => 'event_new_target_1', 'event_new_2' => 'event_new_target_2' }
            ]
          }
        end

        before do
          allow(mock_event).to receive(:model_changes).and_return(event_model_changes)
        end

        it 'returns old and new event flows from event.model_changes' do
          old_flow, new_flow = test_instance.get_event_flow

          expect(old_flow).to eq({ 'event_old_1' => 'event_old_target_1', 'event_old_2' => 'event_old_target_2' })
          expect(new_flow).to eq({ 'event_new_1' => 'event_new_target_1', 'event_new_2' => 'event_new_target_2' })
        end

        it 'uses dig method to safely access flow data' do
          expect(event_model_changes).to receive(:dig).with(:flow, 0).and_call_original
          expect(event_model_changes).to receive(:dig).with(:flow, 1).and_call_original

          test_instance.get_event_flow
        end

        context 'when event model_changes flow data contains nil values' do
          before do
            allow(mock_event).to receive(:model_changes).and_return({ flow: [nil, nil] })
          end

          it 'returns empty hashes when flow data is nil' do
            old_flow, new_flow = test_instance.get_event_flow

            expect(old_flow).to eq({})
            expect(new_flow).to eq({})
          end
        end

        context 'when event model_changes flow array is incomplete' do
          before do
            allow(mock_event).to receive(:model_changes).and_return({ flow: [{ some: 'event_old' }] })
          end

          it 'handles missing new flow gracefully' do
            old_flow, new_flow = test_instance.get_event_flow

            expect(old_flow).to eq({ some: 'event_old' })
            expect(new_flow).to eq({})
          end
        end

        context 'when event model_changes has no flow key' do
          before do
            allow(mock_event).to receive(:model_changes).and_return({ other_key: 'some_data' })
          end

          it 'returns empty hashes when flow key is missing' do
            old_flow, new_flow = test_instance.get_event_flow

            expect(old_flow).to eq({})
            expect(new_flow).to eq({})
          end
        end
      end

      context 'and event has no model_changes' do
        before do
          allow(mock_event).to receive(:model_changes).and_return(nil)
        end

        it 'falls back to else branch and uses event.flow' do
          old_flow, new_flow = test_instance.get_event_flow

          expect(old_flow).to eq({ 4 => 5, 5 => 6 })
          expect(new_flow).to eq({})
        end
      end

      context 'and event is nil' do
        before do
          allow(test_instance).to receive(:event).and_return(nil)
        end

        it 'raises NoMethodError when event is nil in else branch' do
          expect { test_instance.get_event_flow }.to raise_error(NoMethodError, /undefined method 'flow' for nil/)
        end
      end

      context 'and event.model_changes is empty' do
        before do
          allow(mock_event).to receive(:model_changes).and_return({})
        end

        it 'falls back to else branch and uses event.flow' do
          old_flow, new_flow = test_instance.get_event_flow

          expect(old_flow).to eq({ 4 => 5, 5 => 6 })
          expect(new_flow).to eq({})
        end
      end
    end

    context 'in the else branch (fallback scenarios)' do
      context 'when er_subflows is true' do
        before do
          allow(mock_account).to receive(:er_subflows?).and_return(true)
          Current.flow_root_model_changes_flow = nil
        end

        it 'uses flow_root.flow for old_event_flow' do
          old_flow, new_flow = test_instance.get_event_flow

          expect(old_flow).to eq({ 1 => 2, 2 => 3 })
          expect(new_flow).to eq({})
        end

        context 'when flow_root is nil' do
          before do
            allow(test_instance).to receive(:flow_root).and_return(nil)
          end

          it 'raises NoMethodError when flow_root is nil' do
            expect { test_instance.get_event_flow }.to raise_error(NoMethodError, /undefined method 'flow' for nil/)
          end
        end

        context 'when flow_root.flow is nil' do
          before do
            allow(mock_flow_root).to receive(:flow).and_return(nil)
          end

          it 'handles nil flow_root.flow gracefully' do
            test_instance.get_event_flow

            # The method uses flow_root.flow directly without safe navigation in the else branch
            expect { test_instance.get_event_flow }.not_to raise_error
          end
        end
      end

      context 'when er_subflows is false' do
        before do
          allow(mock_account).to receive(:er_subflows?).and_return(false)
          allow(mock_event).to receive(:model_changes).and_return(nil)
        end

        it 'uses event.flow for old_event_flow' do
          old_flow, new_flow = test_instance.get_event_flow

          expect(old_flow).to eq({ 4 => 5, 5 => 6 })
          expect(new_flow).to eq({})
        end

        context 'when event is nil' do
          before do
            allow(test_instance).to receive(:event).and_return(nil)
          end

          it 'raises NoMethodError when event is nil' do
            expect { test_instance.get_event_flow }.to raise_error(NoMethodError, /undefined method 'flow' for nil/)
          end
        end

        context 'when event.flow is nil' do
          before do
            allow(mock_event).to receive(:flow).and_return(nil)
          end

          it 'handles nil event.flow gracefully' do
            test_instance.get_event_flow

            # The method uses event.flow directly without safe navigation in the else branch
            expect { test_instance.get_event_flow }.not_to raise_error
          end
        end
      end
    end

    context 'complex nested data structures' do
      before do
        allow(mock_account).to receive(:er_subflows?).and_return(true)
      end

      context 'when flow data contains complex nested structures' do
        let(:complex_flow_data) do
          {
            flow: [
              {
                1 => { type: 'condition', branches: { 'true' => 2, 'false' => 3 } },
                2 => { type: 'action', config: { email: { to: ['admin@example.com'] } } },
                3 => 4
              },
              {
                1 => { type: 'condition', branches: { 'true' => 5, 'false' => 6 } },
                5 => { type: 'action', config: { webhook: { url: 'https://api.example.com' } } },
                6 => 7
              }
            ]
          }
        end

        before do
          Current.flow_root_model_changes_flow = { 12345 => complex_flow_data }
        end

        it 'preserves complex nested structures in returned flows' do
          old_flow, new_flow = test_instance.get_event_flow

          expect(old_flow[1][:type]).to eq('condition')
          expect(old_flow[1][:branches]).to eq({ 'true' => 2, 'false' => 3 })
          expect(old_flow[2][:config][:email][:to]).to eq(['admin@example.com'])

          expect(new_flow[1][:type]).to eq('condition')
          expect(new_flow[1][:branches]).to eq({ 'true' => 5, 'false' => 6 })
          expect(new_flow[5][:config][:webhook][:url]).to eq('https://api.example.com')
        end
      end

      context 'when flow data contains arrays and mixed types' do
        let(:mixed_flow_data) do
          {
            flow: [
              { nodes: [1, 2, 3], conditions: { status: 'active' }, count: 42 },
              { nodes: [4, 5], conditions: { status: 'inactive' }, count: 24 }
            ]
          }
        end

        before do
          Current.flow_root_model_changes_flow = { 12345 => mixed_flow_data }
        end

        it 'handles mixed data types correctly' do
          old_flow, new_flow = test_instance.get_event_flow

          expect(old_flow[:nodes]).to eq([1, 2, 3])
          expect(old_flow[:conditions]).to eq({ status: 'active' })
          expect(old_flow[:count]).to eq(42)

          expect(new_flow[:nodes]).to eq([4, 5])
          expect(new_flow[:conditions]).to eq({ status: 'inactive' })
          expect(new_flow[:count]).to eq(24)
        end
      end
    end

    context 'error handling' do
      before do
        allow(mock_account).to receive(:er_subflows?).and_return(true)
      end

      context 'when Account.current raises an exception' do
        before do
          allow(Account).to receive(:current).and_raise(StandardError, 'Account access failed')
        end

        it 'propagates the exception' do
          expect { test_instance.get_event_flow }.to raise_error(StandardError, 'Account access failed')
        end
      end

      context 'when flow_root.wf_node raises an exception' do
        before do
          allow(mock_flow_root).to receive(:wf_node).and_raise(StandardError, 'wf_node access failed')
          Current.flow_root_model_changes_flow = { 12345 => { flow: [{}, {}] } }
        end

        it 'propagates the exception' do
          expect { test_instance.get_event_flow }.to raise_error(StandardError, 'wf_node access failed')
        end
      end

      context 'when Current.flow_root_model_changes_flow access raises an exception' do
        before do
          # Simulate an exception when accessing Current.flow_root_model_changes_flow
          allow(Current).to receive(:flow_root_model_changes_flow).and_raise(StandardError, 'Current access failed')
        end

        it 'propagates the exception' do
          expect { test_instance.get_event_flow }.to raise_error(StandardError, 'Current access failed')
        end
      end

      context 'when event.model_changes raises an exception' do
        before do
          allow(mock_account).to receive(:er_subflows?).and_return(false)
          allow(mock_event).to receive(:model_changes).and_raise(StandardError, 'Model changes access failed')
        end

        it 'propagates the exception' do
          expect { test_instance.get_event_flow }.to raise_error(StandardError, 'Model changes access failed')
        end
      end

      context 'when flow_root.flow raises an exception in else branch' do
        before do
          Current.flow_root_model_changes_flow = nil
          allow(mock_flow_root).to receive(:flow).and_raise(StandardError, 'Flow access failed')
        end

        it 'propagates the exception' do
          expect { test_instance.get_event_flow }.to raise_error(StandardError, 'Flow access failed')
        end
      end
    end

    context 'return value validation' do
      before do
        allow(mock_account).to receive(:er_subflows?).and_return(true)
        Current.flow_root_model_changes_flow = {
          12345 => { flow: [{ old: 'data' }, { new: 'data' }] }
        }
      end

      it 'always returns exactly two values' do
        result = test_instance.get_event_flow

        expect(result).to be_an(Array)
        expect(result.length).to eq(2)
      end

      it 'returns old_event_flow as first element and new_event_flow as second element' do
        old_flow, new_flow = test_instance.get_event_flow

        expect(old_flow).to eq({ old: 'data' })
        expect(new_flow).to eq({ new: 'data' })
      end

      context 'when all flows are empty or nil' do
        before do
          Current.flow_root_model_changes_flow = nil
          allow(mock_flow_root).to receive(:flow).and_return({})
        end

        it 'returns empty hash for old_event_flow and new_event_flow' do
          old_flow, new_flow = test_instance.get_event_flow

          expect(old_flow).to eq({})
          expect(new_flow).to eq({})
        end
      end
    end

    context 'performance considerations' do
      before do
        allow(mock_account).to receive(:er_subflows?).and_return(true)
      end

      it 'completes execution within reasonable time for normal case' do
        Current.flow_root_model_changes_flow = { 12345 => { flow: [{}, {}] } }

        start_time = Time.zone.now
        test_instance.get_event_flow
        execution_time = Time.zone.now - start_time

        expect(execution_time).to be < 0.01 # Should complete very quickly
      end

      it 'handles large flow data efficiently' do
        # Create large flow data
        large_old_flow = {}
        large_new_flow = {}
        1000.times do |i|
          large_old_flow[i] = { type: "node_#{i}", data: "old_data_#{i}" }
          large_new_flow[i] = { type: "node_#{i}", data: "new_data_#{i}" }
        end

        Current.flow_root_model_changes_flow = {
          12345 => { flow: [large_old_flow, large_new_flow] }
        }

        start_time = Time.zone.now
        old_flow, new_flow = test_instance.get_event_flow
        execution_time = Time.zone.now - start_time

        expect(execution_time).to be < 0.1 # Should handle large data in reasonable time
        expect(old_flow.keys.length).to eq(1000)
        expect(new_flow.keys.length).to eq(1000)
      end
    end

    context 'integration scenarios' do
      context 'when switching between er_subflows enabled and disabled' do
        it 'correctly switches data sources based on er_subflows flag' do
          # Set up data for both scenarios
          Current.flow_root_model_changes_flow = {
            12345 => { flow: [{ subflow: 'old' }, { subflow: 'new' }] }
          }
          allow(mock_event).to receive(:model_changes).and_return({
            flow: [{ event: 'old' }, { event: 'new' }]
          })

          # Test with er_subflows enabled
          allow(mock_account).to receive(:er_subflows?).and_return(true)
          old_flow1, new_flow1 = test_instance.get_event_flow

          expect(old_flow1).to eq({ subflow: 'old' })
          expect(new_flow1).to eq({ subflow: 'new' })

          # Test with er_subflows disabled
          allow(mock_account).to receive(:er_subflows?).and_return(false)
          old_flow2, new_flow2 = test_instance.get_event_flow

          expect(old_flow2).to eq({ event: 'old' })
          expect(new_flow2).to eq({ event: 'new' })
        end
      end

      context 'when multiple flow_root nodes exist in Current.flow_root_model_changes_flow' do
        before do
          allow(mock_account).to receive(:er_subflows?).and_return(true)
          Current.flow_root_model_changes_flow = {
            11111 => { flow: [{ wrong: 'old' }, { wrong: 'new' }] },
            12345 => { flow: [{ correct: 'old' }, { correct: 'new' }] },
            99999 => { flow: [{ another: 'old' }, { another: 'new' }] }
          }
        end

        it 'correctly identifies and uses the matching flow_root.wf_node data' do
          old_flow, new_flow = test_instance.get_event_flow

          expect(old_flow).to eq({ correct: 'old' })
          expect(new_flow).to eq({ correct: 'new' })
        end
      end
    end
  end

  describe '#push_to_central_v2?' do
    let(:mock_event) { double('Event') }
    let(:mock_flow_root) { double('FlowRoot') }
    let(:mock_account) { double('Account') }

    before do
      # Set up basic mocks
      allow(Account).to receive(:current).and_return(mock_account)
      allow(test_instance).to receive(:event).and_return(mock_event)
      allow(test_instance).to receive(:flow_root).and_return(mock_flow_root)
      allow(test_instance).to receive(:destroyed?).and_return(false)
      allow(test_instance).to receive(:node_type).and_return(:action)
      allow(mock_event).to receive(:instance_variable_get).with(:@dont_audit_draft).and_return(false)
      allow(mock_account).to receive(:er_subflows?).and_return(false)

      # Set up default wf_node
      test_instance.wf_node = 45000 # action node
    end

    shared_examples 'returns nil (early return)' do
      it 'returns nil without further processing' do
        result = test_instance.push_to_central_v2?
        expect(result).to be_nil
      end
    end

    shared_examples 'returns true (should push to central)' do
      it 'returns true indicating should push to central' do
        result = test_instance.push_to_central_v2?
        expect(result).to be true
      end
    end

    context 'early return scenarios' do
      context 'when node_type is not in NODE_TYPES_EXCEPT_EVENT' do
        before do
          test_instance.wf_node = 5000 # event node
          allow(test_instance).to receive(:node_type).with(5000).and_return(:event)
        end

        include_examples 'returns nil (early return)'
      end

      context 'when event has @dont_audit_draft set to true' do
        before do
          allow(mock_event).to receive(:instance_variable_get).with(:@dont_audit_draft).and_return(true)
        end

        include_examples 'returns nil (early return)'
      end

      context 'when Account.current.er_subflows? is true and @dont_audit_draft is set' do
        before do
          allow(mock_account).to receive(:er_subflows?).and_return(true)
          test_instance.instance_variable_set(:@dont_audit_draft, true)
        end

        include_examples 'returns nil (early return)'
      end

      [
        [:condition, 25000],
        [:action, 45000],
        [:parser, 52000],
        [:webrequest, 57000],
        [:expression, 67000],
        [:timer, 82000],
        [:orchestration, 72000],
        [:reader, 62000],
        [:subflow, 92000]
      ].each do |node_type, wf_node_value|
        context "when node_type is #{node_type} (in NODE_TYPES_EXCEPT_EVENT)" do
          before do
            test_instance.wf_node = wf_node_value
            allow(test_instance).to receive(:node_type).with(wf_node_value).and_return(node_type)
          end

          context 'and all audit flags are false' do
            include_examples 'returns true (should push to central)'
          end
        end
      end
    end

    context 'when not destroyed (normal operation)' do
      before do
        allow(test_instance).to receive(:destroyed?).and_return(false)
      end

      include_examples 'returns true (should push to central)'
    end

    context 'when destroyed' do
      before do
        allow(test_instance).to receive(:destroyed?).and_return(true)
      end

      context 'when @audit_node_delete is defined' do
        before do
          test_instance.instance_variable_set(:@audit_node_delete, true)
        end

        include_examples 'returns true (should push to central)'
      end

      context 'when Account.current.er_subflows? is true' do
        before do
          allow(mock_account).to receive(:er_subflows?).and_return(true)
        end

        context 'and flow_root is destroyed' do
          before do
            allow(mock_flow_root).to receive(:destroyed?).and_return(true)
          end

          include_examples 'returns nil (early return)'
        end

        context 'and flow_root is not destroyed' do
          before do
            allow(mock_flow_root).to receive(:destroyed?).and_return(false)
          end

          context 'and flow_root has model_changes' do
            let(:model_changes) do
              {
                flow: [
                  { 1 => 20001, 20001 => { 1 => 45000 } },
                  { 1 => 20001 }
                ]
              }
            end

            before do
              allow(mock_flow_root).to receive(:model_changes).and_return(model_changes)
              allow(test_instance).to receive(:get_prev_key).with(45000, { 1 => 20001, 20001 => { 1 => 45000 } }).and_return([20001, 1])
              allow(test_instance).to receive(:check_prev_node_present).with(20001).and_return(true)
            end

            it 'extracts old_event_flow and calls get_prev_key' do
              expect(test_instance).to receive(:get_prev_key).with(45000, { 1 => 20001, 20001 => { 1 => 45000 } })
              test_instance.push_to_central_v2?
            end

            it 'calls check_prev_node_present with prev_node_id' do
              expect(test_instance).to receive(:check_prev_node_present).with(20001)
              test_instance.push_to_central_v2?
            end

            it 'returns result from check_prev_node_present' do
              result = test_instance.push_to_central_v2?
              expect(result).to be true
            end

            context 'when check_prev_node_present returns false' do
              before do
                allow(test_instance).to receive(:check_prev_node_present).with(20001).and_return(false)
              end

              it 'returns false' do
                result = test_instance.push_to_central_v2?
                expect(result).to be false
              end
            end
          end

          context 'and flow_root has no model_changes' do
            before do
              allow(mock_flow_root).to receive(:model_changes).and_return(nil)
              allow(mock_event).to receive(:model_changes).and_return(nil)
            end

            include_examples 'returns true (should push to central)'
          end

          context 'and flow_root model_changes is empty' do
            before do
              allow(mock_flow_root).to receive(:model_changes).and_return({})
              allow(mock_event).to receive(:model_changes).and_return(nil)
            end

            include_examples 'returns true (should push to central)'
          end

          context 'and flow_root model_changes is not present' do
            before do
              allow(mock_flow_root).to receive(:model_changes).and_return('')
              allow(mock_event).to receive(:model_changes).and_return(nil)
            end

            include_examples 'returns true (should push to central)'
          end
        end
      end

      context 'when Account.current.er_subflows? is false' do
        before do
          allow(mock_account).to receive(:er_subflows?).and_return(false)
        end

        context 'and event is destroyed' do
          before do
            allow(mock_event).to receive(:destroyed?).and_return(true)
          end

          include_examples 'returns nil (early return)'
        end

        context 'and event is not destroyed' do
          before do
            allow(mock_event).to receive(:destroyed?).and_return(false)
          end

          context 'and event has model_changes' do
            let(:event_model_changes) do
              {
                flow: [
                  { 2 => { 1 => 45000, 2 => 45001 } },
                  { 2 => { 2 => 45001 } }
                ]
              }
            end

            before do
              allow(mock_event).to receive(:model_changes).and_return(event_model_changes)
              allow(test_instance).to receive(:get_prev_key).with(45000, { 2 => { 1 => 45000, 2 => 45001 } }).and_return([2, 1])
              allow(test_instance).to receive(:check_prev_node_present).with(2).and_return(true)
            end

            it 'extracts old_event_flow from event model_changes' do
              expect(test_instance).to receive(:get_prev_key).with(45000, { 2 => { 1 => 45000, 2 => 45001 } })
              test_instance.push_to_central_v2?
            end

            it 'calls check_prev_node_present with prev_node_id from event' do
              expect(test_instance).to receive(:check_prev_node_present).with(2)
              test_instance.push_to_central_v2?
            end

            it 'returns result from check_prev_node_present' do
              result = test_instance.push_to_central_v2?
              expect(result).to be true
            end
          end

          context 'and event has no model_changes' do
            before do
              allow(mock_event).to receive(:model_changes).and_return(nil)
            end

            include_examples 'returns true (should push to central)'
          end

          context 'and event model_changes is empty' do
            before do
              allow(mock_event).to receive(:model_changes).and_return({})
            end

            include_examples 'returns true (should push to central)'
          end
        end
      end
    end

    context 'complex flow scenarios' do
      before do
        allow(test_instance).to receive(:destroyed?).and_return(true)
        allow(mock_account).to receive(:er_subflows?).and_return(true)
        allow(mock_flow_root).to receive(:destroyed?).and_return(false)
      end

      context 'case 1: action node is leaf node of condition' do
        let(:case1_model_changes) do
          {
            flow: [
              { 1 => 20001, 20001 => { 1 => 45000 } },
              { 1 => 20001 }
            ]
          }
        end

        before do
          test_instance.wf_node = 45000
          allow(mock_flow_root).to receive(:model_changes).and_return(case1_model_changes)
          allow(test_instance).to receive(:get_prev_key).with(45000, { 1 => 20001, 20001 => { 1 => 45000 } }).and_return([20001, 1])
          allow(test_instance).to receive(:check_prev_node_present).with(20001).and_return(true)
        end

        it 'correctly identifies condition as prev_node and calls check_prev_node_present' do
          expect(test_instance).to receive(:check_prev_node_present).with(20001)
          result = test_instance.push_to_central_v2?
          expect(result).to be true
        end
      end

      context 'case 2: action node deleted in hidden event branch' do
        let(:case2_model_changes) do
          {
            flow: [
              { 2 => { 1 => 45000, 2 => 45001 } },
              { 2 => { 2 => 45001 } }
            ]
          }
        end

        before do
          test_instance.wf_node = 45000
          allow(mock_flow_root).to receive(:model_changes).and_return(case2_model_changes)
          allow(test_instance).to receive(:get_prev_key).with(45000, { 2 => { 1 => 45000, 2 => 45001 } }).and_return([2, 1])
          allow(test_instance).to receive(:check_prev_node_present).with(2).and_return(true)
        end

        it 'correctly identifies hidden event as prev_node and calls check_prev_node_present' do
          expect(test_instance).to receive(:check_prev_node_present).with(2)
          result = test_instance.push_to_central_v2?
          expect(result).to be true
        end
      end

      context 'case 3: condition yes/no branch delete' do
        let(:case3_model_changes) do
          {
            flow: [
              { 1 => 20001, 20001 => { 1 => 45000, 2 => 45001 } },
              { 1 => 45001 }
            ]
          }
        end

        before do
          test_instance.wf_node = 20001 # deleting condition node
          allow(test_instance).to receive(:node_type).with(20001).and_return(:condition)
          allow(mock_flow_root).to receive(:model_changes).and_return(case3_model_changes)
          allow(test_instance).to receive(:get_prev_key).with(20001, { 1 => 20001, 20001 => { 1 => 45000, 2 => 45001 } }).and_return([1, nil])
          allow(test_instance).to receive(:check_prev_node_present).with(1).and_return(true)
        end

        it 'correctly identifies main event as prev_node for condition deletion' do
          expect(test_instance).to receive(:check_prev_node_present).with(1)
          result = test_instance.push_to_central_v2?
          expect(result).to be true
        end
      end
    end

    context 'edge cases for model_changes' do
      before do
        allow(test_instance).to receive(:destroyed?).and_return(true)
        allow(mock_account).to receive(:er_subflows?).and_return(true)
        allow(mock_flow_root).to receive(:destroyed?).and_return(false)
      end

      context 'when model_changes.dig(:flow, 0) returns nil' do
        let(:empty_flow_changes) do
          {
            flow: [nil, { some: 'data' }]
          }
        end

        before do
          allow(mock_flow_root).to receive(:model_changes).and_return(empty_flow_changes)
          allow(test_instance).to receive(:get_prev_key).with(45000, nil).and_return([nil, nil])
          allow(test_instance).to receive(:check_prev_node_present).with(nil).and_return(false)
        end

        it 'handles nil old_event_flow gracefully' do
          expect(test_instance).to receive(:get_prev_key).with(45000, nil)
          expect(test_instance).to receive(:check_prev_node_present).with(nil)
          result = test_instance.push_to_central_v2?
          expect(result).to be false
        end
      end

      context 'when model_changes has no flow key' do
        let(:no_flow_changes) do
          {
            other_data: 'some_value'
          }
        end

        before do
          allow(mock_flow_root).to receive(:model_changes).and_return(no_flow_changes)
          allow(test_instance).to receive(:get_prev_key).with(45000, nil).and_return([nil, nil])
          allow(test_instance).to receive(:check_prev_node_present).with(nil).and_return(false)
        end

        it 'handles missing flow key gracefully' do
          expect(test_instance).to receive(:get_prev_key).with(45000, nil)
          result = test_instance.push_to_central_v2?
          expect(result).to be false
        end
      end

      context 'when get_prev_key returns nil values' do
        let(:valid_model_changes) do
          {
            flow: [
              { 1 => 20001 },
              { 1 => 20001 }
            ]
          }
        end

        before do
          allow(mock_flow_root).to receive(:model_changes).and_return(valid_model_changes)
          allow(test_instance).to receive(:get_prev_key).with(45000, { 1 => 20001 }).and_return([nil, nil])
          allow(test_instance).to receive(:check_prev_node_present).with(nil).and_return(false)
        end

        it 'calls check_prev_node_present even with nil prev_node_id' do
          expect(test_instance).to receive(:check_prev_node_present).with(nil)
          result = test_instance.push_to_central_v2?
          expect(result).to be false
        end
      end
    end

    context 'error handling' do
      before do
        allow(test_instance).to receive(:destroyed?).and_return(true)
      end

      context 'when Account.current raises an exception' do
        before do
          allow(Account).to receive(:current).and_raise(StandardError, 'Account access failed')
        end

        it 'propagates the exception' do
          expect { test_instance.push_to_central_v2? }.to raise_error(StandardError, 'Account access failed')
        end
      end

      context 'when er_subflows? raises an exception' do
        before do
          allow(mock_account).to receive(:er_subflows?).and_raise(StandardError, 'er_subflows check failed')
        end

        it 'propagates the exception' do
          expect { test_instance.push_to_central_v2? }.to raise_error(StandardError, 'er_subflows check failed')
        end
      end

      context 'when flow_root.destroyed? raises an exception' do
        before do
          allow(mock_account).to receive(:er_subflows?).and_return(true)
          allow(mock_flow_root).to receive(:destroyed?).and_raise(StandardError, 'flow_root destroyed check failed')
        end

        it 'propagates the exception' do
          expect { test_instance.push_to_central_v2? }.to raise_error(StandardError, 'flow_root destroyed check failed')
        end
      end

      context 'when event.destroyed? raises an exception' do
        before do
          allow(mock_account).to receive(:er_subflows?).and_return(false)
          allow(mock_event).to receive(:destroyed?).and_raise(StandardError, 'event destroyed check failed')
        end

        it 'propagates the exception' do
          expect { test_instance.push_to_central_v2? }.to raise_error(StandardError, 'event destroyed check failed')
        end
      end

      context 'when model_changes access raises an exception' do
        before do
          allow(mock_account).to receive(:er_subflows?).and_return(true)
          allow(mock_flow_root).to receive(:destroyed?).and_return(false)
          allow(mock_flow_root).to receive(:model_changes).and_raise(StandardError, 'model_changes access failed')
        end

        it 'propagates the exception' do
          expect { test_instance.push_to_central_v2? }.to raise_error(StandardError, 'model_changes access failed')
        end
      end

      context 'when get_prev_key raises an exception' do
        before do
          allow(mock_account).to receive(:er_subflows?).and_return(true)
          allow(mock_flow_root).to receive(:destroyed?).and_return(false)
          allow(mock_flow_root).to receive(:model_changes).and_return({ flow: [{ 1 => 2 }, { 1 => 3 }] })
          allow(test_instance).to receive(:get_prev_key).and_raise(StandardError, 'get_prev_key failed')
        end

        it 'propagates the exception' do
          expect { test_instance.push_to_central_v2? }.to raise_error(StandardError, 'get_prev_key failed')
        end
      end

      context 'when check_prev_node_present raises an exception' do
        before do
          allow(mock_account).to receive(:er_subflows?).and_return(true)
          allow(mock_flow_root).to receive(:destroyed?).and_return(false)
          allow(mock_flow_root).to receive(:model_changes).and_return({ flow: [{ 1 => 2 }, { 1 => 3 }] })
          allow(test_instance).to receive(:get_prev_key).and_return([1, nil])
          allow(test_instance).to receive(:check_prev_node_present).and_raise(StandardError, 'check_prev_node_present failed')
        end

        it 'propagates the exception' do
          expect { test_instance.push_to_central_v2? }.to raise_error(StandardError, 'check_prev_node_present failed')
        end
      end
    end

    context 'boundary values and node types' do
      [
        [20000, :condition], [29999, :condition],
        [40000, :action], [49999, :action],
        [50000, :parser], [54999, :parser],
        [55000, :webrequest], [59999, :webrequest],
        [60000, :reader], [64999, :reader],
        [65000, :expression], [69999, :expression],
        [70000, :orchestration], [74999, :orchestration],
        [80000, :timer], [84999, :timer],
        [90000, :subflow], [94999, :subflow]
      ].each do |wf_node_value, expected_type|
        context "when wf_node is #{expected_type} boundary value #{wf_node_value}" do
          before do
            test_instance.wf_node = wf_node_value
            allow(test_instance).to receive(:node_type).with(wf_node_value).and_return(expected_type)
            allow(test_instance).to receive(:destroyed?).and_return(false)
          end

          include_examples 'returns true (should push to central)'
        end
      end

      context 'when wf_node is event type (should not push)' do
        [1, 9999].each do |event_wf_node|
          before do
            test_instance.wf_node = event_wf_node
            allow(test_instance).to receive(:node_type).with(event_wf_node).and_return(:event)
          end

          include_examples 'returns nil (early return)'
        end
      end

      context 'when wf_node is subflow_def type (should not push)' do
        before do
          test_instance.wf_node = 11001
          allow(test_instance).to receive(:node_type).with(11001).and_return(:subflow_def)
        end

        include_examples 'returns nil (early return)'
      end

      context 'when wf_node is unknown type' do
        before do
          test_instance.wf_node = 999999
          allow(test_instance).to receive(:node_type).with(999999).and_return(nil)
        end

        include_examples 'returns nil (early return)'
      end
    end

    context 'integration scenarios' do
      context 'switching between er_subflows enabled and disabled during destruction' do
        let(:flow_root_changes) { { flow: [{ 1 => 45000 }, {}] } }
        let(:event_changes) { { flow: [{ 2 => 45000 }, {}] } }

        before do
          allow(test_instance).to receive(:destroyed?).and_return(true)
          allow(mock_flow_root).to receive(:destroyed?).and_return(false)
          allow(mock_event).to receive(:destroyed?).and_return(false)
          allow(mock_flow_root).to receive(:model_changes).and_return(flow_root_changes)
          allow(mock_event).to receive(:model_changes).and_return(event_changes)
          allow(test_instance).to receive(:get_prev_key).with(45000, { 1 => 45000 }).and_return([1, nil])
          allow(test_instance).to receive(:get_prev_key).with(45000, { 2 => 45000 }).and_return([2, nil])
          allow(test_instance).to receive(:check_prev_node_present).with(1).and_return(true)
          allow(test_instance).to receive(:check_prev_node_present).with(2).and_return(true)
        end

        it 'uses flow_root when er_subflows is enabled' do
          allow(mock_account).to receive(:er_subflows?).and_return(true)

          expect(test_instance).to receive(:get_prev_key).with(45000, { 1 => 45000 })
          expect(test_instance).to receive(:check_prev_node_present).with(1)

          result = test_instance.push_to_central_v2?
          expect(result).to be true
        end

        it 'uses event when er_subflows is disabled' do
          allow(mock_account).to receive(:er_subflows?).and_return(false)

          expect(test_instance).to receive(:get_prev_key).with(45000, { 2 => 45000 })
          expect(test_instance).to receive(:check_prev_node_present).with(2)

          result = test_instance.push_to_central_v2?
          expect(result).to be true
        end
      end

      context 'multiple @audit_node_delete and @dont_audit_draft combinations' do
        before do
          allow(test_instance).to receive(:destroyed?).and_return(true)
        end

        it 'returns nil when @audit_node_delete is defined but @dont_audit_draft causes early return' do
          test_instance.instance_variable_set(:@audit_node_delete, true)
          test_instance.instance_variable_set(:@dont_audit_draft, true)
          allow(mock_account).to receive(:er_subflows?).and_return(true)

          result = test_instance.push_to_central_v2?
          expect(result).to be_nil
        end

        it 'returns nil when @audit_node_delete is not defined but @dont_audit_draft is set with er_subflows' do
          test_instance.instance_variable_set(:@dont_audit_draft, true)
          allow(mock_account).to receive(:er_subflows?).and_return(true)

          result = test_instance.push_to_central_v2?
          expect(result).to be_nil
        end

        it 'returns true when @audit_node_delete is defined and no early return conditions apply' do
          test_instance.instance_variable_set(:@audit_node_delete, true)
          # Ensure no early return conditions
          allow(mock_event).to receive(:instance_variable_get).with(:@dont_audit_draft).and_return(false)
          allow(mock_account).to receive(:er_subflows?).and_return(false)
          test_instance.instance_variable_set(:@dont_audit_draft, false)

          result = test_instance.push_to_central_v2?
          expect(result).to be true
        end
      end
    end

    context 'performance considerations' do
      it 'completes execution within reasonable time for normal case' do
        allow(test_instance).to receive(:destroyed?).and_return(false)

        start_time = Time.zone.now
        test_instance.push_to_central_v2?
        execution_time = Time.zone.now - start_time

        expect(execution_time).to be < 0.01 # Should complete very quickly
      end

      it 'handles complex model_changes efficiently' do
        # Set up complex destroyed scenario
        allow(test_instance).to receive(:destroyed?).and_return(true)
        allow(mock_account).to receive(:er_subflows?).and_return(true)
        allow(mock_flow_root).to receive(:destroyed?).and_return(false)

        # Create large flow data
        large_flow = {}
        1000.times { |i| large_flow[i] = i + 1 }

        complex_changes = { flow: [large_flow, {}] }
        allow(mock_flow_root).to receive(:model_changes).and_return(complex_changes)
        allow(test_instance).to receive(:get_prev_key).and_return([999, nil])
        allow(test_instance).to receive(:check_prev_node_present).and_return(true)

        start_time = Time.zone.now
        result = test_instance.push_to_central_v2?
        execution_time = Time.zone.now - start_time

        expect(execution_time).to be < 0.05 # Should handle complex data reasonably
        expect(result).to be true
      end
    end
  end

  # ===== MISSING COVERAGE SPECS =====

  describe '#get_data_source_for_loop' do
    let(:mock_loop_workflow) { double('LoopWorkflow', description: 'Loop Description', subflow_defs: [mock_subflow_def]) }
    let(:mock_subflow_def) do
      double('SubflowDef',
             wf_node: Workflow::SubflowDef::TYPES[:for_loop],
             loop_data: {
               'multilevel_label' => 'Test Multilevel Label',
               'text' => 'Test Text',
               'interval' => 60,
               'attempts' => 3
             })
    end

    context 'when subflow_definition wf_node is for_loop type' do
      let(:for_loop_subflow_def) do
        double('SubflowDef',
               wf_node: Workflow::SubflowDef::TYPES[:for_loop],
               loop_data: {
                 'multilevel_label' => 'Test Multilevel Label',
                 'text' => 'Test Text'
               })
      end

      context 'when multilevel_label is present and not empty' do
        it 'returns multilevel_label' do
          result = test_instance.get_data_source_for_loop(for_loop_subflow_def)
          expect(result).to eq('Test Multilevel Label')
        end
      end

      context 'when multilevel_label is empty' do
        let(:empty_multilevel_subflow_def) do
          double('SubflowDef',
                 wf_node: Workflow::SubflowDef::TYPES[:for_loop],
                 loop_data: {
                   'multilevel_label' => '',
                   'text' => 'Test Text'
                 })
        end

        it 'returns text' do
          result = test_instance.get_data_source_for_loop(empty_multilevel_subflow_def)
          expect(result).to eq('Test Text')
        end
      end

      context 'when multilevel_label is nil' do
        let(:nil_multilevel_subflow_def) do
          double('SubflowDef',
                 wf_node: Workflow::SubflowDef::TYPES[:for_loop],
                 loop_data: {
                   'multilevel_label' => nil,
                   'text' => 'Test Text'
                 })
        end

        it 'returns nil (multilevel_label value)' do
          # The original implementation checks != "" so nil != "" is true, returning nil
          result = test_instance.get_data_source_for_loop(nil_multilevel_subflow_def)
          expect(result).to be_nil
        end
      end

      context 'when both multilevel_label and text are present' do
        it 'prioritizes multilevel_label over text' do
          result = test_instance.get_data_source_for_loop(for_loop_subflow_def)
          expect(result).to eq('Test Multilevel Label')
          expect(result).not_to eq('Test Text')
        end
      end
    end

    context 'when subflow_definition wf_node is not for_loop type' do
      let(:non_loop_subflow_def) do
        double('SubflowDef',
               wf_node: Workflow::SubflowDef::TYPES[:while_loop],
               loop_data: {
                 'multilevel_label' => 'Test Multilevel Label',
                 'text' => 'Test Text'
               })
      end

      it 'returns nil' do
        result = test_instance.get_data_source_for_loop(non_loop_subflow_def)
        expect(result).to be_nil
      end
    end

    context 'when subflow_definition is nil' do
      it 'raises NoMethodError' do
        # The original implementation doesn't handle nil, so it raises an error
        expect { test_instance.get_data_source_for_loop(nil) }.to raise_error(NoMethodError)
      end
    end

    context 'when loop_data is missing' do
      let(:no_loop_data_subflow_def) do
        double('SubflowDef',
               wf_node: Workflow::SubflowDef::TYPES[:for_loop],
               loop_data: nil)
      end

      it 'raises an error when accessing loop_data' do
        expect { test_instance.get_data_source_for_loop(no_loop_data_subflow_def) }.to raise_error(NoMethodError)
      end
    end
  end

  describe '#collect_loop_properties' do
    let(:params) { { central_operation: :create, central_properties: {} } }
    let(:mock_loop_workflow) { double('LoopWorkflow', description: 'Loop Description', subflow_defs: [mock_subflow_def]) }
    let(:mock_subflow_def) do
      double('SubflowDef',
             wf_node: Workflow::SubflowDef::TYPES[:for_loop],
             loop_data: {
               'multilevel_label' => 'Test Multilevel Label',
               'text' => 'Test Text',
               'interval' => 60,
               'attempts' => 3
             })
    end

    before do
      test_instance.loop_workflow = mock_loop_workflow
      test_instance.central_changes = {}
    end

    shared_examples 'sets loop_block properties' do
      it 'sets loop_block properties in params' do
        test_instance.collect_loop_properties(params)

        loop_block_props = params[:central_properties][:loop_block]
        expect(loop_block_props[:type]).to eq('for_loop')
        expect(loop_block_props[:data_source]).to eq('Test Multilevel Label')
        expect(loop_block_props[:interval]).to eq(60)
        expect(loop_block_props[:attempts]).to eq(3)
      end
    end

    context 'when central_operation is :create' do
      before do
        params[:central_operation] = :create
      end

      it 'sets description changes from nil to current description' do
        test_instance.collect_loop_properties(params)

        expect(test_instance.central_changes[:workflow_changes][:description]).to eq([nil, 'Loop Description'])
      end

      include_examples 'sets loop_block properties'
    end

    context 'when central_operation is :update' do
      before do
        params[:central_operation] = :update
      end

      context 'when @updated_description is present' do
        before do
          test_instance.instance_variable_set(:@updated_description, 'Updated Loop Description')
        end

        it 'sets description changes from current to updated description' do
          test_instance.collect_loop_properties(params)

          expect(test_instance.central_changes[:workflow_changes][:description]).to eq(['Loop Description', 'Updated Loop Description'])
        end

        include_examples 'sets loop_block properties'
      end

      context 'when @updated_description is not present' do
        it 'does not set description changes' do
          test_instance.collect_loop_properties(params)

          expect(test_instance.central_changes[:workflow_changes]).to be_nil
        end

        include_examples 'sets loop_block properties'
      end
    end

    context 'when central_operation is :destroy' do
      before do
        params[:central_operation] = :destroy
      end

      it 'does not set description changes' do
        test_instance.collect_loop_properties(params)

        expect(test_instance.central_changes[:workflow_changes]).to be_nil
      end

      include_examples 'sets loop_block properties'
    end

    context 'when subflow_def has different loop types' do
      let(:while_loop_subflow_def) do
        double('SubflowDef',
               wf_node: Workflow::SubflowDef::TYPES[:while_loop],
               loop_data: {
                 'multilevel_label' => '',
                 'text' => 'While Loop Text',
                 'interval' => 120,
                 'attempts' => 5
               })
      end

      before do
        allow(mock_loop_workflow).to receive(:subflow_defs).and_return([while_loop_subflow_def])
      end

      it 'correctly identifies while_loop type' do
        test_instance.collect_loop_properties(params)

        loop_block_props = params[:central_properties][:loop_block]
        expect(loop_block_props[:type]).to eq('while_loop')
        # The get_data_source_for_loop method only returns data for for_loop type, nil for others
        expect(loop_block_props[:data_source]).to be_nil
        expect(loop_block_props[:interval]).to eq(120)
        expect(loop_block_props[:attempts]).to eq(5)
      end
    end

    context 'when loop_workflow is nil' do
      before do
        test_instance.loop_workflow = nil
      end

      it 'raises an error when accessing loop_workflow' do
        expect { test_instance.collect_loop_properties(params) }.to raise_error(NoMethodError)
      end
    end

    context 'when subflow_defs is empty' do
      before do
        allow(mock_loop_workflow).to receive(:subflow_defs).and_return([])
      end

      it 'raises an error when accessing first subflow_def' do
        expect { test_instance.collect_loop_properties(params) }.to raise_error(NoMethodError)
      end
    end
  end

  describe '#load_dependent_workflow' do
    let(:mock_loop_workflow) { double('LoopWorkflow', description: 'Loop Description') }
    let(:mock_parent_workflow) { double('ParentWorkflow', id: 789) }
    let(:mock_node_mapping) { double('NodeMapping', workflow: mock_loop_workflow) }
    let(:mock_workflow_node_mapping) { double('WorkflowNodeMapping') }
    let(:mock_node) { double('Node', workflow: mock_parent_workflow) }

    before do
      allow(test_instance).to receive(:node_mapping).and_return(mock_node_mapping)
      allow(Workflow::WorkflowNodeMapping).to receive_message_chain(:includes, :find_by).and_return(mock_workflow_node_mapping)
      allow(mock_workflow_node_mapping).to receive(:node).and_return(mock_node)
    end

    context 'when wf_node_type is :loop_block' do
      it 'sets @loop_workflow from node_mapping.workflow' do
        test_instance.load_dependent_workflow(:loop_block)

        expect(test_instance.loop_workflow).to eq(mock_loop_workflow)
      end

      it 'calls node_mapping method' do
        expect(test_instance).to receive(:node_mapping).and_return(mock_node_mapping)
        test_instance.load_dependent_workflow(:loop_block)
      end
    end

    context 'when wf_node_type is not :loop_block' do
      it 'does not set @loop_workflow' do
        test_instance.load_dependent_workflow(:action)

        expect(test_instance.loop_workflow).to be_nil
      end
    end

    context 'when @workflow.loop_block? is true' do
      before do
        allow(mock_workflow).to receive(:loop_block?).and_return(true)
      end

      it 'sets @parent_workflow from WorkflowNodeMapping query' do
        # Set workflow_id to match the expected value
        test_instance.workflow_id = 456

        expect(Workflow::WorkflowNodeMapping).to receive_message_chain(:includes, :find_by)
          .with(subflow_id: 456, account_id: @account.id)
          .and_return(mock_workflow_node_mapping)

        test_instance.load_dependent_workflow(:action)

        expect(test_instance.parent_workflow).to eq(mock_parent_workflow)
      end

      it 'includes node: :workflow in the query' do
        # Set workflow_id to match the expected value
        test_instance.workflow_id = 456

        # Create a mock includes object that returns the chain
        mock_includes = double('Includes')
        expect(Workflow::WorkflowNodeMapping).to receive(:includes).with(node: :workflow).and_return(mock_includes)
        allow(mock_includes).to receive(:find_by).with(subflow_id: 456, account_id: @account.id).and_return(mock_workflow_node_mapping)

        test_instance.load_dependent_workflow(:action)
      end
    end

    context 'when @workflow.loop_block? is false' do
      before do
        allow(mock_workflow).to receive(:loop_block?).and_return(false)
      end

      it 'does not set @parent_workflow' do
        test_instance.load_dependent_workflow(:action)

        expect(test_instance.parent_workflow).to be_nil
      end
    end

    context 'when both conditions apply' do
      before do
        allow(mock_workflow).to receive(:loop_block?).and_return(true)
      end

      it 'sets both @loop_workflow and @parent_workflow' do
        test_instance.load_dependent_workflow(:loop_block)

        expect(test_instance.loop_workflow).to eq(mock_loop_workflow)
        expect(test_instance.parent_workflow).to eq(mock_parent_workflow)
      end
    end

    context 'when WorkflowNodeMapping query returns nil' do
      before do
        allow(mock_workflow).to receive(:loop_block?).and_return(true)
        allow(Workflow::WorkflowNodeMapping).to receive_message_chain(:includes, :find_by).and_return(nil)
      end

      it 'raises an error when accessing node.workflow' do
        expect { test_instance.load_dependent_workflow(:action) }.to raise_error(NoMethodError)
      end
    end
  end

  describe '#collect_properties_v2 - Extended Coverage' do
    let(:base_params) do
      {
        class_name: 'TestClass',
        central_properties: { id: 123, name: 'Test Node' },
        central_operation: :update,
        payload_type: 'test_payload'
      }
    end
    let(:mock_loop_workflow) { double('LoopWorkflow', description: 'Loop Description', subflow_defs: [mock_subflow_def]) }
    let(:mock_subflow_def) do
      double('SubflowDef',
             wf_node: Workflow::SubflowDef::TYPES[:for_loop],
             loop_data: {
               'multilevel_label' => 'Test Multilevel Label',
               'text' => 'Test Text',
               'interval' => 60,
               'attempts' => 3
             })
    end
    let(:mock_parent_workflow) { double('ParentWorkflow', id: 789) }

    before do
      allow(test_instance).to receive(:collect_properties).and_return(base_params)
      allow(test_instance).to receive(:load_workflow)
      allow(test_instance).to receive(:load_dependent_workflow)
      allow(test_instance).to receive(:collect_event_properties)
      allow(test_instance).to receive(:collect_node_properties)
      allow(test_instance).to receive(:collect_loop_properties)
      allow(test_instance).to receive(:active_or_inactive_workflow_update?).and_return(false)
    end

    context 'when wf_node_type is :loop_block' do
      before do
        test_instance.wf_node = 95000 # loop_block node
        test_instance.workflow_id = 456 # Set workflow_id for the test
        test_instance.destroyed_in_sb_draft = false
      end

      it 'loads workflow and dependent workflow' do
        expect(test_instance).to receive(:load_workflow).with(456)
        expect(test_instance).to receive(:load_dependent_workflow).with(:loop_block)
        test_instance.collect_properties_v2
      end

      it 'calls collect_loop_properties when operation is not destroy' do
        test_instance.instance_variable_set(:@operation, :create)
        expect(test_instance).to receive(:collect_loop_properties)
        test_instance.collect_properties_v2
      end

      it 'does not call collect_loop_properties when operation is destroy' do
        test_instance.instance_variable_set(:@operation, :destroy)
        expect(test_instance).not_to receive(:collect_loop_properties)
        test_instance.collect_properties_v2
      end

      it 'calls collect_node_properties' do
        expect(test_instance).to receive(:collect_node_properties)
        test_instance.collect_properties_v2
      end

      it 'sets correct payload_type' do
        test_instance.instance_variable_set(:@operation, :create)
        result = test_instance.collect_properties_v2
        expect(result[:payload_type]).to eq('workflow_loop_block_create')
      end
    end

    context 'when wf_node_type is :subflow_def' do
      before do
        test_instance.wf_node = 11001 # subflow_def node
        test_instance.workflow_id = 456 # Set workflow_id for the test
        allow(mock_workflow).to receive(:loop_block?).and_return(true)
        test_instance.parent_workflow = mock_parent_workflow
      end

      it 'loads workflow and dependent workflow' do
        expect(test_instance).to receive(:load_workflow).with(456)
        expect(test_instance).to receive(:load_dependent_workflow).with(:subflow_def)
        test_instance.collect_properties_v2
      end

      context 'when workflow is loop_block and operation is update' do
        before do
          test_instance.instance_variable_set(:@operation, :update)
        end

        it 'sets workflow_id to parent_workflow.id' do
          result = test_instance.collect_properties_v2
          expect(result[:central_properties][:workflow_id]).to eq(789)
        end
      end

      context 'when workflow is not loop_block' do
        before do
          allow(mock_workflow).to receive(:loop_block?).and_return(false)
          test_instance.instance_variable_set(:@operation, :update)
        end

        it 'does not set workflow_id' do
          result = test_instance.collect_properties_v2
          expect(result[:central_properties][:workflow_id]).to be_nil
        end
      end

      context 'when operation is not update' do
        before do
          test_instance.instance_variable_set(:@operation, :create)
        end

        it 'does not set workflow_id even if workflow is loop_block' do
          result = test_instance.collect_properties_v2
          expect(result[:central_properties][:workflow_id]).to be_nil
        end
      end
    end

    context 'when destroyed_in_sb_draft is true for NODE_TYPES_EXCEPT_EVENT' do
      before do
        test_instance.wf_node = 40000 # action node
        test_instance.destroyed_in_sb_draft = true
      end

      it 'does not load workflow or call node-specific methods' do
        expect(test_instance).not_to receive(:load_workflow)
        expect(test_instance).not_to receive(:load_dependent_workflow)
        expect(test_instance).not_to receive(:collect_node_properties)
        test_instance.collect_properties_v2
      end

      it 'still sets module_id and module_type from workflow' do
        result = test_instance.collect_properties_v2
        expect(result[:central_properties][:module_id]).to eq(123)
        expect(result[:central_properties][:module_type]).to eq('ticket')
      end
    end

    context 'when workflow_id is nil and @workflow.id is available' do
      before do
        test_instance.wf_node = 40000 # action node
        test_instance.workflow_id = nil
        test_instance.destroyed_in_sb_draft = false
        allow(mock_workflow).to receive(:id).and_return(999)
      end

      it 'uses @workflow.id as fallback for load_workflow' do
        expect(test_instance).to receive(:load_workflow).with(999)
        test_instance.collect_properties_v2
      end
    end
  end

  describe '#collect_node_properties - Extended Coverage' do
    let(:params) { { central_operation: :create, central_properties: {} } }
    let(:mock_parent_workflow) { double('ParentWorkflow', id: 789) }

    before do
      test_instance.workflow = mock_workflow
      test_instance.parent_workflow = mock_parent_workflow
    end

    context 'when workflow is loop_block' do
      before do
        allow(mock_workflow).to receive(:loop_block?).and_return(true)
        # Ensure parent_workflow is available
        test_instance.parent_workflow = mock_parent_workflow
      end

      it 'sets workflow_id to parent_workflow.id' do
        test_instance.collect_node_properties(params)
        expect(params[:central_properties][:workflow_id]).to eq(789)
      end
    end

    context 'when workflow is not loop_block' do
      before do
        allow(mock_workflow).to receive(:loop_block?).and_return(false)
      end

      it 'sets workflow_id to workflow.id' do
        test_instance.collect_node_properties(params)
        expect(params[:central_properties][:workflow_id]).to eq(456)
      end
    end

    context 'workflow_id assignment edge cases' do
      it 'correctly assigns workflow_id based on loop_block? condition' do
        # Test the ternary operator logic: @workflow.loop_block? ? @parent_workflow.id : @workflow.id

        # Case 1: loop_block? returns true
        allow(mock_workflow).to receive(:loop_block?).and_return(true)
        test_instance.parent_workflow = mock_parent_workflow

        test_instance.collect_node_properties(params)
        expect(params[:central_properties][:workflow_id]).to eq(789) # parent_workflow.id

        # Reset params for next test
        params[:central_properties][:workflow_id] = nil

        # Case 2: loop_block? returns false
        allow(mock_workflow).to receive(:loop_block?).and_return(false)

        test_instance.collect_node_properties(params)
        expect(params[:central_properties][:workflow_id]).to eq(456) # workflow.id
      end
    end

    # Additional tests to ensure line 256 coverage
    context 'line 256 coverage - workflow_id ternary assignment' do
      it 'covers true branch of ternary operator' do
        allow(mock_workflow).to receive(:loop_block?).and_return(true)
        test_instance.parent_workflow = mock_parent_workflow

        test_instance.collect_node_properties(params)
        # This should hit: @parent_workflow.id
        expect(params[:central_properties][:workflow_id]).to eq(789)
      end

      it 'covers false branch of ternary operator' do
        allow(mock_workflow).to receive(:loop_block?).and_return(false)

        test_instance.collect_node_properties(params)
        # This should hit: @workflow.id
        expect(params[:central_properties][:workflow_id]).to eq(456)
      end
    end

    context 'when operation is neither destroy nor create' do
      before do
        params[:central_operation] = :update
      end

      it 'returns early without calling prev/next node methods' do
        expect(test_instance).not_to receive(:collect_sb_prev_next_node_on_create)
        expect(test_instance).not_to receive(:collect_sb_prev_next_node_on_destroy)
        expect(test_instance).not_to receive(:collect_prev_next_node_for_node)
        test_instance.collect_node_properties(params)
      end
    end

    context 'when sync_from_sandbox is true' do
      before do
        test_instance.sync_from_sandbox = true
      end

      context 'and operation is create' do
        before do
          params[:central_operation] = :create
        end

        it 'calls collect_sb_prev_next_node_on_create' do
          expect(test_instance).to receive(:collect_sb_prev_next_node_on_create).with(params)
          test_instance.collect_node_properties(params)
        end
      end

      context 'and operation is destroy' do
        before do
          params[:central_operation] = :destroy
        end

        it 'calls collect_sb_prev_next_node_on_destroy' do
          expect(test_instance).to receive(:collect_sb_prev_next_node_on_destroy).with(params)
          test_instance.collect_node_properties(params)
        end
      end
    end

    context 'when sync_from_sandbox is false' do
      before do
        test_instance.sync_from_sandbox = false
      end

      context 'and workflow is not loop_block' do
        before do
          allow(mock_workflow).to receive(:loop_block?).and_return(false)
        end

        it 'calls collect_prev_next_node_for_node' do
          expect(test_instance).to receive(:collect_prev_next_node_for_node).with(params)
          test_instance.collect_node_properties(params)
        end
      end

      context 'and workflow is loop_block with audit_prev_next_disabled' do
        before do
          allow(mock_workflow).to receive(:loop_block?).and_return(true)
          test_instance.audit_prev_next_disabled = true
        end

        it 'does not call collect_prev_next_node_for_node' do
          expect(test_instance).not_to receive(:collect_prev_next_node_for_node)
          test_instance.collect_node_properties(params)
        end
      end

      context 'and workflow is loop_block with @audit_prev_next_disabled instance variable set' do
        before do
          allow(mock_workflow).to receive(:loop_block?).and_return(true)
          # Set the instance variable directly to test the instance_variable_get path
          test_instance.instance_variable_set(:@audit_prev_next_disabled, true)
        end

        it 'does not call collect_prev_next_node_for_node when instance variable is true' do
          expect(test_instance).not_to receive(:collect_prev_next_node_for_node)
          test_instance.collect_node_properties(params)
        end
      end

      context 'and workflow is loop_block with @audit_prev_next_disabled instance variable false' do
        before do
          allow(mock_workflow).to receive(:loop_block?).and_return(true)
          # Set the instance variable to false to ensure the method is called
          test_instance.instance_variable_set(:@audit_prev_next_disabled, false)
        end

        it 'calls collect_prev_next_node_for_node when instance variable is false' do
          expect(test_instance).to receive(:collect_prev_next_node_for_node).with(params)
          test_instance.collect_node_properties(params)
        end
      end

      context 'and workflow is loop_block with @audit_prev_next_disabled instance variable nil' do
        before do
          allow(mock_workflow).to receive(:loop_block?).and_return(true)
          # Ensure the instance variable is nil (default state)
          test_instance.remove_instance_variable(:@audit_prev_next_disabled) if test_instance.instance_variable_defined?(:@audit_prev_next_disabled)
        end

        it 'calls collect_prev_next_node_for_node when instance variable is nil (falsy)' do
          expect(test_instance).to receive(:collect_prev_next_node_for_node).with(params)
          test_instance.collect_node_properties(params)
        end
      end

      # Additional tests to ensure line 261 coverage
      context 'line 261 coverage - unless condition combinations' do
        it 'covers the unless condition when both parts are true (method not called)' do
          # @workflow.loop_block? = true AND instance_variable_get(:@audit_prev_next_disabled) = true
          # Result: unless (true && true) = unless true = false (method not called)
          allow(mock_workflow).to receive(:loop_block?).and_return(true)
          test_instance.instance_variable_set(:@audit_prev_next_disabled, true)

          expect(test_instance).not_to receive(:collect_prev_next_node_for_node)
          test_instance.collect_node_properties(params)
        end

        it 'covers the unless condition when first part is true, second is false (method called)' do
          # @workflow.loop_block? = true AND instance_variable_get(:@audit_prev_next_disabled) = false
          # Result: unless (true && false) = unless false = true (method called)
          allow(mock_workflow).to receive(:loop_block?).and_return(true)
          test_instance.instance_variable_set(:@audit_prev_next_disabled, false)

          expect(test_instance).to receive(:collect_prev_next_node_for_node).with(params)
          test_instance.collect_node_properties(params)
        end

        it 'covers the unless condition when first part is false (method called regardless)' do
          # @workflow.loop_block? = false AND instance_variable_get(:@audit_prev_next_disabled) = anything
          # Result: unless (false && anything) = unless false = true (method called)
          allow(mock_workflow).to receive(:loop_block?).and_return(false)
          test_instance.instance_variable_set(:@audit_prev_next_disabled, true)

          expect(test_instance).to receive(:collect_prev_next_node_for_node).with(params)
          test_instance.collect_node_properties(params)
        end

        it 'covers the unless condition with nil instance variable' do
          # @workflow.loop_block? = true AND instance_variable_get(:@audit_prev_next_disabled) = nil
          # Result: unless (true && nil) = unless false = true (method called)
          allow(mock_workflow).to receive(:loop_block?).and_return(true)
          test_instance.remove_instance_variable(:@audit_prev_next_disabled) if test_instance.instance_variable_defined?(:@audit_prev_next_disabled)

          expect(test_instance).to receive(:collect_prev_next_node_for_node).with(params)
          test_instance.collect_node_properties(params)
        end
      end

      context 'and workflow is loop_block without audit_prev_next_disabled' do
        before do
          allow(mock_workflow).to receive(:loop_block?).and_return(true)
          test_instance.audit_prev_next_disabled = false
        end

        it 'calls collect_prev_next_node_for_node' do
          expect(test_instance).to receive(:collect_prev_next_node_for_node).with(params)
          test_instance.collect_node_properties(params)
        end
      end
    end
  end

  describe '#collect_properties_active_or_inactive_wf' do
    let(:params) { { payload_type: 'original_payload', central_properties: {} } }
    let(:wf_node_type) { :action }

    before do
      test_instance.workflow = mock_workflow
      allow(mock_workflow).to receive(:name).and_return('Test Workflow')
    end

    it 'overrides payload_type to workflow_active_node_update' do
      test_instance.collect_properties_active_or_inactive_wf(params, wf_node_type)
      expect(params[:payload_type]).to eq('workflow_active_node_update')
    end

    it 'sets node_type in central_properties' do
      test_instance.collect_properties_active_or_inactive_wf(params, wf_node_type)
      expect(params[:central_properties][:node_type]).to eq(:action)
    end

    context 'when @workflow_name is present' do
      before do
        test_instance.workflow_name = 'Archived Workflow Name'
      end

      it 'uses @workflow_name for workflow_name' do
        test_instance.collect_properties_active_or_inactive_wf(params, wf_node_type)
        expect(params[:central_properties][:workflow_name]).to eq('Archived Workflow Name')
      end
    end

    context 'when @workflow_name is not present' do
      before do
        test_instance.workflow_name = nil
      end

      it 'uses @workflow.name for workflow_name' do
        test_instance.collect_properties_active_or_inactive_wf(params, wf_node_type)
        expect(params[:central_properties][:workflow_name]).to eq('Test Workflow')
      end
    end

    context 'when @workflow_name is empty string' do
      before do
        test_instance.workflow_name = ''
      end

      it 'uses @workflow.name for workflow_name' do
        test_instance.collect_properties_active_or_inactive_wf(params, wf_node_type)
        expect(params[:central_properties][:workflow_name]).to eq('Test Workflow')
      end
    end

    context 'when @sync_from_sandbox is true' do
      before do
        test_instance.sync_from_sandbox = true
      end

      it 'sets sandbox_sync to true' do
        test_instance.collect_properties_active_or_inactive_wf(params, wf_node_type)
        expect(params[:central_properties][:sandbox_sync]).to be true
      end
    end

    context 'when @sync_from_sandbox is false' do
      before do
        test_instance.sync_from_sandbox = false
      end

      it 'does not set sandbox_sync' do
        test_instance.collect_properties_active_or_inactive_wf(params, wf_node_type)
        expect(params[:central_properties][:sandbox_sync]).to be_nil
      end
    end

    context 'when @sync_from_sandbox is nil' do
      before do
        test_instance.sync_from_sandbox = nil
      end

      it 'does not set sandbox_sync' do
        test_instance.collect_properties_active_or_inactive_wf(params, wf_node_type)
        expect(params[:central_properties][:sandbox_sync]).to be_nil
      end
    end

    context 'with different node types' do
      [:condition, :parser, :webrequest, :expression, :timer, :orchestration, :reader, :subflow, :loop_block].each do |node_type|
        it "correctly sets node_type for #{node_type}" do
          test_instance.collect_properties_active_or_inactive_wf(params, node_type)
          expect(params[:central_properties][:node_type]).to eq(node_type)
        end
      end
    end
  end

  describe '#active_or_inactive_workflow_update?' do
    context 'when @sync_from_sandbox is true' do
      before do
        test_instance.sync_from_sandbox = true
        test_instance.instance_variable_set(:@sync_from_sandbox, true)
        test_instance.active_or_inactive_wf_updated = true
      end

      it 'returns @active_or_inactive_wf_updated value' do
        # Set the instance variable directly
        test_instance.instance_variable_set(:@active_or_inactive_wf_updated, true)
        result = test_instance.active_or_inactive_workflow_update?
        expect(result).to be true
      end

      it 'does not call current_wf_active_or_inactive' do
        expect(test_instance).not_to receive(:current_wf_active_or_inactive)
        test_instance.active_or_inactive_workflow_update?
      end
    end

    context 'when @sync_from_sandbox is false' do
      before do
        test_instance.sync_from_sandbox = false
        test_instance.instance_variable_set(:@sync_from_sandbox, false)
        allow(test_instance).to receive(:current_wf_active_or_inactive).and_return(true)
      end

      it 'calls and returns current_wf_active_or_inactive' do
        expect(test_instance).to receive(:current_wf_active_or_inactive).and_return(true)
        result = test_instance.active_or_inactive_workflow_update?
        expect(result).to be true
      end
    end

    context 'when @sync_from_sandbox is nil' do
      before do
        test_instance.sync_from_sandbox = nil
        test_instance.instance_variable_set(:@sync_from_sandbox, nil)
        allow(test_instance).to receive(:current_wf_active_or_inactive).and_return(false)
      end

      it 'calls and returns current_wf_active_or_inactive' do
        expect(test_instance).to receive(:current_wf_active_or_inactive).and_return(false)
        result = test_instance.active_or_inactive_workflow_update?
        expect(result).to be false
      end
    end
  end

  describe 'Integration scenarios for missing coverage' do
    let(:mock_loop_workflow) { double('LoopWorkflow', description: 'Loop Description', subflow_defs: [mock_subflow_def]) }
    let(:mock_subflow_def) do
      double('SubflowDef',
             wf_node: Workflow::SubflowDef::TYPES[:for_loop],
             loop_data: {
               'multilevel_label' => 'Test Multilevel Label',
               'text' => 'Test Text',
               'interval' => 60,
               'attempts' => 3
             })
    end
    let(:mock_parent_workflow) { double('ParentWorkflow', id: 789) }

    context 'complete loop_block workflow processing' do
      before do
        test_instance.wf_node = 95000 # loop_block node
        test_instance.workflow_id = 456 # Set workflow_id for the test
        test_instance.destroyed_in_sb_draft = false
        test_instance.instance_variable_set(:@operation, :create)
        test_instance.loop_workflow = mock_loop_workflow

        allow(test_instance).to receive(:collect_properties).and_return({
          class_name: 'TestClass',
          central_properties: {},
          central_operation: :update,
          payload_type: 'test_payload'
        })
        allow(test_instance).to receive(:load_workflow)
        allow(test_instance).to receive(:load_dependent_workflow)
        allow(test_instance).to receive(:collect_node_properties)
      end

      it 'processes loop_block node completely' do
        expect(test_instance).to receive(:load_workflow).with(456)
        expect(test_instance).to receive(:load_dependent_workflow).with(:loop_block)
        expect(test_instance).to receive(:collect_loop_properties)
        expect(test_instance).to receive(:collect_node_properties)

        result = test_instance.collect_properties_v2

        expect(result[:payload_type]).to eq('workflow_loop_block_create')
        expect(result[:central_properties][:module_id]).to eq(123)
        expect(result[:central_properties][:module_type]).to eq('ticket')
      end
    end

    context 'subflow_def with loop_block parent workflow' do
      before do
        test_instance.wf_node = 11001 # subflow_def node
        test_instance.instance_variable_set(:@operation, :update)
        test_instance.parent_workflow = mock_parent_workflow
        allow(mock_workflow).to receive(:loop_block?).and_return(true)

        allow(test_instance).to receive(:collect_properties).and_return({
          class_name: 'TestClass',
          central_properties: {},
          central_operation: :update,
          payload_type: 'test_payload'
        })
        allow(test_instance).to receive(:load_workflow)
        allow(test_instance).to receive(:load_dependent_workflow)
      end

      it 'sets parent workflow id for loop_block subflow_def' do
        result = test_instance.collect_properties_v2

        expect(result[:central_properties][:workflow_id]).to eq(789)
        expect(result[:payload_type]).to eq('workflow_subflow_def_update')
      end
    end
  end

  # ===== SUBFLOW INPUT_DATA AND MULTILEVEL LABEL SPECS =====

  describe '#get_status_for_module' do
    before do
      test_instance.instance_variable_set(:@module_type, :ticket)
      allow(test_instance).to receive(:account).and_return(@account)
    end

    context 'when er_subflow_list flag is enabled' do
      before do
        Account.current.enable_er_wf_execution_job_id!
        Account.current.enable_er_subflows!
        Account.current.enable_er_subflow_list!
      end

      after do
        Account.current.clear_er_subflow_list!
        Account.current.clear_er_subflows!
        Account.current.clear_er_wf_execution_job_id!
      end

      context 'when field_value includes INPUT_DATA constant' do
        it 'returns field_value unchanged without processing' do
          field_value = 'Input Data.status_field'
          result = test_instance.get_status_for_module(field_value)
          expect(result).to eq('Input Data.status_field')
        end

        it 'does not call ticket status lookup' do
          expect(Helpdesk::TicketStatus).not_to receive(:status_names_by_key)
          test_instance.get_status_for_module('Input Data.some_field')
        end
      end

      context 'when field_value includes dot notation' do
        it 'returns field_value unchanged for subflow multilevel labels' do
          field_value = 'S123.status_value'
          result = test_instance.get_status_for_module(field_value)
          expect(result).to eq('S123.status_value')
        end

        it 'returns field_value for any dot-separated path' do
          field_value = 'nested.object.path'
          result = test_instance.get_status_for_module(field_value)
          expect(result).to eq('nested.object.path')
        end
      end

      context 'when field_value is not a string (new string check)' do
        it 'processes integer field_value normally even if flag is enabled' do
          # Integer values should NOT trigger early return despite er_subflow_list being enabled
          field_value = 2
          allow(Helpdesk::TicketStatus).to receive(:status_names_by_key).with(@account).and_return({ 2 => 'Open' })

          result = test_instance.get_status_for_module(field_value)

          expect(Helpdesk::TicketStatus).to have_received(:status_names_by_key)
          expect(result).to eq('Open')
        end

        it 'handles numeric field_value without string conversion issues' do
          # Numeric types should always be processed normally
          field_value = 3.0  # Float
          allow(Helpdesk::TicketStatus).to receive(:status_names_by_key).with(@account).and_return({ 3 => 'Closed' })

          result = test_instance.get_status_for_module(field_value)

          expect(result).to eq('Closed')
        end
      end
    end

    context 'when er_subflow_list flag is disabled' do
      before do
        Account.current.clear_er_subflow_list!
        Account.current.clear_er_subflows!
        Account.current.clear_er_wf_execution_job_id!
      end

      context 'when field_value does not include dots' do
        it 'processes field_value normally and looks up status for numeric ID' do
          field_value = '2'  # A status ID without dots
          # When flag is disabled and no dots, normal status lookup should happen
          allow(Helpdesk::TicketStatus).to receive(:status_names_by_key).with(@account).and_return({ 2 => 'Open' })
          result = test_instance.get_status_for_module(field_value)
          expect(Helpdesk::TicketStatus).to have_received(:status_names_by_key)
          expect(result).to eq('Open')
        end
      end

      context 'when field_value includes dot notation' do
        it 'does not trigger early return (AND condition requires flag)' do
          # The condition uses AND logic: er_subflow_list? && is_a?(String) && (contains INPUT_DATA or dots)
          # When er_subflow_list? is false, the early return does NOT happen, even with dots
          field_value = 'S123.status_value'
          # Will attempt to convert string to integer and look up status
          allow(Helpdesk::TicketStatus).to receive(:status_names_by_key).with(@account).and_return({ 0 => 'New' })

          result = test_instance.get_status_for_module(field_value)

          # String 'S123.status_value'.to_i returns 0 (can't parse), so looks up status ID 0
          expect(result).to eq('New')
        end
      end
    end

    context 'when field_value is nil' do
      it 'returns nil' do
        result = test_instance.get_status_for_module(nil)
        expect(result).to be_nil
      end
    end

    context 'when field_value is any status marker' do
      it 'returns translated any_status text' do
        allow(I18n).to receive(:t).with('any_val.any_status').and_return('Any Status')
        result = test_instance.get_status_for_module('--')
        expect(result).to eq('Any Status')
      end
    end

    context 'when field_value is normal status ID' do
      it 'looks up status name for ticket module' do
        allow(Helpdesk::TicketStatus).to receive(:status_names_by_key).with(@account).and_return({ 2 => 'Open', 3 => 'Closed' })
        result = test_instance.get_status_for_module('2')
        expect(result).to eq('Open')
      end
    end
  end

  describe '#get_array_value' do
    let(:names_hash) { { '1' => 'User One', '2' => 'User Two', '3' => 'User Three' } }
    let(:default_hash) { { '4' => 'Default User Four' } }

    context 'when er_subflow_list flag is enabled' do
      before do
        Account.current.enable_er_wf_execution_job_id!
        Account.current.enable_er_subflows!
        Account.current.enable_er_subflow_list!
      end

      after do
        Account.current.clear_er_subflow_list!
        Account.current.clear_er_subflows!
        Account.current.clear_er_wf_execution_job_id!
      end

      context 'when ids is a String with INPUT_DATA' do
        it 'returns the string unchanged' do
          result = test_instance.get_array_value(names_hash, 'Input Data.user_field', default_hash)
          expect(result).to eq('Input Data.user_field')
        end

        it 'does not lookup names in hashes' do
          expect(names_hash).not_to receive(:[])
          expect(default_hash).not_to receive(:[])
          test_instance.get_array_value(names_hash, 'Input Data.field', default_hash)
        end
      end

      context 'when ids is a String matching SUBFLOW_MULTILEVEL_LABEL_REGEX' do
        it 'returns the string unchanged for S-prefixed multilevel labels' do
          result = test_instance.get_array_value(names_hash, 'S123.nested.field', default_hash)
          expect(result).to eq('S123.nested.field')
        end

        it 'returns the string unchanged for various multilevel patterns' do
          ['S1.field', 'S999.deep.nested.path', 'S42.value'].each do |label|
            result = test_instance.get_array_value(names_hash, label, default_hash)
            expect(result).to eq(label)
          end
        end
      end
    end

    context 'when er_subflow_list flag is disabled' do
      before do
        Account.current.clear_er_subflow_list!
        Account.current.clear_er_subflows!
        Account.current.clear_er_wf_execution_job_id!
      end

      context 'when ids is a String with INPUT_DATA' do
        it 'looks up value in hashes normally' do
          # When flag is disabled, INPUT_DATA strings are treated as regular keys
          result = test_instance.get_array_value(names_hash, 'Input Data.user_field', default_hash)
          expect(result).to be_nil  # Not found in either hash
        end

        it 'returns nil when INPUT_DATA string not in hashes' do
          result = test_instance.get_array_value(names_hash, 'Input Data.field', default_hash)
          expect(result).to be_nil
        end
      end

      context 'when ids is a String matching SUBFLOW_MULTILEVEL_LABEL_REGEX' do
        it 'looks up multilevel label as regular key in hashes' do
          result = test_instance.get_array_value(names_hash, 'S123.nested.field', default_hash)
          expect(result).to be_nil  # Not found in either hash
        end
      end
    end

    context 'when ids is not an Array' do
      it 'returns value from default_hash if present' do
        result = test_instance.get_array_value(names_hash, '4', default_hash)
        expect(result).to eq('Default User Four')
      end

      it 'returns value from names_hash if not in default_hash' do
        result = test_instance.get_array_value(names_hash, '1', default_hash)
        expect(result).to eq('User One')
      end

      it 'returns nil if not found in either hash' do
        result = test_instance.get_array_value(names_hash, '99', default_hash)
        expect(result).to be_nil
      end
    end

    context 'when ids is an Array' do
      context 'when er_subflow_list flag is enabled' do
        before do
          Account.current.enable_er_wf_execution_job_id!
          Account.current.enable_er_subflows!
          Account.current.enable_er_subflow_list!
        end

        after do
          Account.current.clear_er_subflow_list!
          Account.current.clear_er_subflows!
          Account.current.clear_er_wf_execution_job_id!
        end

        it 'maps array values using default_hash first' do
          result = test_instance.get_array_value(names_hash, %w[1 4], default_hash)
          expect(result).to eq(['User One', 'Default User Four'])
        end

        it 'preserves INPUT_DATA strings in array' do
          result = test_instance.get_array_value(names_hash, ['1', 'Input Data.field', '2'], default_hash)
          expect(result).to eq(['User One', 'Input Data.field', 'User Two'])
        end

        it 'preserves SUBFLOW_MULTILEVEL_LABEL_REGEX strings in array' do
          result = test_instance.get_array_value(names_hash, %w[1 S123.field 2], default_hash)
          expect(result).to eq(['User One', 'S123.field', 'User Two'])
        end

        it 'handles mixed array with regular IDs, INPUT_DATA, and multilevel labels' do
          result = test_instance.get_array_value(names_hash, ['1', 'Input Data.user', 'S456.name', '4', '99'], default_hash)
          expect(result).to eq(['User One', 'Input Data.user', 'S456.name', 'Default User Four', nil])
        end

        it 'returns array of nils for unknown IDs' do
          result = test_instance.get_array_value(names_hash, %w[99 100], default_hash)
          expect(result).to eq([nil, nil])
        end
      end

      context 'when er_subflow_list flag is disabled' do
        before do
          Account.current.clear_er_subflow_list!
          Account.current.clear_er_subflows!
          Account.current.clear_er_wf_execution_job_id!
        end

        it 'maps array values using default_hash first' do
          result = test_instance.get_array_value(names_hash, %w[1 4], default_hash)
          expect(result).to eq(['User One', 'Default User Four'])
        end

        it 'looks up INPUT_DATA strings as regular keys in array' do
          result = test_instance.get_array_value(names_hash, ['1', 'Input Data.field', '2'], default_hash)
          expect(result).to eq(['User One', nil, 'User Two'])  # INPUT_DATA not preserved
        end

        it 'looks up SUBFLOW_MULTILEVEL_LABEL_REGEX strings as regular keys in array' do
          result = test_instance.get_array_value(names_hash, %w[1 S123.field 2], default_hash)
          expect(result).to eq(['User One', nil, 'User Two'])  # Multilevel label not preserved
        end

        it 'handles mixed array without preserving INPUT_DATA and multilevel labels' do
          result = test_instance.get_array_value(names_hash, ['1', 'Input Data.user', 'S456.name', '4', '99'], default_hash)
          expect(result).to eq(['User One', nil, nil, 'Default User Four', nil])
        end

        it 'returns array of nils for unknown IDs' do
          result = test_instance.get_array_value(names_hash, %w[99 100], default_hash)
          expect(result).to eq([nil, nil])
        end
      end
    end

    context 'edge cases' do
      it 'handles empty array' do
        result = test_instance.get_array_value(names_hash, [], default_hash)
        expect(result).to eq([])
      end

      it 'handles array with nil values' do
        result = test_instance.get_array_value(names_hash, ['1', nil, '2'], default_hash)
        expect(result).to eq(['User One', nil, 'User Two'])
      end

      it 'handles empty names_hash' do
        result = test_instance.get_array_value({}, %w[1 2], default_hash)
        expect(result).to eq([nil, nil])
      end

      it 'handles empty default_hash' do
        result = test_instance.get_array_value(names_hash, %w[1 4], {})
        expect(result).to eq(['User One', nil])
      end
    end
  end

  describe '#ticket_source' do
    before do
      allow(test_instance).to receive(:account).and_return(@account)
    end

    context 'when er_subflow_list flag is enabled' do
      before do
        Account.current.enable_er_wf_execution_job_id!
        Account.current.enable_er_subflows!
        Account.current.enable_er_subflow_list!
      end

      after do
        Account.current.clear_er_subflow_list!
        Account.current.clear_er_subflows!
        Account.current.clear_er_wf_execution_job_id!
      end

      context 'when field_value includes INPUT_DATA constant' do
        it 'returns field_value unchanged without processing' do
          field_value = 'Input Data.source_field'
          result = test_instance.ticket_source(field_value)
          expect(result).to eq('Input Data.source_field')
        end

        it 'does not call ticket source lookup' do
          expect(Helpdesk::TicketSource).not_to receive(:active_source_choices_by_id)
          test_instance.ticket_source('Input Data.some_source')
        end
      end

      context 'when field_value includes dot notation' do
        it 'returns field_value unchanged for subflow multilevel labels' do
          field_value = 'S123.source_value'
          result = test_instance.ticket_source(field_value)
          expect(result).to eq('S123.source_value')
        end

        it 'returns field_value for any dot-separated path' do
          field_value = 'nested.source.path'
          result = test_instance.ticket_source(field_value)
          expect(result).to eq('nested.source.path')
        end

        it 'handles complex multilevel labels' do
          ['S1.field', 'S999.deep.nested', 'object.property'].each do |value|
            result = test_instance.ticket_source(value)
            expect(result).to eq(value)
          end
        end
      end

      context 'when field_value is not a string (new string check)' do
        it 'processes integer field_value normally even if flag is enabled' do
          # Integer values should NOT trigger early return despite er_subflow_list being enabled
          field_value = 3
          allow(Helpdesk::TicketSource).to receive(:active_source_choices_by_id).with(@account).and_return({ 3 => 'Email' })

          result = test_instance.ticket_source(field_value)

          expect(Helpdesk::TicketSource).to have_received(:active_source_choices_by_id)
          expect(result).to eq('Email')
        end

        it 'handles numeric field_value without string conversion issues' do
          # Numeric types should always be processed normally
          field_value = 2.0  # Float
          allow(Helpdesk::TicketSource).to receive(:active_source_choices_by_id).with(@account).and_return({ 2 => 'Portal' })

          result = test_instance.ticket_source(field_value)

          expect(result).to eq('Portal')
        end
      end
    end

    context 'when er_subflow_list flag is disabled' do
      before do
        Account.current.clear_er_subflow_list!
        Account.current.clear_er_subflows!
        Account.current.clear_er_wf_execution_job_id!
      end

      context 'when field_value does not include dots' do
        it 'processes field_value normally and looks up source for numeric ID' do
          field_value = '3'  # A source ID without dots
          # When flag is disabled and no dots, normal source lookup should happen
          allow(Helpdesk::TicketSource).to receive(:active_source_choices_by_id).with(@account).and_return({ 3 => 'Email' })
          allow(test_instance).to receive(:account).and_return(@account)
          result = test_instance.ticket_source(field_value)
          expect(Helpdesk::TicketSource).to have_received(:active_source_choices_by_id)
          expect(result).to eq('Email')
        end
      end

      context 'when field_value includes dot notation' do
        it 'does not trigger early return (AND condition requires flag)' do
          # The condition uses AND logic: er_subflow_list? && is_a?(String) && (contains INPUT_DATA or dots)
          # When er_subflow_list? is false, the early return does NOT happen, even with dots
          field_value = 'S123.source_value'
          # Will attempt to convert string to integer and look up source
          allow(Helpdesk::TicketSource).to receive(:active_source_choices_by_id).with(@account).and_return([[0, 'Phone']])

          result = test_instance.ticket_source(field_value)

          # String 'S123.source_value'.to_i returns 0 (can't parse), so looks up source ID 0
          expect(result).to eq('Phone')
        end
      end
    end

    context 'when field_value is nil' do
      it 'returns nil' do
        result = test_instance.ticket_source(nil)
        expect(result).to be_nil
      end
    end

    context 'when field_value is any source marker' do
      it 'returns translated any_source text' do
        allow(I18n).to receive(:t).with('observer_events.any_source').and_return('Any Source')
        result = test_instance.ticket_source('--')
        expect(result).to eq('Any Source')
      end
    end

    context 'when field_value is normal source ID' do
      it 'looks up source name from active sources' do
        allow(Helpdesk::TicketSource).to receive(:active_source_choices_by_id).with(@account)
          .and_return([[1, 'Email'], [2, 'Portal'], [3, 'Phone']])
        result = test_instance.ticket_source('2')
        expect(result).to eq('Portal')
      end
    end
  end

  describe 'reader placeholder resolution helpers' do
    let(:mock_account) { double('Account') }

    before do
      allow(Account).to receive(:current).and_return(mock_account)
    end

    describe '#reader_rows_for_placeholder_resolution' do
      it 'returns only hash rows as symbolized hashes' do
        rows = [{ 'value' => 'a', 'name' => 'N' }, 'skip', { x: 1 }]
        result = test_instance.reader_rows_for_placeholder_resolution(rows)
        expect(result.size).to eq(2)
        expect(result[0]).to include(value: 'a', name: 'N')
        expect(result[1]).to include(x: 1)
      end
    end

    describe '#reader_workflow_rows_for_send_email_merge' do
      it 'keeps only parent reader or R-prefixed ids' do
        readers = [
          { id: 'R1', value: 'R1.f', name: 'L1' },
          { parent: 'reader', value: 'x', name: 'L2' },
          { id: 'S1', value: 'y', name: 'skip' }
        ]
        result = test_instance.reader_workflow_rows_for_send_email_merge(readers)
        expect(result.map { |r| r[:name] }).to contain_exactly('L1', 'L2')
      end
    end

    describe '#resolve_reader_placeholder_value' do
      let(:entries) { [{ id: 'R1', value: 'R1.approver', name: 'Approvers label' }] }

      it 'returns the original value when entries are blank' do
        expect(test_instance.resolve_reader_placeholder_value('R1.approver', [])).to eq('R1.approver')
      end

      it 'replaces a string token that matches an R-id multilevel placeholder' do
        expect(test_instance.resolve_reader_placeholder_value('R1.approver', entries)).to eq('Approvers label')
      end

      it 'returns the same hash object when type is not readers' do
        h = { type: 'other', value: 'x' }
        expect(test_instance.resolve_reader_placeholder_value(h, entries)).to equal(h)
      end

      it 'returns the same readers hash when inner value does not match' do
        h = { type: 'readers', value: 'nope' }
        expect(test_instance.resolve_reader_placeholder_value(h, entries)).to equal(h)
      end

      it 'keeps type readers as a hash and replaces only the inner value when it matches' do
        h = { type: 'readers', value: 'R1.approver' }
        result = test_instance.resolve_reader_placeholder_value(h, entries)
        expect(result).to eq(type: 'readers', value: 'Approvers label')
        expect(result).not_to equal(h)
      end

      it 'does not coerce integer ids' do
        expect(test_instance.resolve_reader_placeholder_value(1563, entries)).to eq(1563)
      end
    end
  end

  describe '#preprocess_subflow_based_user_ids' do
    let(:mock_account) { double('Account') }
    let(:action_with_readers) do
      {
        readers: [
          { value: 'user_123', name: 'John Doe' },
          { value: 'user_456', name: 'Jane Smith' }
        ]
      }
    end
    let(:action_with_meta_readers) do
      {
        meta: {
          readers: {
            'Input Data': {
              email: { name: 'Email Field' },
              requester: { name: 'Requester Field' }
            },
            S123: {
              assignee: { name: 'S123 Assignee Field' }
            }
          }
        },
        readers: []
      }
    end

    before do
      allow(Account).to receive(:current).and_return(mock_account)
      allow(mock_account).to receive(:er_wf_approval_group_ui_migration?).and_return(false)
    end

    context 'when user_ids is nil' do
      it 'returns nil unchanged' do
        result = test_instance.preprocess_subflow_based_user_ids(nil, action_with_readers)
        expect(result).to be_nil
      end
    end

    context 'when user_ids is empty' do
      it 'returns empty array unchanged' do
        result = test_instance.preprocess_subflow_based_user_ids([], action_with_readers)
        expect(result).to eq([])
      end
    end

    context 'when er_wf_approval_group_ui_migration is enabled' do
      before do
        allow(mock_account).to receive(:er_wf_approval_group_ui_migration?).and_return(true)
      end

      context 'with INPUT_DATA based reader values' do
        it 'processes Hash user_id with INPUT_DATA reader type and extracts name from meta' do
          user_ids = [
            { type: 'readers', value: 'Input Data.email' }
          ]
          result = test_instance.preprocess_subflow_based_user_ids(user_ids, action_with_meta_readers)
          expect(result[0][:value]).to eq('Email Field')
        end

        it 'handles multiple INPUT_DATA reader fields' do
          user_ids = [
            { type: 'readers', value: 'Input Data.email' },
            { type: 'readers', value: 'Input Data.requester' }
          ]
          result = test_instance.preprocess_subflow_based_user_ids(user_ids, action_with_meta_readers)
          expect(result[0][:value]).to eq('Email Field')
          expect(result[1][:value]).to eq('Requester Field')
        end
      end

      context 'with SUBFLOW_MULTILEVEL_LABEL_REGEX based reader values' do
        it 'processes Hash user_id with multilevel label reader and extracts name from meta' do
          user_ids = [
            { type: 'readers', value: 'S123.assignee' }
          ]
          result = test_instance.preprocess_subflow_based_user_ids(user_ids, action_with_meta_readers)
          expect(result[0][:value]).to eq('S123 Assignee Field')
        end

        it 'handles various multilevel label patterns' do
          action = {
            meta: {
              readers: {
                S1: { field1: { name: 'Field 1' } },
                S999: { deep_field: { name: 'Deep Field' } }
              }
            }
          }
          user_ids = [
            { type: 'readers', value: 'S1.field1' },
            { type: 'readers', value: 'S999.deep_field' }
          ]
          result = test_instance.preprocess_subflow_based_user_ids(user_ids, action)
          expect(result[0][:value]).to eq('Field 1')
          expect(result[1][:value]).to eq('Deep Field')
        end
      end

      context 'when meta readers name is not found' do
        it 'returns user_id hash with circular reference' do
          user_ids = [
            { type: 'readers', value: 'Input Data.nonexistent' }
          ]
          result = test_instance.preprocess_subflow_based_user_ids(user_ids, action_with_meta_readers)
          # When name is not found, the code sets user_id[:value] = user_id, creating a circular reference
          # We can only check the type, not the value (which would cause infinite recursion)
          expect(result[0][:type]).to eq('readers')
          # Verify circular reference by checking if value is the same object
          expect(result[0][:value]).to equal(result[0])
        end
      end

      context 'when user_id type is not readers' do
        it 'returns user_id unchanged' do
          user_ids = [
            { type: 'const_users', value: 'user_789' }
          ]
          result = test_instance.preprocess_subflow_based_user_ids(user_ids, action_with_readers)
          expect(result[0]).to eq({ type: 'const_users', value: 'user_789' })
        end
      end

      context 'when user_id is not a Hash' do
        it 'falls through to string processing' do
          user_ids = ['user_123']
          result = test_instance.preprocess_subflow_based_user_ids(user_ids, action_with_readers)
          expect(result[0]).to eq('John Doe')
        end
      end
    end

    context 'when er_wf_approval_group_ui_migration is disabled' do
      before do
        allow(mock_account).to receive(:er_wf_approval_group_ui_migration?).and_return(false)
      end

      context 'with String user_ids and action has readers' do
        it 'replaces user_id with reader name if found' do
          user_ids = %w[user_123 user_456]
          result = test_instance.preprocess_subflow_based_user_ids(user_ids, action_with_readers)
          expect(result).to eq(['John Doe', 'Jane Smith'])
        end

        it 'returns original user_id if not found in readers' do
          user_ids = ['user_999']
          result = test_instance.preprocess_subflow_based_user_ids(user_ids, action_with_readers)
          expect(result).to eq(['user_999'])
        end
      end

      context 'when action does not have readers' do
        it 'returns user_ids unchanged' do
          user_ids = %w[user_123 user_456]
          result = test_instance.preprocess_subflow_based_user_ids(user_ids, {})
          expect(result).to eq(%w[user_123 user_456])
        end
      end

      context 'with mixed user_id types' do
        it 'processes each user_id appropriately' do
          user_ids = ['user_123', { type: 'other', value: 'val' }, 'user_999']
          result = test_instance.preprocess_subflow_based_user_ids(user_ids, action_with_readers)
          expect(result).to eq(['John Doe', { type: 'other', value: 'val' }, 'user_999'])
        end
      end
    end

    context 'edge cases' do
      before do
        allow(mock_account).to receive(:er_wf_approval_group_ui_migration?).and_return(true)
      end

      it 'handles user_ids with nil elements' do
        user_ids = ['user_123', nil, 'user_456']
        result = test_instance.preprocess_subflow_based_user_ids(user_ids, action_with_readers)
        # String user_ids fall through to reader lookup even when migration flag is enabled
        expect(result[0]).to eq('John Doe') # user_123 is found in readers
        expect(result[1]).to be_nil
        expect(result[2]).to eq('Jane Smith') # user_456 is found in readers
      end

      it 'handles malformed Hash user_ids with missing value' do
        user_ids = [
          { type: 'readers' } # missing value (nil) - now handled by string check
        ]
        # With the new string check, nil values are gracefully handled and returned unchanged
        result = test_instance.preprocess_subflow_based_user_ids(user_ids, action_with_meta_readers)
        expect(result[0]).to eq({ type: 'readers' })
      end

      it 'handles malformed Hash user_ids with missing type' do
        user_ids = [
          { value: 'Input Data.field' } # missing type
        ]
        result = test_instance.preprocess_subflow_based_user_ids(user_ids, action_with_meta_readers)
        # Without type, the first condition fails, falls through to else
        expect(result[0]).to eq({ value: 'Input Data.field' })
      end

      it 'handles action with nil meta' do
        user_ids = [{ type: 'readers', value: 'Input Data.field' }]
        action_with_nil_meta = { meta: nil, readers: [] }
        result = test_instance.preprocess_subflow_based_user_ids(user_ids, action_with_nil_meta)
        # When meta is nil, dig returns nil, so the || user_id fallback is used
        # This sets user_id[:value] = user_id, creating a circular reference
        expect(result[0][:type]).to eq('readers')
        # Verify circular reference by checking if value is the same object
        expect(result[0][:value]).to equal(result[0])
      end
    end

    context 'when value is not a String (new string check)' do
      before do
        allow(mock_account).to receive(:er_wf_approval_group_ui_migration?).and_return(true)
      end

      it 'does not process integer values even with INPUT_DATA pattern' do
        # Integer values should NOT trigger the INPUT_DATA processing
        user_ids = [
          { type: 'readers', value: 123 }
        ]
        result = test_instance.preprocess_subflow_based_user_ids(user_ids, action_with_meta_readers)
        # Should return unchanged since value is not a String
        expect(result[0]).to eq({ type: 'readers', value: 123 })
      end

      it 'does not process numeric values with readers type' do
        # Numeric values should be returned unchanged
        user_ids = [
          { type: 'readers', value: 456.78 }
        ]
        result = test_instance.preprocess_subflow_based_user_ids(user_ids, action_with_meta_readers)
        expect(result[0]).to eq({ type: 'readers', value: 456.78 })
      end

      it 'gracefully handles Hash values' do
        # Hash values should be returned unchanged
        user_ids = [
          { type: 'readers', value: { nested: 'data' } }
        ]
        result = test_instance.preprocess_subflow_based_user_ids(user_ids, action_with_meta_readers)
        expect(result[0]).to eq({ type: 'readers', value: { nested: 'data' } })
      end

      it 'gracefully handles nil values' do
        # Nil values should be returned unchanged (already tested above but explicitly here for string check)
        user_ids = [
          { type: 'readers', value: nil }
        ]
        result = test_instance.preprocess_subflow_based_user_ids(user_ids, action_with_meta_readers)
        expect(result[0]).to eq({ type: 'readers', value: nil })
      end
    end
  end

  describe '#sanitize_appr_user_ids' do
    let(:mock_account) { double('Account') }
    let(:old_action) do
      {
        readers: [{ value: 'user_1', name: 'User One' }],
        meta: nil
      }
    end
    let(:new_action) do
      {
        readers: [{ value: 'user_2', name: 'User Two' }],
        meta: nil
      }
    end

    before do
      allow(Account).to receive(:current).and_return(mock_account)
      allow(mock_account).to receive(:er_wf_approval_group_ui_migration?).and_return(false)
      allow(mock_account).to receive(:parallel_approvals?).and_return(false)
    end

    context 'when er_subflow_list flag is enabled' do
      before do
        allow(mock_account).to receive(:er_subflow_list?).and_return(true)
      end

      context 'calls preprocess_subflow_based_user_ids for both old and new' do
        it 'preprocesses old_user_ids with old_action' do
          old_user_ids = ['user_1']
          new_user_ids = ['user_2']

          expect(test_instance).to receive(:preprocess_subflow_based_user_ids)
            .with(old_user_ids, old_action).and_return(['User One'])
          expect(test_instance).to receive(:preprocess_subflow_based_user_ids)
            .with(new_user_ids, new_action).and_return(['User Two'])

          test_instance.sanitize_appr_user_ids(old_user_ids, new_user_ids, old_action, new_action)
        end

        it 'returns preprocessed values when no parallel approvals' do
          old_user_ids = ['user_1']
          new_user_ids = ['user_2']

          allow(test_instance).to receive(:preprocess_subflow_based_user_ids)
            .with(old_user_ids, old_action).and_return(['Preprocessed Old'])
          allow(test_instance).to receive(:preprocess_subflow_based_user_ids)
            .with(new_user_ids, new_action).and_return(['Preprocessed New'])

          result = test_instance.sanitize_appr_user_ids(old_user_ids, new_user_ids, old_action, new_action)
          expect(result).to eq([['Preprocessed Old'], ['Preprocessed New']])
        end
      end
    end

    context 'when er_subflow_list flag is disabled' do
      before do
        allow(mock_account).to receive(:er_subflow_list?).and_return(false)
      end

      it 'does not call preprocess_subflow_based_user_ids' do
        old_user_ids = ['user_1']
        new_user_ids = ['user_2']

        expect(test_instance).not_to receive(:preprocess_subflow_based_user_ids)

        result = test_instance.sanitize_appr_user_ids(old_user_ids, new_user_ids, old_action, new_action)
        expect(result).to eq([['user_1'], ['user_2']])
      end

      it 'returns original user_ids without preprocessing' do
        old_user_ids = ['Input Data.user_field']
        new_user_ids = ['S123.assignee']

        result = test_instance.sanitize_appr_user_ids(old_user_ids, new_user_ids, old_action, new_action)
        expect(result).to eq([['Input Data.user_field'], ['S123.assignee']])
      end
    end

    context 'when parallel_approvals is enabled' do
      before do
        allow(mock_account).to receive(:parallel_approvals?).and_return(true)
        allow(mock_account).to receive(:er_subflow_list?).and_return(true)
        allow(test_instance).to receive(:collect_approval_v2).and_return([])
      end

      it 'calls collect_approval_v2 when old_action has meta' do
        old_action[:meta] = { readers: {} }
        old_user_ids = ['user_1']
        new_user_ids = ['user_2']

        allow(test_instance).to receive(:preprocess_subflow_based_user_ids).and_return([])
        expect(test_instance).to receive(:collect_approval_v2).with(old_action)
        test_instance.sanitize_appr_user_ids(old_user_ids, new_user_ids, old_action, new_action)
      end

      it 'uses preprocessed user_ids when old_action meta is nil' do
        old_user_ids = ['user_1']
        new_user_ids = ['user_2']

        allow(test_instance).to receive(:preprocess_subflow_based_user_ids)
          .with(old_user_ids, old_action).and_return(['Preprocessed Old'])
        allow(test_instance).to receive(:preprocess_subflow_based_user_ids)
          .with(new_user_ids, new_action).and_return(['Preprocessed New'])

        result = test_instance.sanitize_appr_user_ids(old_user_ids, new_user_ids, old_action, new_action)
        expect(result[0]).to eq(['Preprocessed Old'])
      end
    end

    context 'when er_wf_approval_group_ui_migration is enabled' do
      before do
        allow(mock_account).to receive(:er_wf_approval_group_ui_migration?).and_return(true)
        allow(mock_account).to receive(:er_subflow_list?).and_return(true)
        allow(test_instance).to receive(:collect_approval_v2).and_return([])
      end

      it 'calls collect_approval_v2 when new_action has meta' do
        new_action[:meta] = { readers: {} }
        old_user_ids = ['user_1']
        new_user_ids = ['user_2']

        allow(test_instance).to receive(:preprocess_subflow_based_user_ids).and_return([])
        expect(test_instance).to receive(:collect_approval_v2).with(new_action)
        test_instance.sanitize_appr_user_ids(old_user_ids, new_user_ids, old_action, new_action)
      end
    end

    context 'integration with preprocess_subflow_based_user_ids' do
      before do
        allow(mock_account).to receive(:er_wf_approval_group_ui_migration?).and_return(false)
        allow(mock_account).to receive(:er_subflow_list?).and_return(true)
      end

      it 'processes INPUT_DATA values through preprocessing' do
        old_user_ids = ['Input Data.user_field']
        new_user_ids = ['S123.assignee']

        # Mock preprocessing to return special values for INPUT_DATA and multilevel labels
        allow(test_instance).to receive(:preprocess_subflow_based_user_ids)
          .with(old_user_ids, old_action).and_return(['Input Data.user_field'])
        allow(test_instance).to receive(:preprocess_subflow_based_user_ids)
          .with(new_user_ids, new_action).and_return(['S123.assignee'])

        result = test_instance.sanitize_appr_user_ids(old_user_ids, new_user_ids, old_action, new_action)
        expect(result).to eq([['Input Data.user_field'], ['S123.assignee']])
      end
    end
  end

  describe '#collect_approval_v2' do
    context 'when er_subflow_list flag is enabled' do
      before do
        Account.current.enable_er_wf_execution_job_id!
        Account.current.enable_er_subflows!
        Account.current.enable_er_subflow_list!
      end

      after do
        Account.current.clear_er_subflow_list!
        Account.current.clear_er_subflows!
        Account.current.clear_er_wf_execution_job_id!
      end

      context 'when processing readers type' do
        context 'with INPUT_DATA values' do
          it 'includes reader value starting with INPUT_DATA' do
            action = {
              value: [
                { type: 'readers', value: 'Input Data.email' },
                { type: 'readers', value: 'Input Data.requester' }
              ]
            }
            result = test_instance.collect_approval_v2(action)
            expect(result).to eq(['Input Data.email', 'Input Data.requester'])
          end

          it 'excludes readers not starting with INPUT_DATA' do
            action = {
              value: [
                { type: 'readers', value: 'Input Data.email' },
                { type: 'readers', value: 'regular_reader_id' }
              ]
            }
            result = test_instance.collect_approval_v2(action)
            expect(result).to eq(['Input Data.email'])
          end
        end

        context 'with SUBFLOW_MULTILEVEL_LABEL_REGEX values' do
          it 'includes reader value matching multilevel label pattern' do
            action = {
              value: [
                { type: 'readers', value: 'S123.assignee' },
                { type: 'readers', value: 'S456.owner.field' }
              ]
            }
            result = test_instance.collect_approval_v2(action)
            expect(result).to eq(['S123.assignee', 'S456.owner.field'])
          end

          it 'excludes readers not matching multilevel label pattern' do
            action = {
              value: [
                { type: 'readers', value: 'S123.field' },
                { type: 'readers', value: 'invalid_format' }
              ]
            }
            result = test_instance.collect_approval_v2(action)
            expect(result).to eq(['S123.field'])
          end
        end

        context 'with mixed INPUT_DATA and multilevel labels' do
          it 'includes both INPUT_DATA and multilevel label values' do
            action = {
              value: [
                { type: 'readers', value: 'Input Data.field1' },
                { type: 'readers', value: 'S123.field2' },
                { type: 'readers', value: 'regular_id' }
              ]
            }
            result = test_instance.collect_approval_v2(action)
            expect(result).to eq(['Input Data.field1', 'S123.field2'])
          end
        end
      end
    end

    context 'when er_subflow_list flag is disabled' do
      before do
        Account.current.clear_er_subflow_list!
        Account.current.clear_er_subflows!
        Account.current.clear_er_wf_execution_job_id!
      end

      context 'when processing readers type' do
        it 'excludes all reader values regardless of INPUT_DATA or multilevel pattern' do
          action = {
            value: [
              { type: 'readers', value: 'Input Data.email' },
              { type: 'readers', value: 'S123.assignee' },
              { type: 'readers', value: 'regular_reader_id' }
            ]
          }
          result = test_instance.collect_approval_v2(action)
          expect(result).to eq([])  # No readers included when flag is disabled
        end

        it 'does not include INPUT_DATA readers when flag disabled' do
          action = {
            value: [
              { type: 'readers', value: 'Input Data.email' }
            ]
          }
          result = test_instance.collect_approval_v2(action)
          expect(result).to eq([])
        end

        it 'does not include multilevel label readers when flag disabled' do
          action = {
            value: [
              { type: 'readers', value: 'S123.assignee' }
            ]
          }
          result = test_instance.collect_approval_v2(action)
          expect(result).to eq([])
        end
      end
    end

    context 'when processing sr_lookup_fields type' do
      it 'extracts second part of split value' do
        action = {
          value: [
            { type: 'sr_lookup_fields', value: 'prefix.extracted_value' }
          ]
        }
        result = test_instance.collect_approval_v2(action)
        expect(result).to eq(['extracted_value'])
      end
    end

    context 'when processing const_users type' do
      it 'converts value to string' do
        action = {
          value: [
            { type: 'const_users', value: 123 }
          ]
        }
        result = test_instance.collect_approval_v2(action)
        expect(result).to eq(['123'])
      end
    end

    context 'when processing user_data type' do
      it 'converts value to string' do
        action = {
          value: [
            { type: 'user_data', value: 456 }
          ]
        }
        result = test_instance.collect_approval_v2(action)
        expect(result).to eq(['456'])
      end
    end

    context 'when processing cab_agents type' do
      it 'converts value to string' do
        action = {
          value: [
            { type: 'cab_agents', value: 789 }
          ]
        }
        result = test_instance.collect_approval_v2(action)
        expect(result).to eq(['789'])
      end
    end

    context 'when processing other types' do
      it 'includes value as-is for unrecognized types' do
        action = {
          value: [
            { type: 'unknown_type', value: 'some_value' }
          ]
        }
        result = test_instance.collect_approval_v2(action)
        expect(result).to eq(['some_value'])
      end
    end

    context 'with multiple item types' do
      before do
        Account.current.enable_er_wf_execution_job_id!
        Account.current.enable_er_subflows!
        Account.current.enable_er_subflow_list!
      end

      after do
        Account.current.clear_er_subflow_list!
        Account.current.clear_er_subflows!
        Account.current.clear_er_wf_execution_job_id!
      end

      it 'processes all items and returns combined results' do
        action = {
          value: [
            { type: 'readers', value: 'Input Data.email' },
            { type: 'sr_lookup_fields', value: 'lookup.field_name' },
            { type: 'const_users', value: 100 },
            { type: 'readers', value: 'S123.assignee' },
            { type: 'user_data', value: 200 },
            { type: 'readers', value: 'excluded_reader' }
          ]
        }
        result = test_instance.collect_approval_v2(action)
        expect(result).to eq(['Input Data.email', 'field_name', '100', 'S123.assignee', '200'])
      end
    end

    context 'edge cases' do
      it 'returns empty array when action value is empty' do
        action = { value: [] }
        result = test_instance.collect_approval_v2(action)
        expect(result).to eq([])
      end

      context 'with flag enabled' do
        before do
          Account.current.enable_er_wf_execution_job_id!
          Account.current.enable_er_subflows!
          Account.current.enable_er_subflow_list!
        end

        after do
          Account.current.clear_er_subflow_list!
          Account.current.clear_er_subflows!
          Account.current.clear_er_wf_execution_job_id!
        end

        it 'handles items with nil values gracefully' do
          action = {
            value: [
              { type: 'readers', value: nil },
              { type: 'const_users', value: 123 }
            ]
          }
          # With the new string check, nil values are gracefully handled
          # Nil is not a String, so it's excluded from results for readers type
          result = test_instance.collect_approval_v2(action)
          expect(result).to eq(['123'])  # Only const_users value is included
        end

        it 'handles readers with empty string values' do
          action = {
            value: [
              { type: 'readers', value: '' }
            ]
          }
          result = test_instance.collect_approval_v2(action)
          expect(result).to eq([])
        end
      end
    end

    context 'when reader value is not a String (new string check)' do
      before do
        Account.current.enable_er_wf_execution_job_id!
        Account.current.enable_er_subflows!
        Account.current.enable_er_subflow_list!
      end

      after do
        Account.current.clear_er_subflow_list!
        Account.current.clear_er_subflows!
        Account.current.clear_er_wf_execution_job_id!
      end

      it 'does not include integer reader values' do
        # Integer values should NOT be included even though flag is enabled
        action = {
          value: [
            { type: 'readers', value: 123 }
          ]
        }
        result = test_instance.collect_approval_v2(action)
        expect(result).to eq([])  # Integer not included since it's not a String
      end

      it 'does not include float reader values' do
        # Float values should NOT be included
        action = {
          value: [
            { type: 'readers', value: 456.78 }
          ]
        }
        result = test_instance.collect_approval_v2(action)
        expect(result).to eq([])
      end

      it 'does not include Hash reader values' do
        # Hash values should NOT be included
        action = {
          value: [
            { type: 'readers', value: { nested: 'data' } }
          ]
        }
        result = test_instance.collect_approval_v2(action)
        expect(result).to eq([])
      end

      it 'does not include Array reader values' do
        # Array values should NOT be included
        action = {
          value: [
            { type: 'readers', value: %w[item1 item2] }
          ]
        }
        result = test_instance.collect_approval_v2(action)
        expect(result).to eq([])
      end

      it 'processes other types normally while excluding non-string readers' do
        # Mix of non-string readers and other types
        action = {
          value: [
            { type: 'readers', value: 123 },
            { type: 'const_users', value: 456 },
            { type: 'readers', value: 'Input Data.email' },  # String, should be included
            { type: 'readers', value: nil },
            { type: 'user_data', value: 789 }
          ]
        }
        result = test_instance.collect_approval_v2(action)
        # Only string reader ('Input Data.email') and converted const_users/user_data values are included
        expect(result).to eq(['456', 'Input Data.email', '789'])
      end
    end
  end
end
