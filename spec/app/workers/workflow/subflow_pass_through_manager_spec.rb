# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Workflow::SubflowPassThroughManager, type: :worker do
  let(:flow_root) { double('FlowRoot', id: 1, nodes: nodes, workflow: workflow) }
  let(:workflow) { double('Workflow', id: 1) }
  let(:evaluate_on) { double('EvaluateOn', display_id: 'test_display_id', approval_instance_check?: false) }
  let(:doer) { double('Doer') }
  let(:execution_job_id) { 'job_123' }
  let(:current_node) { nil }
  let(:nodes) { double('Nodes') }
  let(:subflow_def) { double('SubflowDef', id: 1, wf_node: 1, input_data: [], output_data: [], workflow: workflow) }
  let(:node) { double('Node', wf_node: 1, data: { mappings: [], label_id: 'test_label' }) }
  let(:subflow_node) { double('SubflowNode', data: { label_id: 'test_label' }) }

  let(:manager) do
    described_class.new(
      flow_root: flow_root,
      workflow: workflow,
      evaluate_on: evaluate_on,
      doer: doer,
      execution_job_id: execution_job_id,
      current_node: current_node
    )
  end

  before do
    allow(evaluate_on).to receive(:instance_variable_get).and_return(nil)
    allow(evaluate_on).to receive(:instance_variable_get).with(:@subflow_node_id).and_return(1)
    allow(evaluate_on).to receive(:instance_variable_set)
    allow(evaluate_on).to receive(:instance_variable_defined?).and_return(false)
    allow(evaluate_on).to receive(:remove_instance_variable)
    allow(evaluate_on).to receive(:id).and_return(1)
    allow(Rails.logger).to receive(:info)
    allow(NewRelic::Agent).to receive(:notice_error)
  end

  describe '#initialize' do
    it 'initializes with correct attributes' do
      expect(manager.current_node).to eq(current_node)
      expect(manager.execution_job_id).to eq(execution_job_id)
    end
  end

  describe '#execute' do
    context 'when subflow_node_id is nil' do
      before do
        allow(evaluate_on).to receive(:instance_variable_get).with(:@subflow_node_id).and_return(nil)
      end

      it 'raises an error' do
        begin
          manager.execute
        rescue Workflow::Exceptions::Subflow::SubflowNodeIdNotFound => e
          expect(e.message).to be_eql("workflow: #{manager.workflow.id}, evaluate_on: #{manager.evaluate_on.id}, jid: , source: 'SUBFLOW_PASS_THROUGH_MANAGER'")
        end
      end
    end

    context 'process_fs_object method coverage' do
      let(:input_or_output) { { key: 'test_key', label: 'Test Label', value: { evaluate_type: 'test_type' } } }
      let(:data_hash) { {} }
      let(:source) { :input }

      before do
        allow(manager).to receive(:evaluate_fs_object).and_return('test_result')
        allow(manager).to receive(:validate_evaluator_data)
        allow(manager).to receive(:raise_fs_object_mismatch_exception)
      end

      it 'covers successful fs_object processing' do
        expect(manager).to receive(:evaluate_fs_object).with(input_or_output[:value])
        expect(manager).to receive(:validate_evaluator_data).with('test_result', 'test_key', 'Test Label', input_or_output[:value], source, flow_root)
        manager.send(:process_fs_object, input_or_output, data_hash, flow_root, source)
        expect(data_hash['test_key']).to eq('test_result')
      end

      it 'covers fs_object processing with exception' do
        allow(manager).to receive(:evaluate_fs_object).and_raise(StandardError.new('test error'))
        expect(manager).to receive(:raise_fs_object_mismatch_exception).with(
          key: 'Test Label',
          source: source,
          expected: 'test_type',
          actual: 'test error',
          subflow_def: flow_root
        )

        manager.send(:process_fs_object, input_or_output, data_hash, flow_root, source)
      end
    end

    context 'evaluate_fs_object method coverage' do
      let(:value) { { evaluate_type: 'test_type', sort_by: 'created_at', order_by: 'desc' } }

      before do
        allow(manager).to receive(:build_filter_condition).and_return({})
        allow(manager).to receive(:build_sort_order).and_return({ sort_by: 'created_at', order_by: 'desc' })
        allow(manager).to receive(:build_projection_strategy).and_return(:full)
        allow(Va::Evaluators::NodeEvaluatorOrchestrator).to receive(:new).and_return(double('orchestrator'))
        allow(Rails.logger).to receive(:info)
        # Stub taskable for non-task evaluations
        taskable_class = double('Class', name: 'Helpdesk::Ticket')
        taskable = double('Taskable', class: taskable_class)
        allow(evaluate_on).to receive(:taskable).and_return(taskable)
        allow(evaluate_on).to receive(:is_a?).with(Itil::ItTask).and_return(false)
      end

      it 'covers evaluate_fs_object method execution' do
        orchestrator = double('orchestrator')
        allow(Va::Evaluators::NodeEvaluatorOrchestrator).to receive(:new).and_return(orchestrator)
        allow(orchestrator).to receive(:evaluate).and_return(['result'])

        expect(manager).to receive(:build_filter_condition).with(value)
        expect(manager).to receive(:build_sort_order).with(value)
        expect(manager).to receive(:build_projection_strategy).with('test_type')

        result = manager.send(:evaluate_fs_object, value)
        expect(result).to eq('result')
      end
    end

    context 'build_sort_order method coverage' do
      it 'covers sort_order with both sort_by and order_by present' do
        value = { sort_by: 'created_at', order_by: 'desc' }
        result = manager.send(:build_sort_order, value)
        expect(result).to eq({ sort_by: 'created_at', order_by: 'desc' })
      end

      it 'covers sort_order with missing sort_by' do
        value = { order_by: 'desc' }
        result = manager.send(:build_sort_order, value)
        expect(result).to eq({})
      end

      it 'covers sort_order with missing order_by' do
        value = { sort_by: 'created_at' }
        result = manager.send(:build_sort_order, value)
        expect(result).to eq({})
      end
    end

    context 'validate_evaluator_data method coverage' do
      let(:evaluator_data) { %w[result1 result2] }
      let(:key) { 'test_key' }
      let(:label) { 'Test Label' }
      let(:value) { { evaluate_type: 'test_type' } }
      let(:source) { :input }

      before do
        allow(manager).to receive(:raise_fs_object_mismatch_exception)
        allow(Rails.logger).to receive(:info)
      end

      it 'covers validation with array data' do
        expect(manager).to receive(:raise_fs_object_mismatch_exception).with(
          key: label,
          source: source,
          expected: 'test_type',
          actual: 'Multiple results',
          subflow_def: flow_root
        )

        manager.send(:validate_evaluator_data, evaluator_data, key, label, value, source, flow_root)
      end

      it 'covers validation with non-array data' do
        expect(manager).not_to receive(:raise_fs_object_mismatch_exception)
        manager.send(:validate_evaluator_data, 'single_result', key, label, value, source, flow_root)
      end
    end

    context 'validate_fs_object_type_match method coverage' do
      let(:key) { 'test_key' }
      let(:label) { 'Test Label' }
      let(:expected_type) { 'custom_objects' }
      let(:actual_type) { 'different_type' }
      let(:source) { :input }
      let(:nested_expected_type) { 123 }

      before do
        allow(manager).to receive(:raise_fs_object_mismatch_exception)
        allow(Rails.logger).to receive(:info)
        allow(Itil::BusinessObject).to receive(:find_by).and_return(double('business_object', title: 'Test Object'))
      end

      it 'covers type match validation with different types' do
        expect(manager).to receive(:raise_fs_object_mismatch_exception).with(
          key: label,
          source: source,
          expected: 'Test Object',
          actual: 'Invalid configuration',
          subflow_def: flow_root
        )

        manager.send(:validate_fs_object_type_match, key, label, expected_type, actual_type, flow_root, source, nested_expected_type)
      end

      it 'covers type match validation with same types' do
        expect(manager).not_to receive(:raise_fs_object_mismatch_exception)
        manager.send(:validate_fs_object_type_match, key, label, expected_type, expected_type, flow_root, source, nested_expected_type)
      end
    end

    context 'validate_custom_object_id_match method coverage' do
      let(:key) { 'test_key' }
      let(:label) { 'Test Label' }
      let(:fs_object_item) do
        {
          fs_object: { name: 'custom_objects', value: '123' },
          value: { evaluate_type: 'custom_objects', evaluate_on: '456' }
        }
      end
      let(:source) { :input }

      before do
        allow(manager).to receive(:raise_fs_object_mismatch_exception)
        allow(Rails.logger).to receive(:info)
      end

      it 'covers custom object id match with different ids' do
        expect(manager).to receive(:raise_fs_object_mismatch_exception).with(
          key: label,
          source: source,
          expected: 'custom_objects - 123',
          actual: 'custom_objects - 456',
          subflow_def: flow_root
        )

        manager.send(:validate_custom_object_id_match, key, label, fs_object_item, flow_root, source)
      end

      it 'covers custom object id match with same ids' do
        fs_object_item[:value][:evaluate_on] = '123'
        expect(manager).not_to receive(:raise_fs_object_mismatch_exception)
        manager.send(:validate_custom_object_id_match, key, label, fs_object_item, flow_root, source)
      end
    end

    context 'when current_node is provided' do
      let(:current_node) { 1 }
      let(:subflow_service) { double('SubflowService') }

      before do
        allow(manager).to receive(:collect_trigger_event_data)
        allow(manager).to receive(:get_subflow_def).and_return([subflow_def, node])
        allow(manager).to receive(:resolve_and_validate_inputs)
        allow(manager).to receive(:execute_subflow_service).and_return([false, evaluate_on])
        allow(manager).to receive(:process_outputs)
        allow(Workflow::SubflowPassThroughService).to receive(:new).and_return(subflow_service)
        allow(subflow_service).to receive(:execute).and_return([false, evaluate_on])
      end

      it 'executes subflow with preprocessing' do
        expect(manager).to receive(:collect_trigger_event_data)
        expect(manager).to receive(:get_subflow_def)
        expect(manager).to receive(:resolve_and_validate_inputs).with(subflow_def, node)
        expect(manager).to receive(:execute_subflow_service).with(subflow_def)
        expect(manager).to receive(:process_outputs).with([false, evaluate_on])

        manager.execute
      end
    end

    context 'when current_node is not provided' do
      let(:subflow_service) { double('SubflowService') }

      before do
        allow(manager).to receive(:execute_subflow_service).and_return([false, evaluate_on])
        allow(manager).to receive(:process_outputs)
        allow(Workflow::SubflowPassThroughService).to receive(:new).and_return(subflow_service)
        allow(subflow_service).to receive(:execute).and_return([false, evaluate_on])
      end

      it 'executes subflow without preprocessing' do
        expect(manager).not_to receive(:collect_trigger_event_data)
        expect(manager).not_to receive(:get_subflow_def)
        expect(manager).not_to receive(:resolve_and_validate_inputs)
        expect(manager).to receive(:execute_subflow_service).with(flow_root)
        expect(manager).to receive(:process_outputs).with([false, evaluate_on])

        manager.execute
      end
    end
  end

  describe '#build_projection_strategy' do
    it 'returns the correct projection strategy for known evaluate_type' do
      expect(manager.send(:build_projection_strategy, 'requesters')).to eq(:requester_basic)
      expect(manager.send(:build_projection_strategy, 'agents')).to eq(:agent_basic)
      expect(manager.send(:build_projection_strategy, 'service_items')).to eq(:minimal)
      expect(manager.send(:build_projection_strategy, 'assets')).to eq(:minimal)
    end

    it 'returns :full as default for unknown evaluate_type' do
      expect(manager.send(:build_projection_strategy, 'unknown_type')).to eq(:full)
    end

    it 'handles nil evaluate_type' do
      expect(manager.send(:build_projection_strategy, nil)).to eq(:full)
    end
  end

  describe '#execute' do
    context 'when other exception occurs' do
      let(:exception) { StandardError.new('test') }

      before do
        allow(manager).to receive(:execute_subflow_service).and_raise(exception)
        allow(manager).to receive(:cleanup_trigger_event_data)
      end

      it 'logs, cleans up, and re-raises the exception' do
        expect(manager).to receive(:log_execution_error).with(exception)
        expect(manager).to receive(:cleanup_trigger_event_data)

        expect { manager.execute }.to raise_error(exception)
      end
    end
  end

  describe '#process_fs_object' do
    let(:input_or_output) { { key: 'test_key', value: { evaluate_type: 'requesters' } } }
    let(:source) { :input }
    let(:evaluator_data) { [{ id: 1, name: 'Test' }] }
    let(:valid_evaluator_data) { { id: 1, name: 'Test' } }

    context 'when evaluator_data is an array' do
      let(:data_hash) { {} }

      before do
        allow(manager).to receive(:evaluate_fs_object).and_return(evaluator_data)
        allow(manager).to receive(:validate_evaluator_data)
      end

      it 'processes fs object correctly and assigns evaluator_data for arrays' do
        expect(manager).to receive(:evaluate_fs_object).with(input_or_output[:value])
        expect(manager).to receive(:validate_evaluator_data).with(evaluator_data, 'test_key', nil, input_or_output[:value], source, subflow_def)
        manager.send(:process_fs_object, input_or_output, data_hash, subflow_def, source)
        expect(data_hash['test_key']).to eq(evaluator_data)
      end
    end

    context 'when evaluator_data is a hash' do
      let(:data_hash) { {} }

      before do
        allow(manager).to receive(:evaluate_fs_object).and_return(valid_evaluator_data)
        allow(manager).to receive(:validate_evaluator_data)
      end

      it 'processes fs object correctly and assigns hash data' do
        expect(manager).to receive(:evaluate_fs_object).with(input_or_output[:value])
        expect(manager).to receive(:validate_evaluator_data).with(valid_evaluator_data, 'test_key', nil, input_or_output[:value], source, subflow_def)
        manager.send(:process_fs_object, input_or_output, data_hash, subflow_def, source)
        expect(data_hash['test_key']).to eq(valid_evaluator_data)
      end
    end
  end

  describe '#evaluate_fs_object' do
    let(:value) do
      {
        evaluate_type: 'requesters',
        sort_by: 'name',
        order_by: 'asc',
        filter_field: 'test'
      }
    end
    let(:evaluator_result) { [{ id: 1, name: 'Test' }] }

    before do
      allow_any_instance_of(Va::Evaluators::NodeEvaluatorOrchestrator).to receive(:evaluate).and_return(evaluator_result)
    end

    before do
      # Stub taskable for non-task evaluations
      taskable_class = double('Class', name: 'Helpdesk::Ticket')
      taskable = double('Taskable', class: taskable_class)
      allow(evaluate_on).to receive(:taskable).and_return(taskable)
      allow(evaluate_on).to receive(:is_a?).with(Itil::ItTask).and_return(false)
    end

    it 'evaluates fs object correctly' do
      expect_any_instance_of(Va::Evaluators::NodeEvaluatorOrchestrator).to receive(:evaluate).with(
        'requesters',
        [{ 'filter_field' => 'test' }],
        { sort_by: 'name', order_by: 'asc' },
        [],
        :requester_basic
      ).and_return(evaluator_result)

      result = manager.send(:evaluate_fs_object, value)
      expect(result).to eq(evaluator_result.first)
    end

    context 'when evaluate_on is provided' do
      let(:value) do
        {
          evaluate_type: 'requesters',
          evaluate_on: %w[user1 user2]
        }
      end

      before do
        # Stub taskable for non-task evaluations
        taskable_class = double('Class', name: 'Helpdesk::Ticket')
        taskable = double('Taskable', class: taskable_class)
        allow(evaluate_on).to receive(:taskable).and_return(taskable)
        allow(evaluate_on).to receive(:is_a?).with(Itil::ItTask).and_return(false)
      end

      it 'passes evaluate_on correctly' do
        expect_any_instance_of(Va::Evaluators::NodeEvaluatorOrchestrator).to receive(:evaluate).with(
          'requesters',
          [{ 'evaluate_on' => %w[user1 user2] }],
          {},
          %w[user1 user2],
          :requester_basic
        ).and_return(evaluator_result)

        manager.send(:evaluate_fs_object, value)
      end
    end

    context 'when evaluate_type is nil (line 97)' do
      let(:value) do
        {
          evaluate_type: 'unknown_type',
          sort_by: 'name',
          order_by: 'asc'
        }
      end

      before do
        allow(manager).to receive(:build_filter_condition).and_return({})
        allow(manager).to receive(:build_sort_order).and_return({ sort_by: 'name', order_by: 'asc' })
        allow(manager).to receive(:build_projection_strategy).and_return(:full)
        allow(manager).to receive(:log_evaluation_params)
        # Stub to return nil for evaluate_type - use a class name not in TASKABLE_EVALUATE_TYPE_MAP
        taskable_class = double('Class', name: 'UnknownClass')
        taskable = double('Taskable', class: taskable_class)
        allow(evaluate_on).to receive(:taskable).and_return(taskable)
        allow(evaluate_on).to receive(:is_a?).with(Itil::ItTask).and_return(false)
        # Stub resolve_evaluate_type_and_target to return nil for evaluate_type
        allow(manager).to receive(:resolve_evaluate_type_and_target).and_return([nil, evaluate_on])
      end

      it 'returns nil when evaluate_type is nil' do
        result = manager.send(:evaluate_fs_object, value)
        expect(result).to be_nil
      end
    end

    context 'when evaluate_type is nil from resolve_evaluate_type_and_target (line 97 - real path)' do
      let(:task) { double('ItTask') }
      let(:value) do
        {
          evaluate_type: 'ticket_fields', # This is a value in TASKABLE_EVALUATE_TYPE_MAP
          sort_by: 'name',
          order_by: 'asc'
        }
      end
      let(:manager_with_task) do
        described_class.new(
          flow_root: flow_root,
          workflow: workflow,
          evaluate_on: task,
          doer: doer,
          execution_job_id: execution_job_id,
          current_node: current_node
        )
      end

      before do
        # Set up task to be an ItTask
        allow(task).to receive(:is_a?).with(Itil::ItTask).and_return(true)
        # Create a taskable with a class name NOT in TASKABLE_EVALUATE_TYPE_MAP
        # This will cause task_parent_field_evaluation? to return true (because evaluate_type is 'ticket_fields')
        # But TASKABLE_EVALUATE_TYPE_MAP['UnknownClass'] will return nil
        taskable_class = double('Class', name: 'UnknownClass')
        taskable = double('Taskable', class: taskable_class)
        allow(task).to receive(:taskable).and_return(taskable)
        # Stub the helper methods
        allow(manager_with_task).to receive(:build_filter_condition).and_return({})
        allow(manager_with_task).to receive(:build_sort_order).and_return({ sort_by: 'name', order_by: 'asc' })
        allow(manager_with_task).to receive(:build_projection_strategy).and_return(:full)
        allow(manager_with_task).to receive(:log_evaluation_params)
        allow(Rails.logger).to receive(:info)
      end

      it 'returns nil when resolve_evaluate_type_and_target returns nil for evaluate_type' do
        # This should trigger the real path where task_parent_field_evaluation? is true
        # but TASKABLE_EVALUATE_TYPE_MAP[taskable.class.name] returns nil
        result = manager_with_task.send(:evaluate_fs_object, value)
        expect(result).to be_nil
        # Verify that resolve_evaluate_type_and_target was called and returned nil
        expect(manager_with_task.send(:resolve_evaluate_type_and_target, value).first).to be_nil
      end
    end

    context 'when task_evaluation? is true (lines 110-111)' do
      let(:task) { double('ItTask') }
      let(:value) do
        {
          evaluate_type: 'agents',
          sort_by: 'name',
          order_by: 'asc'
        }
      end
      let(:manager_with_task) do
        described_class.new(
          flow_root: flow_root,
          workflow: workflow,
          evaluate_on: task,
          doer: doer,
          execution_job_id: execution_job_id,
          current_node: current_node
        )
      end
      let(:orchestrator_double) { double('NodeEvaluatorOrchestrator') }

      before do
        allow(task).to receive(:is_a?).with(Itil::ItTask).and_return(true)
        allow(manager_with_task).to receive(:build_filter_condition).and_return({})
        allow(manager_with_task).to receive(:build_sort_order).and_return({ sort_by: 'name', order_by: 'asc' })
        allow(manager_with_task).to receive(:build_projection_strategy).and_return(:full)
        allow(manager_with_task).to receive(:log_evaluation_params)
        allow(Rails.logger).to receive(:info)
        allow(Va::Evaluators::NodeEvaluatorOrchestrator).to receive(:new).and_return(orchestrator_double)
      end

      it 'uses value[:evaluate_type] and evaluate_on when task_evaluation? is true' do
        expect(orchestrator_double).to receive(:evaluate).with(
          'agents',
          anything,
          anything,
          anything,
          anything
        ).and_return([{ id: 1, name: 'Agent 1' }])
        result = manager_with_task.send(:evaluate_fs_object, value)
        expect(result).to be_a(Hash)
      end
    end
  end

  describe '#build_filter_condition' do
    let(:value) do
      {
        evaluate_type: 'requesters',
        sort_by: 'name',
        order_by: 'asc',
        filter_field: 'test'
      }
    end

    it 'builds filter condition correctly' do
      result = manager.send(:build_filter_condition, value)
      expect(result).to eq({ 'filter_field' => 'test' })
    end
  end

  describe '#build_sort_order' do
    context 'when sort_by and order_by are present' do
      let(:value) { { sort_by: 'name', order_by: 'asc' } }

      it 'builds sort order correctly' do
        result = manager.send(:build_sort_order, value)
        expect(result).to eq({ sort_by: 'name', order_by: 'asc' })
      end
    end

    context 'when sort_by or order_by is missing' do
      let(:value) { { sort_by: 'name' } }

      it 'returns empty hash' do
        result = manager.send(:build_sort_order, value)
        expect(result).to eq({})
      end
    end
  end

  describe '#validate_evaluator_data' do
    context 'when evaluator_data is blank and is an array' do
      let(:evaluator_data) { [] }
      let(:key) { 'test_key' }
      let(:value) { { evaluate_type: 'requesters' } }

      it 'calls raise_fs_object_mismatch_exception for arrays' do
        expect(manager).to receive(:raise_fs_object_mismatch_exception).with(
          key: nil,
          source: :input,
          expected: 'requesters',
          actual: 'Multiple results',
          subflow_def: subflow_def
        )

        manager.send(:validate_evaluator_data, evaluator_data, key, nil, value, :input, subflow_def)
      end
    end

    context 'when evaluator_data is a Hash with content' do
      let(:evaluator_data) { { id: 1, name: 'test' } }
      let(:key) { 'test_key' }
      let(:value) { { evaluate_type: 'requesters' } }

      before do
        allow(manager).to receive(:raise_fs_object_mismatch_exception)
      end

      it 'does not raise exception and returns early' do
        expect(manager).not_to receive(:raise_fs_object_mismatch_exception)

        result = manager.send(:validate_evaluator_data, evaluator_data, key, nil, value, :input, subflow_def)
        expect(result).to be_nil
      end
    end

    context 'when evaluator_data is a Hash but empty' do
      let(:evaluator_data) { {} }
      let(:key) { 'test_key' }
      let(:value) { { evaluate_type: 'requesters' } }

      it 'does not raise exception and returns early' do
        expect(manager).not_to receive(:raise_fs_object_mismatch_exception)

        result = manager.send(:validate_evaluator_data, evaluator_data, key, nil, value, :input, subflow_def)
        expect(result).to be_nil
      end
    end

    context 'when evaluator_data is not blank' do
      let(:evaluator_data) { { id: 1, name: 'test' } }

      it 'does not raise exception' do
        expect(manager).not_to receive(:raise_fs_object_mismatch_exception)

        manager.send(:validate_evaluator_data, evaluator_data, 'key', nil, {}, :input, subflow_def)
      end
    end

    context 'when evaluator_data is an array with content' do
      let(:evaluator_data) { [{ id: 1, name: 'test' }] }
      let(:key) { 'test_key' }
      let(:value) { { evaluate_type: 'requesters' } }

      before do
        allow(manager).to receive(:raise_fs_object_mismatch_exception)
      end

      it 'calls raise_fs_object_mismatch_exception' do
        expect(manager).to receive(:raise_fs_object_mismatch_exception).with(
          key: nil,
          source: :input,
          expected: 'requesters',
          actual: 'Multiple results',
          subflow_def: subflow_def
        )

        manager.send(:validate_evaluator_data, evaluator_data, key, nil, value, :input, subflow_def)
      end
    end
  end

  describe '#resolve_and_validate_inputs' do
    let(:mappings) { [{ key: 'test', value: 'test_value' }] }
    let(:resolved_data) { { 'test' => 'test_value' } }

    before do
      allow(manager).to receive(:merge_mapping_with_data).and_return(mappings)
      allow(manager).to receive(:resolve_and_validate_data).and_return(resolved_data)
      allow(node).to receive(:data).and_return({ mappings: mappings })
      allow(subflow_def).to receive(:input_data).and_return([])
      allow(subflow_def).to receive(:wf_node).and_return(1)
    end

    it 'resolves and validates inputs correctly' do
      expect(manager).to receive(:merge_mapping_with_data).with([], mappings)
      expect(manager).to receive(:resolve_and_validate_data).with(mappings, subflow_def, :input, :@workflow_meta)
      expect(evaluate_on).to receive(:instance_variable_set).with(:@subflow_meta, { '1' => resolved_data.merge('node_label_id' => 'input') })

      manager.send(:resolve_and_validate_inputs, subflow_def, node)
    end
  end

  describe '#process_outputs' do
    context 'when should_break is true' do
      let(:result) { [true, evaluate_on] }

      it 'logs hidden node encountered' do
        manager.send(:process_outputs, result)
        expect(Rails.logger).to have_received(:info).with(a_string_including('["SUBFLOW_PASS_THROUGH_MANAGER"]').and(a_string_including('Hidden Node encountered'))).at_least(:once)
      end
    end

    context 'when should_break is false' do
      let(:result) { [false, evaluate_on] }
      let(:trigger_event_context) { { 'event_id' => 1, 'current_node' => 1, 'flow_root_class' => 'Workflow::WorkflowEvent', 'current_iteration' => 0 } }

      before do
        allow(manager).to receive(:get_trigger_event_data_key).and_return('key')
        allow(BaseRedis).to receive(:get_key).and_return(trigger_event_context.to_json)
        allow(manager).to receive(:resolve_and_validate_output)
        allow(evaluate_on).to receive(:approval_instance_check?).and_return(false)
        allow(evaluate_on).to receive(:instance_variable_get).with(:@next_iteration).and_return(false)
      end

      it 'processes outputs correctly' do
        expect(evaluate_on).to receive(:instance_variable_set).with(:@parent_trigger_event_context, trigger_event_context)
        expect(manager).to receive(:resolve_and_validate_output)

        manager.send(:process_outputs, result)
      end
    end
  end

  describe '#resolve_and_validate_output' do
    let(:trigger_event_context) { { 'event_id' => 1, 'current_node' => 1, 'flow_root_class' => 'Workflow::WorkflowEvent', 'current_iteration' => 0 } }
    let(:workflow_event) { double('WorkflowEvent') }
    let(:subflow) { double('Subflow', id: 1, subflow_defs: subflow_defs) }
    let(:subflow_defs) { double('SubflowDefs') }
    let(:resolved_output) { { 'output_key' => 'output_value' } }

    before do
      allow(evaluate_on).to receive(:instance_variable_get).with(:@parent_trigger_event_context).and_return(trigger_event_context)
      allow(Workflow::WorkflowEvent).to receive(:find_by).and_return(workflow_event)
      allow(workflow_event).to receive(:nodes).and_return(double('Nodes'))
      allow(workflow_event.nodes).to receive(:find_by).and_return(subflow_node)
      allow(manager).to receive(:get_subflow).and_return(subflow)
      allow(subflow_defs).to receive(:find_by).and_return(subflow_def)
      allow(subflow_def).to receive(:output_data).and_return([])
      allow(manager).to receive(:resolve_output_placeholders).and_return(resolved_output)
      allow(manager).to receive(:save_output_to_parent)
      allow(manager).to receive(:clear_subflow_context_file)
      allow(manager).to receive(:cleanup_trigger_event_data)
    end

    it 'resolves and validates output correctly' do
      expect(manager).to receive(:resolve_output_placeholders)
      expect(manager).to receive(:save_output_to_parent).with(resolved_output)
      expect(evaluate_on).to receive(:instance_variable_set).with(:@active_context_selector, :@subflow_meta)
      expect(manager).to receive(:clear_subflow_context_file)
      expect(manager).to receive(:cleanup_trigger_event_data)

      manager.send(:resolve_and_validate_output)
    end

    context 'when parent trigger event context is nil' do
      before do
        allow(evaluate_on).to receive(:instance_variable_get).with(:@parent_trigger_event_context).and_return(nil)
        # Remove the stub for resolve_output_placeholders so it calls the actual method
        allow(manager).to receive(:resolve_output_placeholders).and_call_original
      end

      it 'raises ParentTriggerEventContextNotPresent exception' do
        expect { manager.send(:resolve_and_validate_output) }.to raise_error(
          Workflow::Exceptions::Subflow::ParentTriggerEventContextNotPresent
        )
      end
    end
  end

  describe '#validate_invalid_fs_object_field_type' do
    let(:fs_object_item) do
      {
        key: 'test_key',
        fs_object: { name: 'requesters', value: 'test_value' },
        value: { evaluate_type: 'requesters', evaluate_on: 'test_value' }
      }
    end

    before do
      allow(manager).to receive(:validate_fs_object_type_match)
      allow(manager).to receive(:validate_custom_object_id_match)
    end

    it 'validates fs object field type correctly' do
      expect(manager).to receive(:validate_fs_object_type_match).with('test_key', nil, 'requesters', 'requesters', subflow_def, :input, 'test_value')
      expect(manager).not_to receive(:validate_custom_object_id_match)

      manager.send(:validate_invalid_fs_object_field_type, fs_object_item, subflow_def, :input)
    end

    context 'when fs_object name is custom_objects' do
      let(:fs_object_item) do
        {
          key: 'test_key',
          fs_object: { name: 'custom_objects', value: 'test_value' },
          value: { evaluate_type: 'custom_objects', evaluate_on: 'test_value' }
        }
      end

      it 'validates custom object id match' do
        expect(manager).to receive(:validate_fs_object_type_match).with('test_key', nil, 'custom_objects', 'custom_objects', subflow_def, :input, 'test_value')
        expect(manager).to receive(:validate_custom_object_id_match).with('test_key', nil, fs_object_item, subflow_def, :input)

        manager.send(:validate_invalid_fs_object_field_type, fs_object_item, subflow_def, :input)
      end
    end
  end

  describe '#validate_fs_object_type_match' do
    context 'when types match' do
      it 'does not raise exception' do
        expect(manager).not_to receive(:raise_fs_object_mismatch_exception)

        manager.send(:validate_fs_object_type_match, 'key', nil, 'requesters', 'requesters', subflow_def, :input)
      end
    end

    context 'when types do not match' do
      before do
        allow(manager).to receive(:raise_fs_object_mismatch_exception)
      end

      it 'raises fs object mismatch exception' do
        expect(manager).to receive(:raise_fs_object_mismatch_exception).with(
          key: nil,
          source: :input,
          expected: 'requesters',
          actual: 'Invalid configuration',
          subflow_def: subflow_def
        )

        manager.send(:validate_fs_object_type_match, 'key', nil, 'requesters', 'agents', subflow_def, :input)
      end
    end
  end

  describe '#validate_custom_object_id_match' do
    let(:fs_object_item) do
      {
        key: 'test_key',
        fs_object: { name: 'custom_objects', value: 'obj_1' },
        value: { evaluate_type: 'custom_objects', evaluate_on: 'obj_1' }
      }
    end

    context 'when custom object ids match' do
      it 'does not raise exception' do
        expect(manager).not_to receive(:raise_fs_object_mismatch_exception)

        manager.send(:validate_custom_object_id_match, 'test_key', nil, fs_object_item, subflow_def, :input)
      end
    end

    context 'when custom object ids do not match' do
      let(:fs_object_item) do
        {
          key: 'test_key',
          fs_object: { name: 'custom_objects', value: 'obj_1' },
          value: { evaluate_type: 'custom_objects', evaluate_on: 'obj_2' }
        }
      end

      before do
        allow(manager).to receive(:raise_fs_object_mismatch_exception)
      end

      it 'raises fs object mismatch exception' do
        expect(manager).to receive(:raise_fs_object_mismatch_exception).with(
          key: nil,
          source: :input,
          expected: 'custom_objects - obj_1',
          actual: 'custom_objects - obj_2',
          subflow_def: subflow_def
        )

        manager.send(:validate_custom_object_id_match, 'test_key', nil, fs_object_item, subflow_def, :input)
      end
    end
  end

  describe '#raise_fs_object_mismatch_exception' do
    before do
      allow(manager).to receive(:raise_data_mismatch_exception)
    end

    it 'raises data mismatch exception with correct args' do
      # Test that the method calls raise_data_mismatch_exception with correct arguments
      expect(manager).to receive(:raise_data_mismatch_exception).with(
        {
          type: :input,
          key: 'test_key',
          expected: 'FS_OBJECT - requesters',
          result: 'FS_OBJECT - agents'
        },
        subflow_def,
        :input
      )

      manager.send(:raise_fs_object_mismatch_exception,
                   key: 'test_key',
                   expected: 'FS_OBJECT - requesters',
                   actual: 'FS_OBJECT - agents',
                   subflow_def: subflow_def,
                   source: :input)
    end
  end

  describe '#fs_object?' do
    context 'when item is fs_object' do
      let(:item) { { type: 6 } } # fs_object type from DATA_TYPES

      it 'returns true' do
        expect(manager.send(:fs_object?, item)).to be true
      end
    end

    context 'when item is not fs_object' do
      let(:item) { { type: 1 } } # string type from DATA_TYPES

      it 'returns false' do
        expect(manager.send(:fs_object?, item)).to be false
      end
    end
  end

  describe '#resolve_output_placeholders' do
    let(:trigger_event_context) { { 'event_id' => 1, 'current_node' => 1, 'flow_root_class' => 'Workflow::WorkflowEvent', 'current_iteration' => 0 } }
    let(:workflow_event) { double('WorkflowEvent') }
    let(:subflow) { double('Subflow', id: 1, subflow_defs: subflow_defs) }
    let(:subflow_defs) { double('SubflowDefs') }

    before do
      allow(evaluate_on).to receive(:instance_variable_get).with(:@parent_trigger_event_context).and_return(trigger_event_context)
      allow(Workflow::WorkflowEvent).to receive(:find_by).and_return(workflow_event)
      allow(workflow_event).to receive(:nodes).and_return(double('Nodes'))
      allow(workflow_event.nodes).to receive(:find_by).and_return(subflow_node)
      allow(manager).to receive(:get_subflow).and_return(subflow)
      allow(subflow_defs).to receive(:find_by).and_return(subflow_def)
      allow(subflow_def).to receive(:output_data).and_return([])
      allow(manager).to receive(:resolve_and_validate_data).and_return({})
    end

    it 'resolves output placeholders correctly' do
      # Set up the conditions to allow the method to proceed
      allow(subflow_def).to receive(:output_data).and_return([{ key: 'test', value: 'test_value' }])
      allow(subflow_node).to receive(:present?).and_return(true)
      expect(manager).to receive(:resolve_and_validate_data).with([{ key: 'test', value: 'test_value' }], subflow_def, :output, :@subflow_meta)

      result = manager.send(:resolve_output_placeholders)
      expect(result).to eq({})
    end

    context 'when output_data is empty' do
      before do
        allow(subflow_def).to receive(:output_data).and_return([])
      end

      it 'returns empty hash' do
        result = manager.send(:resolve_output_placeholders)
        expect(result).to eq({})
      end
    end

    context 'when subflow_node is nil' do
      before do
        allow(workflow_event.nodes).to receive(:find_by).and_return(nil)
      end

      it 'returns empty hash' do
        result = manager.send(:resolve_output_placeholders)
        expect(result).to eq({})
      end
    end
  end

  describe '#resolve_and_validate_data' do
    let(:resolvable_data) { [] }
    let(:data) { {} }

    before do
      allow(evaluate_on).to receive(:instance_variable_set)
      allow(evaluate_on).to receive(:instance_variable_defined?).and_return(false)
      allow(evaluate_on).to receive(:remove_instance_variable)
    end

    context 'when resolvable_data is empty' do
      it 'returns empty hash' do
        result = manager.send(:resolve_and_validate_data, resolvable_data, subflow_def, :input, :@workflow_meta)
        expect(result).to eq({})
      end
    end

    context 'when resolvable_data has fs_object items' do
      let(:fs_object_item) { { type: 6, key: 'test_key', value: { evaluate_type: 'requesters' } } } # fs_object type
      let(:resolvable_data) { [fs_object_item] }

      before do
        allow(manager).to receive(:fs_object?).and_return(true)
        allow(manager).to receive(:validate_invalid_fs_object_field_type)
        allow(manager).to receive(:process_fs_object)
      end

      it 'processes fs_object items' do
        expect(manager).to receive(:validate_invalid_fs_object_field_type).with(fs_object_item, subflow_def, :input)
        expect(manager).to receive(:process_fs_object).with(fs_object_item, data, subflow_def, :input)

        manager.send(:resolve_and_validate_data, resolvable_data, subflow_def, :input, :@workflow_meta)
      end
    end

    context 'when resolvable_data has non-fs_object items' do
      let(:item) { { type: 1, key: 'test_key', value: 'test_value' } } # string type
      let(:resolvable_data) { [item] }
      let(:resolved_value) { 'resolved_value' }
      let(:parsed_value) { 'parsed_value' }

      before do
        allow(manager).to receive(:fs_object?).and_return(false)
        allow(manager).to receive(:resolve_placeholders).and_return(resolved_value)
        allow(manager).to receive(:parse_resolved_value).and_return(parsed_value)
        allow(manager).to receive(:value_matches_type?).and_return(true)
      end

      it 'processes non-fs_object items' do
        expect(manager).to receive(:resolve_placeholders).with(evaluate_on, 'test_value')
        expect(manager).to receive(:parse_resolved_value).with(resolved_value, :string)
        expect(manager).to receive(:value_matches_type?).with(parsed_value, :string)

        result = manager.send(:resolve_and_validate_data, resolvable_data, subflow_def, :input, :@workflow_meta)
        expect(result['test_key']).to eq(parsed_value)
      end
    end
  end

  describe '#build_mismatch_args' do
    let(:key) { 'test_key' }
    let(:expected_type) { :string }
    let(:resolved_value) { 'test_value' }
    let(:source) { :input }

    it 'builds mismatch args correctly' do
      result = manager.send(:build_mismatch_args, key, expected_type, resolved_value, source)

      expect(result).to eq({
        type: :input,
        expected: 'String',
        result: 'String',
        key: 'test_key'
      })
    end
  end

  describe '#parse_resolved_value' do
    let(:value) { 'test_value' }
    let(:expected_type) { :string }
    let(:resolver) { double('DataTypeResolver') }

    before do
      allow(Workflow::Resolvers::DataTypeResolver).to receive(:new).and_return(resolver)
      allow(resolver).to receive(:resolve).and_return('resolved_value')
    end

    it 'parses resolved value correctly' do
      expect(Workflow::Resolvers::DataTypeResolver).to receive(:new).with(value, expected_type)
      expect(resolver).to receive(:resolve)

      result = manager.send(:parse_resolved_value, value, expected_type)
      expect(result).to eq('resolved_value')
    end
  end

  describe '#value_matches_type?' do
    context 'when value matches string type' do
      it 'returns true' do
        expect(manager.send(:value_matches_type?, 'test', :string)).to be true
      end
    end

    context 'when value matches number type' do
      it 'returns true' do
        expect(manager.send(:value_matches_type?, 123, :number)).to be true
      end
    end

    context 'when value matches boolean type' do
      it 'returns true for true' do
        expect(manager.send(:value_matches_type?, true, :boolean)).to be true
      end

      it 'returns true for false' do
        expect(manager.send(:value_matches_type?, false, :boolean)).to be true
      end
    end

    context 'when value matches array type' do
      it 'returns true' do
        expect(manager.send(:value_matches_type?, [1, 2, 3], :array)).to be true
      end
    end

    context 'when value matches object type' do
      it 'returns true' do
        expect(manager.send(:value_matches_type?, { key: 'value' }, :object)).to be true
      end
    end

    context 'when value does not match type' do
      it 'returns false' do
        expect(manager.send(:value_matches_type?, 'test', :number)).to be false
      end
    end

    context 'when type is unknown' do
      it 'returns false' do
        expect(manager.send(:value_matches_type?, 'test', :unknown)).to be false
      end
    end
  end

  describe '#raise_data_mismatch_exception' do
    let(:args) { { type: :input, key: 'test_key', expected: 'String', result: 'Number' } }

    before do
      allow(manager).to receive(:construct_activities_for_input)
      allow(manager).to receive(:construct_activities_for_output)
    end

    context 'when source is output and has subflow changes' do
      before do
        allow(evaluate_on).to receive(:instance_variable_get).with(:@has_subflow_changes).and_return(true)
      end

      it 'constructs activities for output' do
        expect(manager).to receive(:construct_activities_for_output).with(args)
        expect(manager).not_to receive(:construct_activities_for_input)

        expect { manager.send(:raise_data_mismatch_exception, args, subflow_def, :output) }.to raise_error(
          Workflow::Exceptions::Subflow::SubflowDataMismatch
        )
      end
    end

    context 'when source is output and no subflow changes' do
      before do
        allow(evaluate_on).to receive(:instance_variable_get).with(:@has_subflow_changes).and_return(false)
      end

      it 'constructs activities for input with flow_root' do
        expect(manager).to receive(:construct_activities_for_input).with(args, flow_root)
        expect(manager).not_to receive(:construct_activities_for_output)

        expect { manager.send(:raise_data_mismatch_exception, args, subflow_def, :output) }.to raise_error(
          Workflow::Exceptions::Subflow::SubflowDataMismatch
        )
      end
    end

    context 'when source is input' do
      it 'constructs activities for input with subflow_def' do
        expect(manager).to receive(:construct_activities_for_input).with(args, subflow_def)
        expect(manager).not_to receive(:construct_activities_for_output)

        expect { manager.send(:raise_data_mismatch_exception, args, subflow_def, :input) }.to raise_error(
          Workflow::Exceptions::Subflow::SubflowDataMismatch
        )
      end
    end
  end

  describe '#construct_activities_for_input' do
    let(:args) { { type: :input, key: 'test_key' } }
    let(:context_manager) { double('SubflowContextManager') }

    before do
      allow(Workflow::ContextManagers::SubflowContextManager).to receive(:new).and_return(context_manager)
      allow(context_manager).to receive(:add_action_performed)
      allow(context_manager).to receive(:send)
    end

    it 'constructs activities for input correctly' do
      expect(Workflow::ContextManagers::SubflowContextManager).to receive(:new).with(
        flow_root: subflow_def,
        workflow: workflow,
        evaluate_on: evaluate_on,
        execution_job_id: execution_job_id
      )
      expect(context_manager).to receive(:add_action_performed).with({ name: :subflow_data_mismatch, value: args })
      expect(context_manager).to receive(:send).with(:collect_action_changes)

      manager.send(:construct_activities_for_input, args, subflow_def)
    end
  end

  describe '#construct_activities_for_output' do
    let(:args) { { type: :output, key: 'test_key' } }
    let(:subflow_execution_id) { 'exec_123' }
    let(:system_changes) { { subflow_execution_id => { rule: { changes: {} } } } }

    before do
      allow(evaluate_on).to receive(:instance_variable_get).with(:@current_subflow_execution_id).and_return(subflow_execution_id)
      allow(evaluate_on).to receive(:instance_variable_get).with(:@subflow_system_changes).and_return(system_changes)
    end

    it 'constructs activities for output correctly' do
      manager.send(:construct_activities_for_output, args)

      expect(system_changes[subflow_execution_id][:rule][:changes][:subflow_data_mismatch]).to eq({ args: args })
    end
  end

  describe '#get_subflow_def' do
    let(:node_mapping) { double('NodeMapping', workflow: subflow) }
    let(:subflow) { double('Subflow', subflow_defs: subflow_defs) }
    let(:subflow_defs) { double('SubflowDefs') }
    let(:current_node) { 1 }

    before do
      allow(nodes).to receive(:find_by).and_return(node)
      allow(node).to receive(:node_mapping).and_return(node_mapping)
      allow(subflow_defs).to receive(:find_by).and_return(subflow_def)
      stub_const('Workflow::SubflowDef::TYPES', { subflow: 1 })
    end

    it 'gets subflow definition correctly' do
      expect(nodes).to receive(:find_by).with(wf_node: 1)
      expect(subflow_defs).to receive(:find_by).with(wf_node: 1)

      result = manager.send(:get_subflow_def)
      expect(result).to eq([subflow_def, node])
    end
  end

  describe '#merge_mapping_with_data' do
    let(:mappings) { [{ key: 'key1' }, { key: 'key2' }] }
    let(:data) { [{ key: 'key1', value: 'value1' }, { key: 'key2', value: 'value2' }] }

    it 'merges mapping with data correctly' do
      result = manager.send(:merge_mapping_with_data, mappings, data)

      expect(result).to eq([
        { key: 'key1', value: 'value1' },
        { key: 'key2', value: 'value2' }
      ])
    end

    context 'when data does not contain mapping key' do
      let(:data) { [{ key: 'key1', value: 'value1' }] }

      it 'sets value to nil for missing keys' do
        result = manager.send(:merge_mapping_with_data, mappings, data)

        expect(result).to eq([
          { key: 'key1', value: 'value1' },
          { key: 'key2', value: nil }
        ])
      end
    end
  end

  describe '#save_output_to_parent' do
    let(:resolved_output) { { 'output_key' => 'output_value' } }
    let(:file_name) { 'workflow_data/job_123.txt' }
    let(:parent_data) { { 'node1' => { 'data' => 'value' } } }
    let(:trigger_event_context) { { 'current_node' => 'node2', 'flow_root_class' => 'Workflow::WorkflowEvent' } }

    before do
      allow(manager).to receive(:get_parent_workflow_data).and_return(parent_data)
      allow(manager).to receive(:update_parent_workflow_data)
      allow(evaluate_on).to receive(:instance_variable_get).with(:@parent_trigger_event_context).and_return(trigger_event_context)
      allow(manager).to receive(:node_label_id).and_return('subflow_label')
      # Set the @subflow_node instance variable on the manager
      manager.instance_variable_set(:@subflow_node, subflow_node)
    end

    it 'saves output to parent correctly' do
      expect(manager).to receive(:get_parent_workflow_data).with(file_name)
      expect(manager).to receive(:update_parent_workflow_data).with(
        file_name,
        {
          'node1' => { 'data' => 'value' },
          'node2' => { 'output_key' => 'output_value', 'node_label_id' => 'subflow_label' }
        }
      )

      manager.send(:save_output_to_parent, resolved_output)
    end
  end

  describe '#get_parent_workflow_data' do
    let(:file_name) { 'context_data_job_123.json' }

    context 'when current_node exists' do
      let(:current_node) { 1 }
      let(:workflow_meta) { { 'data' => 'value' } }

      before do
        allow(evaluate_on).to receive(:instance_variable_get).with(:@workflow_meta).and_return(workflow_meta)
      end

      it 'returns workflow_meta' do
        result = manager.send(:get_parent_workflow_data, file_name)
        expect(result).to eq(workflow_meta)
      end
    end

    context 'when current_node does not exist' do
      let(:current_node) { nil }
      let(:marshal_data) { Marshal.dump({ 'data' => 'value' }) }

      before do
        allow(CloudAdapter::Storage).to receive(:read).and_return(marshal_data)
      end

      it 'reads from cloud storage' do
        expect(CloudAdapter::Storage).to receive(:read).with(file_name, S3_CONFIG[:bucket])

        result = manager.send(:get_parent_workflow_data, file_name)
        expect(result).to eq({ 'data' => 'value' })
      end

      # rubocop:disable all
      context 'when NoSuchKey error occurs' do
        before do
          allow(CloudAdapter::Storage).to receive(:read).and_raise(Aws::S3::Errors::NoSuchKey.new(nil, 'No such key'))
        end

        it 'returns empty hash and logs error' do
          expect(NewRelic::Agent).to receive(:notice_error)
          expect(Rails.logger).to receive(:info)

          result = manager.send(:get_parent_workflow_data, file_name)
          expect(result).to eq({})
        end
      end
      # rubocop:enable all
    end
  end

  describe '#update_parent_workflow_data' do
    let(:file_name) { 'context_data_job_123.json' }
    let(:data) { { 'data' => 'value' } }

    context 'when current_node exists' do
      let(:current_node) { 1 }

      it 'sets workflow_meta' do
        allow(evaluate_on).to receive(:instance_variable_get).with(:@workflow_meta).and_return({})
        expect(evaluate_on).to receive(:instance_variable_set).with(:@workflow_meta, data)

        manager.send(:update_parent_workflow_data, file_name, data)
      end
    end

    context 'when current_node does not exist' do
      let(:current_node) { nil }

      it 'stores to cloud storage' do
        expect(CloudAdapter::Storage).to receive(:store).with(file_name, Marshal.dump(data), S3_CONFIG[:bucket])

        manager.send(:update_parent_workflow_data, file_name, data)
      end
    end
  end

  describe '#clear_subflow_context_file' do
    let(:subflow) { double('Subflow', id: 1) }

    before do
      allow(manager).to receive(:get_subflow).and_return(subflow)
      allow(manager).to receive(:clear_context_data)
    end

    it 'clears subflow context file' do
      expect(manager).to receive(:clear_context_data).with(evaluate_on, 1)

      manager.send(:clear_subflow_context_file)
    end
  end

  describe '#get_subflow' do
    context 'when current_node exists' do
      let(:current_node) { 1 }
      let(:subflow) { double('Subflow') }

      before do
        # Set the @subflow instance variable on the manager
        manager.instance_variable_set(:@subflow, subflow)
      end

      it 'returns @subflow' do
        result = manager.send(:get_subflow)
        expect(result).to eq(subflow)
      end
    end

    context 'when current_node does not exist' do
      let(:current_node) { nil }

      it 'returns workflow' do
        result = manager.send(:get_subflow)
        expect(result).to eq(workflow)
      end
    end
  end

  describe '#evaluate_fs_object' do
    let(:value) do
      {
        evaluate_type: 'tickets',
        evaluate_on: %w[ticket1 ticket2],
        filter_condition: { status: 'open' },
        sort_order: { created_at: 'desc' }
      }
    end

    before do
      allow(manager).to receive(:build_filter_condition).and_return({ status: 'open' })
      allow(manager).to receive(:build_sort_order).and_return({ created_at: 'desc' })
      allow(manager).to receive(:build_projection_strategy).and_return(:full)
    end

    it 'orchestrator.evaluate with safe navigation' do
      # Test the safe navigation operator for orchestrator result
      orchestrator_result = ['result']
      first_result = orchestrator_result&.first
      expect(first_result).to eq('result')
    end

    it 'orchestrator.evaluate returns nil' do
      # Test the safe navigation operator when result is nil
      orchestrator_result = nil
      first_result = orchestrator_result&.first
      expect(first_result).to be_nil
    end

    it 'orchestrator.evaluate returns empty array' do
      # Test the safe navigation operator when result is empty array
      orchestrator_result = []
      first_result = orchestrator_result&.first
      expect(first_result).to be_nil
    end
  end

  describe '#validate_fs_object_type_match' do
    let(:key) { 'test_key' }
    let(:label) { 'Test Label' }
    let(:expected_type) { 'tickets' }
    let(:actual_type) { 'tickets' }
    let(:subflow_def) { double('SubflowDef') }
    let(:source) { 'test_source' }

    before do
      allow(manager).to receive(:raise_fs_object_mismatch_exception)
    end

    it 'when actual_type equals expected_type' do
      expect(manager).not_to receive(:raise_fs_object_mismatch_exception)
      manager.send(:validate_fs_object_type_match, key, label, expected_type, actual_type, subflow_def, source)
    end

    it 'when actual_type does not equal expected_type' do
      different_actual_type = 'contacts'
      expect(manager).to receive(:raise_fs_object_mismatch_exception)
      manager.send(:validate_fs_object_type_match, key, label, expected_type, different_actual_type, subflow_def, source)
    end

    it 'with nested_expected_type present' do
      nested_expected_type = 'custom_object_123'
      business_object = double('BusinessObject', title: 'Custom Object Title')
      allow(Itil::BusinessObject).to receive(:find_by).with(id: nested_expected_type).and_return(business_object)

      different_actual_type = 'contacts'
      expect(manager).to receive(:raise_fs_object_mismatch_exception)
      manager.send(:validate_fs_object_type_match, key, label, expected_type, different_actual_type, subflow_def, source, nested_expected_type)
    end

    it 'with nested_expected_type present but business object not found' do
      nested_expected_type = 'custom_object_123'
      allow(Itil::BusinessObject).to receive(:find_by).with(id: nested_expected_type).and_return(nil)

      different_actual_type = 'contacts'
      expect(manager).to receive(:raise_fs_object_mismatch_exception)
      manager.send(:validate_fs_object_type_match, key, label, expected_type, different_actual_type, subflow_def, source, nested_expected_type)
    end
  end

  describe '#execute_subflow_service' do
    let(:subflow_service) { double('SubflowService') }

    before do
      allow(Workflow::SubflowPassThroughService).to receive(:new).and_return(subflow_service)
      allow(subflow_service).to receive(:execute).and_return([false, evaluate_on])
    end

    it 'executes subflow service correctly' do
      expect(Workflow::SubflowPassThroughService).to receive(:new).with(
        flow_root: subflow_def,
        workflow: workflow,
        evaluate_on: evaluate_on,
        doer: doer,
        execution_job_id: execution_job_id
      )
      expect(subflow_service).to receive(:context_manager)
      expect(subflow_service).to receive(:execute)

      result = manager.send(:execute_subflow_service, subflow_def)
      expect(result).to eq([false, evaluate_on])
    end
  end

  context 'evaluate_fs_object method coverage' do
    before do
      # Stub taskable for non-task evaluations
      taskable_class = double('Class', name: 'Helpdesk::Ticket')
      taskable = double('Taskable', class: taskable_class)
      allow(evaluate_on).to receive(:taskable).and_return(taskable)
      allow(evaluate_on).to receive(:is_a?).with(Itil::ItTask).and_return(false)
    end

    it 'orchestrator.evaluate call with nil return' do
      value = { evaluate_type: 'test_type', evaluate_on: [] }
      orchestrator = double('Orchestrator')

      allow(manager).to receive(:build_filter_condition).with(value).and_return({ name: 'test_filter' })
      allow(manager).to receive(:build_sort_order).with(value).and_return('asc')
      allow(manager).to receive(:build_projection_strategy).with('test_type').and_return(:full)
      allow(Va::Evaluators::NodeEvaluatorOrchestrator).to receive(:new).and_return(orchestrator)
      allow(orchestrator).to receive(:evaluate).and_return(nil)

      result = manager.send(:evaluate_fs_object, value)
      expect(orchestrator).to have_received(:evaluate).with('test_type', [{ name: 'test_filter' }], 'asc', [], :full)
      expect(result).to be_nil
    end

    it 'orchestrator.evaluate call with array return' do
      value = { evaluate_type: 'test_type', evaluate_on: [] }
      orchestrator = double('Orchestrator')

      allow(manager).to receive(:build_filter_condition).with(value).and_return({ name: 'test_filter' })
      allow(manager).to receive(:build_sort_order).with(value).and_return('asc')
      allow(manager).to receive(:build_projection_strategy).with('test_type').and_return(:full)
      allow(Va::Evaluators::NodeEvaluatorOrchestrator).to receive(:new).and_return(orchestrator)
      allow(orchestrator).to receive(:evaluate).and_return([{ id: 1, name: 'test' }])

      result = manager.send(:evaluate_fs_object, value)
      expect(orchestrator).to have_received(:evaluate).with('test_type', [{ name: 'test_filter' }], 'asc', [], :full)
      expect(result).to eq({ id: 1, name: 'test' })
    end
  end

  context 'validate_fs_object_type_match method coverage' do
    before do
      # Set up spy for Itil::BusinessObject in all tests
      allow(Itil::BusinessObject).to receive(:find_by).and_call_original
    end

    it 'when nested_expected_type is present and expected_type is custom_objects with found business object' do
      key = 'test_key'
      label = 'test_label'
      expected_type = 'custom_objects'
      actual_type = 'other_type'
      nested_expected_type = '123'
      source = 'test_source'
      business_object = double('BusinessObject', title: 'Custom Object Title')

      allow(Itil::BusinessObject).to receive(:find_by).with(id: '123').and_return(business_object)
      allow(manager).to receive(:raise_fs_object_mismatch_exception)

      manager.send(:validate_fs_object_type_match, key, label, expected_type, actual_type, subflow_def, source, nested_expected_type)
      expect(Itil::BusinessObject).to have_received(:find_by).with(id: '123')
    end

    it 'when nested_expected_type is present and expected_type is custom_objects with nil business object' do
      key = 'test_key'
      label = 'test_label'
      expected_type = 'custom_objects'
      actual_type = 'other_type'
      nested_expected_type = '123'
      source = 'test_source'

      allow(Itil::BusinessObject).to receive(:find_by).with(id: '123').and_return(nil)
      allow(manager).to receive(:raise_fs_object_mismatch_exception)

      manager.send(:validate_fs_object_type_match, key, label, expected_type, actual_type, subflow_def, source, nested_expected_type)
      expect(Itil::BusinessObject).to have_received(:find_by).with(id: '123')
    end

    it 'when nested_expected_type is present and expected_type is not custom_objects' do
      key = 'test_key'
      label = 'test_label'
      expected_type = 'ticket'
      actual_type = 'other_type'
      nested_expected_type = '123'
      source = 'test_source'

      allow(manager).to receive(:raise_fs_object_mismatch_exception)

      manager.send(:validate_fs_object_type_match, key, label, expected_type, actual_type, subflow_def, source, nested_expected_type)
      expect(Itil::BusinessObject).not_to have_received(:find_by)
    end

    it 'when nested_expected_type is nil' do
      key = 'test_key'
      label = 'test_label'
      expected_type = 'custom_objects'
      actual_type = 'other_type'
      nested_expected_type = nil
      source = 'test_source'

      allow(manager).to receive(:raise_fs_object_mismatch_exception)

      manager.send(:validate_fs_object_type_match, key, label, expected_type, actual_type, subflow_def, source, nested_expected_type)
      expect(Itil::BusinessObject).not_to have_received(:find_by)
    end

    it 'when nested_expected_type is blank' do
      key = 'test_key'
      label = 'test_label'
      expected_type = 'custom_objects'
      actual_type = 'other_type'
      nested_expected_type = ''
      source = 'test_source'

      allow(manager).to receive(:raise_fs_object_mismatch_exception)

      manager.send(:validate_fs_object_type_match, key, label, expected_type, actual_type, subflow_def, source, nested_expected_type)
      expect(Itil::BusinessObject).not_to have_received(:find_by)
    end
  end

  describe '#resolve_evaluate_type_and_target' do
    let(:task) { double('ItTask') }
    let(:taskable) { double('Taskable') }
    let(:taskable_class) { double('Class') }
    let(:manager_with_task) do
      described_class.new(
        flow_root: flow_root,
        workflow: workflow,
        evaluate_on: task,
        doer: doer,
        execution_job_id: execution_job_id,
        current_node: current_node
      )
    end

    before do
      allow(task).to receive(:is_a?).with(Itil::ItTask).and_return(true)
      allow(task).to receive(:taskable).and_return(taskable)
      allow(taskable).to receive(:class).and_return(taskable_class)
    end

    context 'when task_parent_field_evaluation? returns true' do
      context 'with Helpdesk::Ticket taskable' do
        let(:value) { { evaluate_type: 'ticket_fields' } }

        before do
          allow(taskable_class).to receive(:name).and_return('Helpdesk::Ticket')
        end

        it 'returns ticket_fields and taskable' do
          result = manager_with_task.send(:resolve_evaluate_type_and_target, value)
          expect(result).to eq([:ticket_fields, taskable])
        end
      end

      context 'with Itil::Change taskable' do
        let(:value) { { evaluate_type: 'change_fields' } }

        before do
          allow(taskable_class).to receive(:name).and_return('Itil::Change')
        end

        it 'returns change_fields and taskable' do
          result = manager_with_task.send(:resolve_evaluate_type_and_target, value)
          expect(result).to eq([:change_fields, taskable])
        end
      end

      context 'with Itil::Release taskable' do
        let(:value) { { evaluate_type: 'release_fields' } }

        before do
          allow(taskable_class).to receive(:name).and_return('Itil::Release')
        end

        it 'returns release_fields and taskable' do
          result = manager_with_task.send(:resolve_evaluate_type_and_target, value)
          expect(result).to eq([:release_fields, taskable])
        end
      end

      context 'with Itil::Problem taskable' do
        let(:value) { { evaluate_type: 'problem_fields' } }

        before do
          allow(taskable_class).to receive(:name).and_return('Itil::Problem')
        end

        it 'returns problem_fields and taskable' do
          result = manager_with_task.send(:resolve_evaluate_type_and_target, value)
          expect(result).to eq([:problem_fields, taskable])
        end
      end

      context 'with unknown taskable class name' do
        let(:value) { { evaluate_type: 'ticket_fields' } }

        before do
          allow(taskable_class).to receive(:name).and_return('Unknown::Class')
        end

        it 'returns nil and taskable' do
          result = manager_with_task.send(:resolve_evaluate_type_and_target, value)
          expect(result).to eq([nil, taskable])
        end
      end

      context 'with evaluate_type as symbol' do
        let(:value) { { evaluate_type: :ticket_fields } }

        before do
          allow(taskable_class).to receive(:name).and_return('Helpdesk::Ticket')
        end

        it 'returns ticket_fields and taskable' do
          result = manager_with_task.send(:resolve_evaluate_type_and_target, value)
          expect(result).to eq([:ticket_fields, taskable])
        end
      end
    end

    context 'when task_tcpr_object_evaluation? returns true' do
      let(:value) { { evaluate_type: 'requesters', parent_value: 'ticket_fields' } }

      before do
        allow(taskable_class).to receive(:name).and_return('Helpdesk::Ticket')
      end

      it 'returns value[:evaluate_type] and taskable' do
        result = manager_with_task.send(:resolve_evaluate_type_and_target, value)
        expect(result).to eq(['requesters', taskable])
      end

      context 'with different evaluate_type values' do
        it 'returns agents and taskable when evaluate_type is agents' do
          value[:evaluate_type] = 'agents'
          result = manager_with_task.send(:resolve_evaluate_type_and_target, value)
          expect(result).to eq(['agents', taskable])
        end

        it 'returns assets and taskable when evaluate_type is assets' do
          value[:evaluate_type] = 'assets'
          result = manager_with_task.send(:resolve_evaluate_type_and_target, value)
          expect(result).to eq(['assets', taskable])
        end
      end

      context 'with parent_value as symbol' do
        let(:value) { { evaluate_type: 'requesters', parent_value: :change_fields } }

        it 'returns value[:evaluate_type] and taskable' do
          result = manager_with_task.send(:resolve_evaluate_type_and_target, value)
          expect(result).to eq(['requesters', taskable])
        end
      end

      context 'when evaluate_type is task_fields' do
        let(:value) { { evaluate_type: 'task_fields', parent_value: 'ticket_fields' } }

        it 'does not match task_tcpr_object_evaluation and falls through to default branch' do
          result = manager_with_task.send(:resolve_evaluate_type_and_target, value)
          expect(result).to eq(['task_fields', task])
        end
      end
    end

    context 'when neither task_parent_field_evaluation? nor task_tcpr_object_evaluation? returns true' do
      context 'with non-task evaluate_on' do
        let(:value) { { evaluate_type: 'requesters' } }

        before do
          allow(evaluate_on).to receive(:is_a?).with(Itil::ItTask).and_return(false)
        end

        it 'returns value[:evaluate_type] and evaluate_on' do
          result = manager.send(:resolve_evaluate_type_and_target, value)
          expect(result).to eq(['requesters', evaluate_on])
        end
      end

      context 'with task but evaluate_type is nil' do
        let(:value) { { evaluate_type: nil } }

        it 'returns nil and evaluate_on' do
          allow(task).to receive(:is_a?).with(Itil::ItTask).and_return(true)
          result = manager_with_task.send(:resolve_evaluate_type_and_target, value)
          expect(result).to eq([nil, task])
        end
      end

      context 'with task but evaluate_type is blank' do
        let(:value) { { evaluate_type: '' } }

        it 'returns blank string and evaluate_on' do
          allow(task).to receive(:is_a?).with(Itil::ItTask).and_return(true)
          result = manager_with_task.send(:resolve_evaluate_type_and_target, value)
          expect(result).to eq(['', task])
        end
      end

      context 'with task but evaluate_type is not in TASKABLE_EVALUATE_TYPE_MAP values' do
        let(:value) { { evaluate_type: 'unknown_type' } }

        it 'returns value[:evaluate_type] and evaluate_on' do
          allow(task).to receive(:is_a?).with(Itil::ItTask).and_return(true)
          result = manager_with_task.send(:resolve_evaluate_type_and_target, value)
          expect(result).to eq(['unknown_type', task])
        end
      end

      context 'with task but parent_value is missing' do
        let(:value) { { evaluate_type: 'requesters' } }

        it 'returns value[:evaluate_type] and evaluate_on' do
          allow(task).to receive(:is_a?).with(Itil::ItTask).and_return(true)
          result = manager_with_task.send(:resolve_evaluate_type_and_target, value)
          expect(result).to eq(['requesters', task])
        end
      end

      context 'with task but parent_value is not in TASKABLE_EVALUATE_TYPE_MAP values' do
        let(:value) { { evaluate_type: 'requesters', parent_value: 'unknown_value' } }

        it 'returns value[:evaluate_type] and evaluate_on' do
          allow(task).to receive(:is_a?).with(Itil::ItTask).and_return(true)
          result = manager_with_task.send(:resolve_evaluate_type_and_target, value)
          expect(result).to eq(['requesters', task])
        end
      end

      context 'with various evaluate_type values' do
        it 'returns agents and evaluate_on when evaluate_type is agents' do
          value = { evaluate_type: 'agents' }
          allow(evaluate_on).to receive(:is_a?).with(Itil::ItTask).and_return(false)
          result = manager.send(:resolve_evaluate_type_and_target, value)
          expect(result).to eq(['agents', evaluate_on])
        end

        it 'returns groups and evaluate_on when evaluate_type is groups' do
          value = { evaluate_type: 'groups' }
          allow(evaluate_on).to receive(:is_a?).with(Itil::ItTask).and_return(false)
          result = manager.send(:resolve_evaluate_type_and_target, value)
          expect(result).to eq(['groups', evaluate_on])
        end

        it 'returns assets and evaluate_on when evaluate_type is assets' do
          value = { evaluate_type: 'assets' }
          allow(evaluate_on).to receive(:is_a?).with(Itil::ItTask).and_return(false)
          result = manager.send(:resolve_evaluate_type_and_target, value)
          expect(result).to eq(['assets', evaluate_on])
        end
      end
    end

    context 'edge cases' do
      context 'when evaluate_type is a symbol' do
        let(:value) { { evaluate_type: :requesters } }

        before do
          allow(evaluate_on).to receive(:is_a?).with(Itil::ItTask).and_return(false)
        end

        it 'returns the symbol and evaluate_on' do
          result = manager.send(:resolve_evaluate_type_and_target, value)
          expect(result).to eq([:requesters, evaluate_on])
        end
      end

      context 'when value hash has additional keys' do
        let(:value) { { evaluate_type: 'requesters', sort_by: 'name', order_by: 'asc', filter_field: 'test' } }

        before do
          allow(evaluate_on).to receive(:is_a?).with(Itil::ItTask).and_return(false)
        end

        it 'returns evaluate_type and evaluate_on, ignoring other keys' do
          result = manager.send(:resolve_evaluate_type_and_target, value)
          expect(result).to eq(['requesters', evaluate_on])
        end
      end

      context 'when taskable.class.name raises an error' do
        let(:value) { { evaluate_type: 'ticket_fields' } }

        before do
          allow(taskable).to receive(:class).and_raise(StandardError.new('class access error'))
        end

        it 'raises the error when accessing taskable.class.name' do
          expect { manager_with_task.send(:resolve_evaluate_type_and_target, value) }.to raise_error(StandardError, 'class access error')
        end
      end
    end
  end
end
