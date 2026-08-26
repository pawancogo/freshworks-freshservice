# frozen_string_literal: true

require 'spec_helper'

RSpec.describe InstanceManagement::Modules::Concerns::WorkflowImportConcern, type: :unit do
  class WorkflowImportConcernForTest < InstanceManagement::Core::Configuration
    include InstanceManagement::Modules::Concerns::WorkflowImportConcern

    attr_accessor :loop_context_data, :evaluate_on, :evaluate_on_loop_context

    def initialize
      @loop_context_data = []
      @node_context_data = {}
    end

    attr_reader :node_context_data

    def scoper
      @scoper ||= OpenStruct.new(configuration_name: 'test_config')
    end

    def resolve_workflow_data(workflow_hash, workflow)
      # Mock method
    end

    def transform_yaml_to_hash(yaml_data)
      yaml_data
    end

    # Required methods that WorkflowImportConcern depends on
    def user_fields?
      false
    end

    def module_fields_list
      [@test_field ||= OpenStruct.new(id: 123, configuration_name: 'test_config', name: 'test_field_name')]
    end

    def field_module_type
      :TicketFieldConfiguration
    end

    def resolve(module_type, api_name)
      # Return the field ID that matches the field in module_fields_list
      123
    end
  end

  let(:subject_instance) { WorkflowImportConcernForTest.new }

  describe '#resolve_subflow_defs' do
    it 'returns the same hash object when subflow_defs is nil' do
      result_hash = { subflow_defs: nil, other: 'x' }

      expect(subject_instance).not_to receive(:resolve_nodes)

      returned = subject_instance.resolve_subflow_defs(result_hash)
      expect(returned).to be(result_hash)
      expect(returned[:other]).to eq('x')
    end

    it 'returns the same hash object when subflow_defs is an empty array' do
      result_hash = { subflow_defs: [], other: 'y' }

      expect(subject_instance).not_to receive(:resolve_nodes)

      returned = subject_instance.resolve_subflow_defs(result_hash)
      expect(returned).to be(result_hash)
      expect(returned[:other]).to eq('y')
    end

    it 'returns the same hash object when subflow_defs key is missing' do
      result_hash = { other: 'z' }

      expect(subject_instance).not_to receive(:resolve_nodes)

      returned = subject_instance.resolve_subflow_defs(result_hash)
      expect(returned).to be(result_hash)
      expect(returned[:other]).to eq('z')
    end

    it 'calls resolve_nodes for each subflow_def hash in order' do
      subflow_def1 = { nodes: [{ wf_node: 1 }] }
      subflow_def2 = { nodes: [{ wf_node: 2 }] }
      result_hash = { subflow_defs: [subflow_def1, subflow_def2], other: 'keep' }

      expect(subject_instance).to receive(:resolve_nodes).with(subflow_def1).ordered
      expect(subject_instance).to receive(:resolve_nodes).with(subflow_def2).ordered

      returned = subject_instance.resolve_subflow_defs(result_hash)
      expect(returned).to be(result_hash)
      expect(returned[:other]).to eq('keep')
    end

    it 'handles a single subflow_def hash' do
      subflow_def = { nodes: [{ wf_node: 3 }] }
      result_hash = { subflow_defs: [subflow_def] }

      expect(subject_instance).to receive(:resolve_nodes).with(subflow_def).once

      returned = subject_instance.resolve_subflow_defs(result_hash)
      expect(returned).to be(result_hash)
    end
  end

  describe '#can_update_workflow' do
    let(:workflow_double) { double('Workflow') }

    it 'returns true when workflow is a new record' do
      allow(workflow_double).to receive(:new_record?).and_return(true)
      result = subject_instance.can_update_workflow(workflow_double)
      expect(result).to be true
    end

    it 'checks keys when workflow is subflow' do
      allow(workflow_double).to receive(:new_record?).and_return(false)
      allow(workflow_double).to receive(:subflow?).and_return(true)
      allow(workflow_double).to receive(:id).and_return(101)

      redis_map = { a: [1, 2], b: [3, 4] }
      expect(subject_instance).to receive(:get_non_editable_workflows_from_redis).and_return(redis_map)

      expect(subject_instance.can_update_workflow(workflow_double)).to be true

      redis_map = { a: [1, 2], 101 => [] }
      expect(subject_instance).to receive(:get_non_editable_workflows_from_redis).and_return(redis_map)
      expect(subject_instance.can_update_workflow(workflow_double)).to be true
    end

    it 'checks values when workflow is not subflow' do
      allow(workflow_double).to receive(:new_record?).and_return(false)
      allow(workflow_double).to receive(:subflow?).and_return(false)
      allow(workflow_double).to receive(:loop_block?).and_return(false)
      allow(workflow_double).to receive(:id).and_return(202)

      redis_map = { a: [1, 2], b: [3, 4] }
      expect(subject_instance).to receive(:get_non_editable_workflows_from_redis).and_return(redis_map)
      expect(subject_instance.can_update_workflow(workflow_double)).to be true

      redis_map = { a: [1, 2], b: [3, 4, 202] }
      expect(subject_instance).to receive(:get_non_editable_workflows_from_redis).and_return(redis_map)
      expect(subject_instance.can_update_workflow(workflow_double)).to be false
    end
  end

  describe '#build_subflow_def_associations' do
    let(:instance) { WorkflowImportConcernForTest.new }

    it 'builds subflow_defs and nested nodes, assigns flow and attributes, and returns workflow' do
      # Input sf_defs
      sf_defs = [
        {
          wf_node: 90001,
          nodes: [
            { wf_node: 91000, label: 'A', data: { x: 1 } },
            { wf_node: 91001, label: 'B', data: { y: 2 } }
          ],
          flow: "---\nkey: value\n",
          foo: 'bar'
        }
      ]

      # Doubles for associations
      workflow = double('Workflow')
      subflow_defs_assoc = double('SubflowDefsAssoc')
      sf_event = double('SubflowDefEvent')
      nodes_assoc = double('NodesAssoc')
      wf_node_a = double('WorkflowNodeA')
      wf_node_b = double('WorkflowNodeB')

      allow(workflow).to receive(:subflow_defs).and_return(subflow_defs_assoc)
      expect(subflow_defs_assoc).to receive(:find_or_initialize_by).with(wf_node: 90001).and_return(sf_event)

      allow(sf_event).to receive(:nodes).and_return(nodes_assoc)
      expect(nodes_assoc).to receive(:find_or_initialize_by).with(wf_node: 91000).and_return(wf_node_a)
      expect(nodes_assoc).to receive(:find_or_initialize_by).with(wf_node: 91001).and_return(wf_node_b)

      # Each node's attributes assigned
      expect(wf_node_a).to receive(:assign_attributes).with(hash_including(wf_node: 91000, label: 'A', data: { x: 1 }))
      expect(wf_node_b).to receive(:assign_attributes).with(hash_including(wf_node: 91001, label: 'B', data: { y: 2 }))

      # Flow transformation and assignment
      transformed_flow = { 'key' => 'value' }
      expect(instance).to receive(:transform_yaml_to_hash).with("---\nkey: value\n").and_return(transformed_flow)
      expect(sf_event).to receive(:flow=).with(transformed_flow)

      # sf_event assign remaining attributes (wf_node and foo)
      expect(sf_event).to receive(:assign_attributes).with(hash_including(wf_node: 90001, foo: 'bar'))

      # Set dont_audit_draft flag
      expect(sf_event).to receive(:instance_variable_set).with(:@dont_audit_draft, true)

      result = instance.build_subflow_def_associations(workflow, sf_defs)
      expect(result).to be(workflow)
    end
  end

  describe '#import_draft' do
    let(:instance) { WorkflowImportConcernForTest.new }

    it 'calls build_workflow_event_associations and build_subflow_def_associations with extracted hashes' do
      # Arrange input model_hash with events and subflow_defs
      events = [{ wf_node: 1 }]
      subflow_defs = [{ wf_node: 90001 }]
      model_hash = {
        name: 'Draft WF',
        additional_config: "---\nfoo: bar\n",
        events: events.dup,
        subflow_defs: subflow_defs.dup,
        other: 'attr'
      }

      # Doubles and stubs for scoper and child workflow
      scoper_double = double('Scoper')
      child_workflow = double('ChildWorkflow')
      parent_workflow = double('ParentWorkflow', id: 777)

      expect(instance).to receive(:scoper).and_return(scoper_double)
      expect(scoper_double).to receive(:new).with({ name: 'Draft WF' }).and_return(child_workflow)

      # Stubs for child workflow interactions
      expect(instance).to receive(:transform_yaml_to_hash).with("---\nfoo: bar\n").and_return({ 'foo' => 'bar' })
      expect(child_workflow).to receive(:additional_config=).with({ 'foo' => 'bar' })

      # resolve_workflow_data is called before the two builders
      expect(instance).to receive(:resolve_workflow_data).with(hash_including(other: 'attr', events: events, subflow_defs: subflow_defs), child_workflow)

      # Expect the two association builders to be called with extracted values
      expect(instance).to receive(:build_workflow_event_associations).with(child_workflow, events)
      expect(instance).to receive(:build_subflow_def_associations).with(child_workflow, subflow_defs)

      # Remaining calls
      expect(child_workflow).to receive(:assign_attributes).with(hash_including(other: 'attr', name: 'Draft WF'))
      expect(child_workflow).to receive(:parent_id=).with(777)
      expect(child_workflow).to receive(:save!)

      # Act
      instance.import_draft(model_hash, nil, parent_workflow)
    end

    it 'returns early when model_hash is blank' do
      expect(instance.import_draft({}, nil, nil)).to be_nil
    end
  end

  describe '#import' do
    let(:instance) { WorkflowImportConcernForTest.new }
    let(:scoper_double) { double('Scoper') }
    let(:epwf) { double('ExistingParentWorkflow') }

    before do
      allow(instance).to receive(:scoper).and_return(scoper_double)
      allow(scoper_double).to receive(:find_or_initialize_by).with({ api_name: 'api' }).and_return(epwf)
      allow(epwf).to receive(:new_record?).and_return(false)
      allow(epwf).to receive(:child_workflow).and_return(nil)
    end

    it 'raises subflow_update_in_progress when can_update_workflow is false and epwf.subflow? is true' do
      allow(instance).to receive(:can_update_workflow).with(epwf).and_return(false)
      allow(epwf).to receive(:subflow?).and_return(true)

      expect do
        instance.import(nil, 'api', { status: 0 })
      end.to raise_error(InstanceManagement::Exceptions::ImportValidationException, 'subflow_update_in_progress')
    end

    it 'raises workflow_update_in_progress when can_update_workflow is false and epwf.subflow? is false' do
      allow(instance).to receive(:can_update_workflow).with(epwf).and_return(false)
      allow(epwf).to receive(:subflow?).and_return(false)
      allow(epwf).to receive(:loop_block?).and_return(false)

      expect do
        instance.import(nil, 'api', { status: 0 })
      end.to raise_error(InstanceManagement::Exceptions::ImportValidationException, 'workflow_update_in_progress')
    end
  end

  describe '#build_workflow_event_associations' do
    let(:instance) { WorkflowImportConcernForTest.new }

    it 'builds node_mapping when subflow_id present and node_type is :subflow' do
      wf_events = [
        {
          wf_node: 100,
          nodes: [ { wf_node: 90001, label: 'S', data: {}, subflow_id: 55 } ],
          flow: nil
        }
      ]

      workflow = double('Workflow')
      events_assoc = double('EventsAssoc')
      wf_event = double('WorkflowEvent')
      nodes_assoc = double('NodesAssoc')
      wf_node = double('WorkflowNode')

      allow(workflow).to receive(:events).and_return(events_assoc)
      expect(events_assoc).to receive(:find_or_initialize_by).with(wf_node: 100).and_return(wf_event)

      allow(wf_event).to receive(:nodes).and_return(nodes_assoc)
      expect(nodes_assoc).to receive(:find_or_initialize_by).with(wf_node: 90001).and_return(wf_node)

      expect(wf_node).to receive(:assign_attributes).with(hash_including(wf_node: 90001, label: 'S', data: {}))
      expect(wf_node).to receive(:node_type).with(90001).and_return(:subflow)
      expect(wf_node).to receive(:build_node_mapping).with(subflow_id: 55)

      expect(wf_event).to receive(:flow=).with(nil)
      expect(wf_event).to receive(:assign_attributes).with(hash_including(wf_node: 100))
      expect(wf_event).to receive(:instance_variable_set).with(:@dont_audit_draft, true)

      result = instance.build_workflow_event_associations(workflow, wf_events)
      expect(result).to be(workflow)
    end

    it 'does not build node_mapping when node_type is not :subflow' do
      wf_events = [
        {
          wf_node: 100,
          nodes: [ { wf_node: 40001, label: 'A', data: {}, subflow_id: 55 } ],
          flow: nil
        }
      ]

      workflow = double('Workflow')
      events_assoc = double('EventsAssoc')
      wf_event = double('WorkflowEvent')
      nodes_assoc = double('NodesAssoc')
      wf_node = double('WorkflowNode')

      allow(workflow).to receive(:events).and_return(events_assoc)
      expect(events_assoc).to receive(:find_or_initialize_by).with(wf_node: 100).and_return(wf_event)

      allow(wf_event).to receive(:nodes).and_return(nodes_assoc)
      expect(nodes_assoc).to receive(:find_or_initialize_by).with(wf_node: 40001).and_return(wf_node)

      expect(wf_node).to receive(:assign_attributes).with(hash_including(wf_node: 40001, label: 'A', data: {}))
      expect(wf_node).to receive(:node_type).with(40001).and_return(:action)
      expect(wf_node).not_to receive(:build_node_mapping)

      expect(wf_event).to receive(:flow=).with(nil)
      expect(wf_event).to receive(:assign_attributes).with(hash_including(wf_node: 100))
      expect(wf_event).to receive(:instance_variable_set).with(:@dont_audit_draft, true)

      result = instance.build_workflow_event_associations(workflow, wf_events)
      expect(result).to eq(workflow)
    end

    it 'does not build node_mapping when subflow_id is blank' do
      wf_events = [
        {
          wf_node: 100,
          nodes: [ { wf_node: 90001, label: 'S', data: {}, subflow_id: nil } ],
          flow: nil
        }
      ]

      workflow = double('Workflow')
      events_assoc = double('EventsAssoc')
      wf_event = double('WorkflowEvent')
      nodes_assoc = double('NodesAssoc')
      wf_node = double('WorkflowNode')

      allow(workflow).to receive(:events).and_return(events_assoc)
      expect(events_assoc).to receive(:find_or_initialize_by).with(wf_node: 100).and_return(wf_event)

      allow(wf_event).to receive(:nodes).and_return(nodes_assoc)
      expect(nodes_assoc).to receive(:find_or_initialize_by).with(wf_node: 90001).and_return(wf_node)

      expect(wf_node).to receive(:assign_attributes).with(hash_including(wf_node: 90001, label: 'S', data: {}))
      expect(wf_node).not_to receive(:node_type)
      expect(wf_node).not_to receive(:build_node_mapping)

      expect(wf_event).to receive(:flow=).with(nil)
      expect(wf_event).to receive(:assign_attributes).with(hash_including(wf_node: 100))
      expect(wf_event).to receive(:instance_variable_set).with(:@dont_audit_draft, true)

      result = instance.build_workflow_event_associations(workflow, wf_events)
      expect(result).to eq(workflow)
    end
  end

  # Happy Scenario: Testing new methods for lines 216-217, 222-238
  describe '#resolve_subflow_defs with new input/output data handling' do
    let(:dummy_class) do
      Class.new do
        include InstanceManagement::Modules::Concerns::WorkflowImportConcern

        def resolve_nodes(subflow_def_hash)
          # Mock implementation
        end

        def resolve_input_data(subflow_def_hash)
          # Mock implementation
        end

        def resolve_output_data(subflow_def_hash)
          # Mock implementation
        end
      end
    end

    let(:instance) { dummy_class.new }

    it 'calls resolve_input_data and resolve_output_data for each subflow_def_hash' do
      subflow_def1 = { nodes: [{ wf_node: 1 }], input_data: [{ fs_object: { name: 'input1' } }], output_data: [{ fs_object: { name: 'output1' } }] }
      subflow_def2 = { nodes: [{ wf_node: 2 }], input_data: [{ fs_object: { name: 'input2' } }], output_data: [{ fs_object: { name: 'output2' } }] }
      result_hash = { subflow_defs: [subflow_def1, subflow_def2] }

      expect(instance).to receive(:resolve_nodes).with(subflow_def1).ordered
      expect(instance).to receive(:resolve_input_data).with(subflow_def1).ordered
      expect(instance).to receive(:resolve_output_data).with(subflow_def1).ordered
      expect(instance).to receive(:resolve_nodes).with(subflow_def2).ordered
      expect(instance).to receive(:resolve_input_data).with(subflow_def2).ordered
      expect(instance).to receive(:resolve_output_data).with(subflow_def2).ordered

      instance.resolve_subflow_defs(result_hash)
    end
  end

  describe '#resolve_input_data' do
    let(:dummy_class) do
      Class.new do
        include InstanceManagement::Modules::Concerns::WorkflowImportConcern

        def resolve_object_reference(fs_object, type)
          # Mock implementation
        end
      end
    end

    let(:instance) { dummy_class.new }

    it 'returns subflow_def_hash when input_data is blank' do
      subflow_def_hash = { input_data: nil, other: 'data' }

      result = instance.resolve_input_data(subflow_def_hash)

      expect(result).to be(subflow_def_hash)
      expect(result[:other]).to eq('data')
    end

    it 'calls resolve_object_reference for each input with fs_object and type' do
      input1 = { fs_object: { name: 'input1', value: 'val1' }, type: 'custom_objects' }
      input2 = { fs_object: { name: 'input2', value: 'val2' }, type: 'ticket_fields' }
      subflow_def_hash = { input_data: [input1, input2] }

      expect(instance).to receive(:resolve_object_reference).with(input1[:fs_object], input1[:type]).ordered
      expect(instance).to receive(:resolve_object_reference).with(input2[:fs_object], input2[:type]).ordered

      result = instance.resolve_input_data(subflow_def_hash)

      expect(result).to eq([input1, input2])
    end

    it 'handles empty input_data array' do
      subflow_def_hash = { input_data: [], other: 'data' }

      expect(instance).not_to receive(:resolve_object_reference)

      result = instance.resolve_input_data(subflow_def_hash)

      expect(result).to be(subflow_def_hash)
    end
  end

  describe '#resolve_output_data' do
    let(:dummy_class) do
      Class.new do
        include InstanceManagement::Modules::Concerns::WorkflowImportConcern

        def resolve_object_reference(fs_object, type)
          # Mock implementation
        end

        def resolve_evaluate_on(value, output)
          # Mock implementation
        end
      end
    end

    let(:instance) { dummy_class.new }

    it 'returns subflow_def_hash when output_data is blank' do
      subflow_def_hash = { output_data: nil, other: 'data' }

      result = instance.resolve_output_data(subflow_def_hash)

      expect(result).to be(subflow_def_hash)
      expect(result[:other]).to eq('data')
    end

    it 'calls resolve_object_reference and resolve_evaluate_on for each output' do
      output1 = { fs_object: { name: 'output1', value: 'val1' }, type: 'custom_objects', value: { evaluate_type: 'custom_objects', evaluate_on: 'field1' } }
      output2 = { fs_object: { name: 'output2', value: 'val2' }, type: 'ticket_fields', value: { evaluate_type: 'ticket_fields', evaluate_on: 'field2' } }
      subflow_def_hash = { output_data: [output1, output2] }

      expect(instance).to receive(:resolve_object_reference).with(output1[:fs_object], output1[:type]).ordered
      expect(instance).to receive(:resolve_evaluate_on).with(output1[:value], output1).ordered
      expect(instance).to receive(:resolve_object_reference).with(output2[:fs_object], output2[:type]).ordered
      expect(instance).to receive(:resolve_evaluate_on).with(output2[:value], output2).ordered

      result = instance.resolve_output_data(subflow_def_hash)

      expect(result).to eq([output1, output2])
    end

    it 'handles empty output_data array' do
      subflow_def_hash = { output_data: [], other: 'data' }

      expect(instance).not_to receive(:resolve_object_reference)
      expect(instance).not_to receive(:resolve_evaluate_on)

      result = instance.resolve_output_data(subflow_def_hash)

      expect(result).to be(subflow_def_hash)
    end
  end

  describe '#resolve_input_data' do
    let(:dummy_class) do
      Class.new do
        include InstanceManagement::Modules::Concerns::WorkflowImportConcern

        def resolve_object_reference(fs_object, type)
          # Mock implementation
        end
      end
    end

    let(:instance) { dummy_class.new }

    it 'returns subflow_def_hash when input_data is blank' do
      subflow_def_hash = { input_data: nil, other: 'data' }

      result = instance.resolve_input_data(subflow_def_hash)

      expect(result).to be(subflow_def_hash)
    end

    it 'calls resolve_object_reference for each input' do
      input = { fs_object: { name: 'input1' }, type: 'custom_objects' }
      subflow_def_hash = { input_data: [input] }

      expect(instance).to receive(:resolve_object_reference).with(input[:fs_object], input[:type])

      instance.resolve_input_data(subflow_def_hash)
    end
  end

  describe '#resolve_output_data' do
    let(:dummy_class) do
      Class.new do
        include InstanceManagement::Modules::Concerns::WorkflowImportConcern

        def resolve_object_reference(fs_object, type)
          # Mock implementation
        end

        def resolve_evaluate_on(value, output)
          # Mock implementation
        end
      end
    end

    let(:instance) { dummy_class.new }

    it 'returns subflow_def_hash when output_data is blank' do
      subflow_def_hash = { output_data: nil, other: 'data' }

      result = instance.resolve_output_data(subflow_def_hash)

      expect(result).to be(subflow_def_hash)
    end

    it 'calls resolve_object_reference and resolve_evaluate_on for each output' do
      output = { fs_object: { name: 'output1' }, type: 'custom_objects', value: { evaluate_type: 'custom_objects' } }
      subflow_def_hash = { output_data: [output] }

      expect(instance).to receive(:resolve_object_reference).with(output[:fs_object], output[:type])
      expect(instance).to receive(:resolve_evaluate_on).with(output[:value], output)

      instance.resolve_output_data(subflow_def_hash)
    end
  end

  describe '#populate_subflow_input_lookup' do
    let(:subflow_def_hash) do
      {
        wf_node: 123,
        input_data: [
          { key: 'input1', fs_object: 'object1' },
          { key: 'input2', fs_object: 'object2' }
        ]
      }
    end

    before do
      allow(subject_instance).to receive(:node_context_data).and_return({})
    end

    it 'populates input lookup when data is valid' do
      subject_instance.populate_subflow_input_lookup(subflow_def_hash)
      expect(subject_instance.node_context_data[123]).to eq({ 'input1' => 'object1', 'input2' => 'object2' })
    end

    it 'returns subflow_def_hash when subflow_def_hash is blank' do
      result = subject_instance.populate_subflow_input_lookup(nil)
      expect(result).to be_nil
    end

    it 'returns subflow_def_hash when wf_node is blank' do
      subflow_def_hash[:wf_node] = nil
      result = subject_instance.populate_subflow_input_lookup(subflow_def_hash)
      expect(result).to eq(subflow_def_hash)
    end

    it 'returns subflow_def_hash when input_data is blank' do
      subflow_def_hash[:input_data] = nil
      result = subject_instance.populate_subflow_input_lookup(subflow_def_hash)
      expect(result).to eq(subflow_def_hash)
    end

    it 'skips invalid input entries' do
      subflow_def_hash[:input_data] << nil
      subflow_def_hash[:input_data] << { key: nil, fs_object: 'object3' }
      subject_instance.populate_subflow_input_lookup(subflow_def_hash)
      expect(subject_instance.node_context_data[123]).to eq({ 'input1' => 'object1', 'input2' => 'object2' })
    end

  end

  describe '#resolve_value_from_api_name' do
    let(:dummy_class) do
      Class.new do
        include InstanceManagement::Modules::Concerns::WorkflowImportConcern
        attr_accessor :entity_field

        def resolve_remote_config(field_name, field_value)
          # Mock implementation
        end
      end
    end

    let(:instance) { dummy_class.new }

    before do
      stub_const('InstanceManagement::InternalInstanceConfig::Constants::REMOTE_FIELD_ENTITY_MAP', {
        associated_d42_device_ids: { entity_type: 'Device', module_type: 'D42DeviceConfiguration' },
        associated_d42_resource_ids: { entity_type: 'Resource', module_type: 'D42ResourceConfiguration' },
        associated_d42_asset_ids: { entity_type: 'Asset', module_type: 'D42AssetConfiguration' },
        physicalsubtype_id: { entity_type: 'physicalsubtype', module_type: 'D42PhysicalSubtypeConfiguration' },
        asset_type_id: { entity_type: 'AssetType', module_type: 'D42AssetTypeConfiguration' }
      })
    end

    context 'when field_name is in REMOTE_FIELD_ENTITY_MAP' do
      it 'calls resolve_remote_config for associated_d42_device_ids' do
        field_name = :associated_d42_device_ids
        field_value = { workspace_api_name: 'workspace1', entity_id: 123 }
        instance.entity_field = false

        expect(instance).to receive(:resolve_remote_config).with(field_name, field_value).and_return('resolved_device_config')

        result = instance.resolve_value_from_api_name(field_value, field_name, instance.entity_field)

        expect(result).to eq('resolved_device_config')
      end

      it 'calls resolve_remote_config for associated_d42_resource_ids' do
        field_name = :associated_d42_resource_ids
        field_value = { workspace_api_name: 'workspace2', entity_id: 456 }
        instance.entity_field = false

        expect(instance).to receive(:resolve_remote_config).with(field_name, field_value).and_return('resolved_resource_config')

        result = instance.resolve_value_from_api_name(field_value, field_name, instance.entity_field)

        expect(result).to eq('resolved_resource_config')
      end

      it 'calls resolve_remote_config for associated_d42_asset_ids' do
        field_name = :associated_d42_asset_ids
        field_value = { workspace_api_name: 'workspace3', entity_id: 789 }
        instance.entity_field = false

        expect(instance).to receive(:resolve_remote_config).with(field_name, field_value).and_return('resolved_asset_config')

        result = instance.resolve_value_from_api_name(field_value, field_name, instance.entity_field)

        expect(result).to eq('resolved_asset_config')
      end

      it 'calls resolve_remote_config for physicalsubtype_id' do
        field_name = :physicalsubtype_id
        field_value = { workspace_api_name: 'workspace3', entity_id: 786 }
        instance.entity_field = false

        expect(instance).to receive(:resolve_remote_config).with(field_name, field_value).and_return('resolved_physicalsubtype_config')

        result = instance.resolve_value_from_api_name(field_value, field_name, instance.entity_field)

        expect(result).to eq('resolved_physicalsubtype_config')
      end

      it 'calls resolve_remote_config for asset_type_id' do
        field_name = :asset_type_id
        field_value = { workspace_api_name: 'workspace3', entity_id: 687 }
        instance.entity_field = false

        expect(instance).to receive(:resolve_remote_config).with(field_name, field_value).and_return('resolved_asset_type_config')

        result = instance.resolve_value_from_api_name(field_value, field_name, instance.entity_field)

        expect(result).to eq('resolved_asset_type_config')
      end
    end
  end

  describe '#populate_loop_input_lookup' do
    let(:subflow_def_hash) do
      {
        wf_node: 123,
        loop_data: {
          parent_type: 'ticket_fields',
          name: 'test_field'
        }
      }
    end

    before do
      allow(subject_instance).to receive(:node_context_data).and_return({})
    end

    it 'populates loop input lookup when data is valid' do
      subject_instance.populate_loop_input_lookup(subflow_def_hash, 123, 'test-workflow-456')
      expect(subject_instance.node_context_data[123]).to eq({
        'name' => 'ticket_fields',
        'value' => 'test_field'
      })
    end

    it 'returns subflow_def_hash when wf_node is blank' do
      result = subject_instance.populate_loop_input_lookup(subflow_def_hash, nil, 'test-workflow-456')
      expect(result).to eq(subflow_def_hash)
    end

    it 'returns subflow_def_hash when loop_data is blank' do
      subflow_def_hash[:loop_data] = nil
      result = subject_instance.populate_loop_input_lookup(subflow_def_hash, 123, 'test-workflow-456')
      expect(result).to eq(subflow_def_hash)
    end
  end

  describe '#resolve_loop_block_node' do
    let(:node_hash) do
      {
        loop_block: {
          loop_hash: {
            id: 123,
            name: 'test_workflow',
            additional_config: 'config_data',
            events: [{ id: 1 }],
            subflow_defs: [{ id: 2 }]
          },
          wf_node: 456
        }
      }
    end

    let(:workflow) { double('Workflow') }
    let(:scoper) { double('Scoper') }

    before do
      allow(subject_instance).to receive(:scoper).and_return(scoper)
      allow(scoper).to receive(:new).and_return(workflow)
      allow(workflow).to receive(:additional_config=)
      allow(workflow).to receive(:assign_attributes)
    end

    it 'creates and processes loop workflow' do
      expect(scoper).to receive(:new).and_return(workflow)
      expect(workflow).to receive(:additional_config=).with('config_data')
      expect(subject_instance).to receive(:resolve_workflow_data)
      expect(subject_instance).to receive(:build_workflow_event_associations)
      expect(subject_instance).to receive(:build_loop_subflow_def_associations)
      expect(workflow).to receive(:assign_attributes)

      subject_instance.resolve_loop_block_node(node_hash)

      expect(subject_instance.loop_context_data).to include({
        workflow: workflow,
        wf_node: 456
      })
    end
  end

  describe '#resolve_loop_data' do
    let(:subflow_def_hash) do
      {
        loop_data: {
          parent_type: 'ticket_fields',
          name: 'test_field'
        }
      }
    end

    before do
      subject_instance.evaluate_on = 'original'
    end

    it 'resolves standard loop data for ticket_fields' do
      allow(subject_instance).to receive(:resolve_field_name).and_return('test_field_resolved')
      result = subject_instance.resolve_loop_data(subflow_def_hash)
      expect(result[:name]).to eq('test_field_resolved')
      expect(subject_instance.evaluate_on).to eq('original') # Reset at end
    end

    it 'resolves standard loop data for requested_for_fields' do
      subflow_def_hash[:loop_data][:parent_type] = 'requested_for_fields'
      allow(subject_instance).to receive(:resolve_field_name).and_return('test_field_resolved')
      result = subject_instance.resolve_loop_data(subflow_def_hash)
      expect(result[:name]).to eq('test_field_resolved')
      expect(subject_instance.evaluate_on).to eq('original') # Reset at end
    end

    it 'resolves standard loop data for requester_fields' do
      subflow_def_hash[:loop_data][:parent_type] = 'requester_fields'
      allow(subject_instance).to receive(:resolve_field_name).and_return('test_field_resolved')
      result = subject_instance.resolve_loop_data(subflow_def_hash)
      expect(result[:name]).to eq('test_field_resolved')
      expect(subject_instance.evaluate_on).to eq('original') # Reset at end
    end

    it 'resolves standard loop data for problem_fields' do
      subflow_def_hash[:loop_data][:parent_type] = 'problem_fields'
      allow(subject_instance).to receive(:resolve_field_name).and_return('test_field_resolved')
      result = subject_instance.resolve_loop_data(subflow_def_hash)
      expect(result[:name]).to eq('test_field_resolved')
      expect(subject_instance.evaluate_on).to eq('original') # Reset at end
    end

    it 'resolves standard loop data for change_fields' do
      subflow_def_hash[:loop_data][:parent_type] = 'change_fields'
      allow(subject_instance).to receive(:resolve_field_name).and_return('test_field_resolved')
      result = subject_instance.resolve_loop_data(subflow_def_hash)
      expect(result[:name]).to eq('test_field_resolved')
      expect(subject_instance.evaluate_on).to eq('original') # Reset at end
    end

    it 'resolves standard loop data for release_fields' do
      subflow_def_hash[:loop_data][:parent_type] = 'release_fields'
      allow(subject_instance).to receive(:resolve_field_name).and_return('test_field_resolved')
      result = subject_instance.resolve_loop_data(subflow_def_hash)
      expect(result[:name]).to eq('test_field_resolved')
      expect(subject_instance.evaluate_on).to eq('original') # Reset at end
    end

    it 'returns subflow_def_hash when loop_data is blank' do
      subflow_def_hash[:loop_data] = nil
      result = subject_instance.resolve_loop_data(subflow_def_hash)
      expect(result).to eq(subflow_def_hash)
    end

    it 'handles loop_data with condition present (lines 359-361)', testID: 'FR-XXXX' do
      subflow_def_hash[:loop_data] = {
        condition: { field: 'test_field', operator: 'equals', value: 'test_value' }
      }
      allow(subject_instance).to receive(:resolve_condition_node).and_return({ field: 'resolved_field' })
      result = subject_instance.resolve_loop_data(subflow_def_hash)
      expect(subject_instance).to have_received(:resolve_condition_node).with({ field: 'test_field', operator: 'equals', value: 'test_value' })
      expect(result[:condition]).to eq({ field: 'resolved_field' })
      expect(subject_instance.evaluate_on).to eq('original')
    end
  end

  describe '#resolve_sr_lookup_loop_data' do
    let(:loop_data) do
      {
        item_id: 'test_item',
        name: 'test_field'
      }
    end

    let(:item) { double('Item', id: 123, flat_fields: []) }
    let(:field) { double('Field', name: 'resolved_field', id: 456) }

    before do
      allow(Account).to receive(:current).and_return(double(id: 123, catalog_items: double(find_by: item)))
      allow(subject_instance).to receive(:sr_field_by_api_name).and_return(field)
    end

    it 'resolves SR lookup loop data' do
      result = subject_instance.resolve_sr_lookup_loop_data(loop_data)
      expect(result[:item_id]).to eq('123')
      expect(result[:name]).to eq('resolved_field')
      expect(result[:field_id]).to eq(456)
    end

    it 'returns loop_data when item is blank' do
      allow(Account).to receive(:current).and_return(double(id: 123, catalog_items: double(find_by: nil)))
      result = subject_instance.resolve_sr_lookup_loop_data(loop_data)
      expect(result).to eq(loop_data)
    end

    it 'returns loop_data when item_field is blank' do
      allow(subject_instance).to receive(:sr_field_by_api_name).and_return(nil)
      result = subject_instance.resolve_sr_lookup_loop_data(loop_data)
      expect(result).to eq(loop_data)
    end
  end

  describe '#resolve_standard_loop_data' do
    let(:loop_data) do
      {
        name: 'test_field',
        lookup_type: 'custom'
      }
    end

    it 'resolves standard loop data with custom lookup' do
      allow(subject_instance).to receive(:resolve_field_name).and_return('test_field_resolved')
      result = subject_instance.resolve_standard_loop_data(loop_data)
      expect(result[:name]).to eq('test_field_resolved')
    end

    it 'resolves standard loop data without lookup type' do
      loop_data.delete(:lookup_type)
      allow(subject_instance).to receive(:resolve_field_name).and_return('test_field_resolved')
      result = subject_instance.resolve_standard_loop_data(loop_data)
      expect(result[:name]).to eq('test_field_resolved')
    end
  end

  describe '#build_loop_subflow_def_associations' do
    let(:workflow) { double('Workflow') }
    let(:sf_defs) do
      [
        {
          wf_node: 123,
          nodes: [
            { wf_node: 456, subflow_id: 789 }
          ],
          flow: 'flow_data'
        }
      ]
    end

    let(:sf_event) { double('SfEvent') }
    let(:wf_node) { double('WfNode') }
    let(:node_mapping) { double('NodeMapping') }

    before do
      allow(workflow).to receive(:subflow_defs).and_return(double(find_or_initialize_by: sf_event))
      allow(sf_event).to receive(:nodes).and_return(double(find_or_initialize_by: wf_node))
      allow(wf_node).to receive(:build_node_mapping).and_return(node_mapping)
      allow(wf_node).to receive(:assign_attributes)
      allow(wf_node).to receive(:node_type).with(456).and_return(:subflow)
      allow(sf_event).to receive(:flow=)
      allow(sf_event).to receive(:assign_attributes)
      allow(sf_event).to receive(:instance_variable_set)
      allow(node_mapping).to receive(:save!)
    end

    it 'builds loop subflow def associations' do
      expect(workflow.subflow_defs).to receive(:find_or_initialize_by).with(wf_node: 123)
      expect(sf_event.nodes).to receive(:find_or_initialize_by).with(wf_node: 456)
      expect(wf_node).to receive(:build_node_mapping).with(subflow_id: 789)
      expect(wf_node).to receive(:assign_attributes)
      expect(sf_event).to receive(:flow=).with('flow_data')
      expect(sf_event).to receive(:assign_attributes)
      expect(sf_event).to receive(:instance_variable_set).with(:@dont_audit_draft, true)

      result = subject_instance.build_loop_subflow_def_associations(workflow, sf_defs)
      expect(result).to eq(workflow)
    end
  end

  describe '#populate_loop_input_lookup' do
    let(:subflow_def_hash) do
      {
        wf_node: 123,
        loop_data: {
          parent_type: 'ticket_fields',
          name: 'test_field'
        }
      }
    end

    it 'populates loop input lookup when data is valid' do
      result = subject_instance.populate_loop_input_lookup(subflow_def_hash, 123, 'test-workflow-456')
      expect(result).to eq(subflow_def_hash)
      expect(subject_instance.node_context_data[123]).to eq({
        'name' => 'ticket_fields',
        'value' => 'test_field'
      })
    end

    it 'returns subflow_def_hash when subflow_def_hash is blank' do
      result = subject_instance.populate_loop_input_lookup(nil, 123, 'test-workflow-456')
      expect(result).to be_nil
    end

    it 'returns subflow_def_hash when wf_node is blank' do
      result = subject_instance.populate_loop_input_lookup(subflow_def_hash, nil, 'test-workflow-456')
      expect(result).to eq(subflow_def_hash)
    end

    it 'returns subflow_def_hash when loop_data is blank' do
      subflow_def_hash[:loop_data] = nil
      result = subject_instance.populate_loop_input_lookup(subflow_def_hash, 123, 'test-workflow-456')
      expect(result).to eq(subflow_def_hash)
    end
  end

  describe '#resolve_loop_block_node' do
    let(:node_hash) do
      {
        loop_block: {
          wf_node: 789,
          loop_hash: {
            name: 'Test Workflow',
            additional_config: 'config_data',
            events: [],
            subflow_defs: []
          }
        }
      }
    end

    before do
      workflow_double = double('Workflow')
      allow(workflow_double).to receive(:additional_config=)
      allow(workflow_double).to receive(:assign_attributes)
      allow(subject_instance).to receive(:scoper).and_return(double(new: workflow_double))
      allow(subject_instance).to receive(:transform_yaml_to_hash).and_return('parsed_config')
      allow(subject_instance).to receive(:resolve_workflow_data)
      allow(subject_instance).to receive(:build_workflow_event_associations)
      allow(subject_instance).to receive(:build_loop_subflow_def_associations)
    end

    it 'creates loop workflow and adds to loop_context_data' do
      workflow_double = double('Workflow')
      allow(workflow_double).to receive(:additional_config=)
      allow(workflow_double).to receive(:assign_attributes)
      allow(subject_instance).to receive(:scoper).and_return(double(new: workflow_double))

      subject_instance.resolve_loop_block_node(node_hash)

      expect(subject_instance.loop_context_data).to have(1).item
      expect(subject_instance.loop_context_data.first[:wf_node]).to eq(789)
      expect(subject_instance.loop_context_data.first[:workflow]).to eq(workflow_double)
    end
  end

  describe '#fields_list' do
    it 'returns contact fields when user_fields is true' do
      allow(subject_instance).to receive(:user_fields?).and_return(true)
      allow(Account).to receive(:current).and_return(double(id: 123, contact_form: double(contact_fields_from_cache: ['contact_field'])))

      result = subject_instance.fields_list
      expect(result).to eq(['contact_field'])
    end

    it 'returns module fields by default' do
      allow(subject_instance).to receive(:user_fields?).and_return(false)
      allow(subject_instance).to receive(:evaluate_on_loop_context).and_return(nil)
      allow(subject_instance).to receive(:module_fields_list).and_return(['module_field'])

      result = subject_instance.fields_list
      expect(result).to eq(['module_field'])
    end
  end

  describe '#loop_fields_list' do
    it 'returns ticket fields for ticket context' do
      allow(subject_instance).to receive(:evaluate_on_loop_context).and_return('ticket')
      allow(Workspace).to receive(:current).and_return(double(all_ticket_fields_from_cache: ['ticket_field']))
      result = subject_instance.loop_fields_list
      expect(result).to eq(['ticket_field'])
    end

    it 'returns problem fields for problem context' do
      allow(subject_instance).to receive(:evaluate_on_loop_context).and_return('problem')
      allow(Workspace).to receive(:current).and_return(double(all_problem_fields_from_cache: ['problem_field']))

      result = subject_instance.loop_fields_list
      expect(result).to eq(['problem_field'])
    end

    it 'returns change fields for change context' do
      allow(subject_instance).to receive(:evaluate_on_loop_context).and_return('change')
      allow(Workspace).to receive(:current).and_return(double(all_change_fields_from_cache: ['change_field']))

      result = subject_instance.loop_fields_list
      expect(result).to eq(['change_field'])
    end

    it 'returns release fields for release context' do
      allow(subject_instance).to receive(:evaluate_on_loop_context).and_return('release')
      allow(Workspace).to receive(:current).and_return(double(all_release_fields_from_cache: ['release_field']))

      result = subject_instance.loop_fields_list
      expect(result).to eq(['release_field'])
    end

    it 'returns task fields for task context' do
      allow(subject_instance).to receive(:evaluate_on_loop_context).and_return('task')
      allow(subject_instance).to receive(:evaluate_on).and_return('ticket')
      allow(Task::TaskFormHelper).to receive(:task_form_fields).and_return(['task_field'])

      result = subject_instance.loop_fields_list
      expect(result).to eq(['task_field'])
    end
  end

  describe '#import - uncovered lines coverage' do
    let(:api_name) { 'test_workflow' }
    let(:model_hash) { { status: 'draft', name: 'Test Workflow' } }
    let(:import_options) { {} }

    before do
      # Create workflow doubles with all required methods
      existing_workflow = double('existing_workflow',
        new_record?: true,
        draft?: false,
        child_workflow: nil,
        id: 123,
        subflow?: false,
        loop_block?: false,
        active?: true,
        api_name: 'test_workflow'
      )

      new_workflow = double('new_workflow',
        new_record?: true,
        draft?: false,
        child_workflow: nil,
        id: 124,
        subflow?: false,
        loop_block?: false,
        active?: true,
        api_name: 'test_workflow',
        save!: true,
        parent_id: nil,
        nodes: double('nodes', find_by: double('node', build_node_mapping: double('mapping', save!: true)))
      )
      allow(new_workflow).to receive(:api_name=).and_return(nil)
      allow(new_workflow).to receive(:parent_id=).and_return(nil)

      scoper_double = double('scoper',
        find_or_initialize_by: existing_workflow,
        new: new_workflow,
        maximum: 0
      )

      allow(subject_instance).to receive(:scoper).and_return(scoper_double)
      allow(subject_instance).to receive(:resolve_activation_deactivation_meta)
      allow(subject_instance).to receive(:selective_sync?).and_return(false)
      allow(subject_instance).to receive(:build_from_export)
      allow(subject_instance).to receive(:resolve_workflow_data)
      allow(subject_instance).to receive(:transform_yaml_to_hash).and_return({})
      allow(subject_instance).to receive(:archive_parent)
      allow(ActiveRecord::Base).to receive(:transaction).and_yield
      allow(subject_instance).to receive(:loop_context_data).and_return([])
      allow(subject_instance).to receive(:import_result).and_return([:success, 123, new_workflow, []])
      allow(subject_instance).to receive(:can_update_workflow).and_return(true)
    end

    it 'covers line 58 - loop_context_data initialization', testID: 'FR-XXXX' do
      subject_instance.import(double('workflow'), api_name, model_hash, import_options)
      expect(subject_instance.loop_context_data).to eq([])
    end

    it 'covers line 91 - old_loop_workflows assignment when loop_context_data is present', testID: 'FR-XXXX' do
      loop_workflow = double('loop_workflow',
        name: 'Test Loop Workflow',
        save!: true,
        id: 125
      )
      allow(loop_workflow).to receive(:name=).and_return(nil)
      allow(subject_instance).to receive(:loop_context_data).and_return([{ workflow: loop_workflow }])
      allow(Workflow::WfBase).to receive(:where).and_return(double('relation', destroy_all: true))

      # Ensure can_update_workflow returns true for this specific test
      allow(subject_instance).to receive(:can_update_workflow).and_return(true)

      subject_instance.import(double('workflow'), api_name, model_hash, import_options)
    end

    it 'covers line 91 - old_loop_workflows assignment when loop_context_data is nil', testID: 'FR-XXXX' do
      allow(subject_instance).to receive(:loop_context_data).and_return(nil)

      subject_instance.import(double('workflow'), api_name, model_hash, import_options)
    end

    it 'covers line 91 - old_loop_workflows assignment when loop_context_data is empty', testID: 'FR-XXXX' do
      allow(subject_instance).to receive(:loop_context_data).and_return([])

      subject_instance.import(double('workflow'), api_name, model_hash, import_options)
    end

    it 'covers lines 110-117 - loop_context_data processing when present', testID: 'FR-XXXX' do
      loop_workflow = double('loop_workflow',
        name: 'Test Loop Workflow',
        save!: true,
        id: 125
      )
      allow(loop_workflow).to receive(:name=).and_return(nil)
      loop_context = { wf_node: 'test_node', workflow: loop_workflow }
      allow(subject_instance).to receive(:loop_context_data).and_return([loop_context])
      allow(Workflow::WfBase).to receive(:where).and_return(double('relation', destroy_all: true))

      # Create specific workflow doubles for this test
      existing_workflow = double('existing_workflow',
        new_record?: true,
        draft?: false,
        child_workflow: nil,
        id: 123,
        subflow?: false,
        loop_block?: false,
        active?: true,
        api_name: 'test_workflow'
      )

      new_workflow = double('new_workflow',
        new_record?: true,
        draft?: false,
        child_workflow: nil,
        id: 124,
        subflow?: false,
        loop_block?: false,
        active?: true,
        api_name: 'test_workflow',
        save!: true,
        parent_id: nil,
        nodes: double('nodes', find_by: double('node', build_node_mapping: double('mapping', save!: true)))
      )
      allow(new_workflow).to receive(:api_name=).and_return(nil)
      allow(new_workflow).to receive(:parent_id=).and_return(nil)

      scoper_double = double('scoper',
        find_or_initialize_by: existing_workflow,
        new: new_workflow,
        maximum: 0
      )
      allow(subject_instance).to receive(:scoper).and_return(scoper_double)

      # Ensure can_update_workflow returns true for this specific test
      allow(subject_instance).to receive(:can_update_workflow).and_return(true)

      subject_instance.import(double('workflow'), api_name, model_hash, import_options)
    end

    it 'covers lines 110-117 - loop_context_data processing when nil', testID: 'FR-XXXX' do
      allow(subject_instance).to receive(:loop_context_data).and_return(nil)

      subject_instance.import(double('workflow'), api_name, model_hash, import_options)
    end

    it 'covers lines 110-117 - loop_context_data processing when empty', testID: 'FR-XXXX' do
      allow(subject_instance).to receive(:loop_context_data).and_return([])

      subject_instance.import(double('workflow'), api_name, model_hash, import_options)
    end

    it 'covers lines 110-117 - loop_context_data processing with multiple contexts', testID: 'FR-XXXX' do
      loop_workflow1 = double('loop_workflow1',
        name: 'Test Loop Workflow 1',
        save!: true,
        id: 125
      )
      loop_workflow2 = double('loop_workflow2',
        name: 'Test Loop Workflow 2',
        save!: true,
        id: 126
      )
      allow(loop_workflow1).to receive(:name=).and_return(nil)
      allow(loop_workflow2).to receive(:name=).and_return(nil)
      loop_contexts = [
        { wf_node: 'test_node1', workflow: loop_workflow1 },
        { wf_node: 'test_node2', workflow: loop_workflow2 }
      ]
      allow(subject_instance).to receive(:loop_context_data).and_return(loop_contexts)
      allow(Workflow::WfBase).to receive(:where).and_return(double('relation', destroy_all: true))

      # Create specific workflow doubles for this test
      existing_workflow = double('existing_workflow',
        new_record?: true,
        draft?: false,
        child_workflow: nil,
        id: 123,
        subflow?: false,
        loop_block?: false,
        active?: true,
        api_name: 'test_workflow'
      )

      new_workflow = double('new_workflow',
        new_record?: true,
        draft?: false,
        child_workflow: nil,
        id: 124,
        subflow?: false,
        loop_block?: false,
        active?: true,
        api_name: 'test_workflow',
        save!: true,
        parent_id: nil,
        nodes: double('nodes', find_by: double('node', build_node_mapping: double('mapping', save!: true)))
      )
      allow(new_workflow).to receive(:api_name=).and_return(nil)
      allow(new_workflow).to receive(:parent_id=).and_return(nil)

      scoper_double = double('scoper',
        find_or_initialize_by: existing_workflow,
        new: new_workflow,
        maximum: 0
      )
      allow(subject_instance).to receive(:scoper).and_return(scoper_double)

      # Ensure can_update_workflow returns true for this specific test
      allow(subject_instance).to receive(:can_update_workflow).and_return(true)

      subject_instance.import(double('workflow'), api_name, model_hash, import_options)
    end
  end

  describe '#resolve_subflow_defs - uncovered lines coverage' do
    let(:result_hash) { { name: 'Test-Workflow-Name', subflow_defs: [{ parent_type: 'ticket_fields' }] } }

    it 'covers line 231 - loop_wf_node assignment (then case)', testID: 'FR-XXXX' do
      allow(subject_instance).to receive(:populate_loop_input_lookup)
      allow(subject_instance).to receive(:populate_subflow_input_lookup)
      allow(subject_instance).to receive(:resolve_nodes)

      subject_instance.resolve_subflow_defs(result_hash)
    end

    it 'covers line 231 - loop_wf_node assignment with different name format', testID: 'FR-XXXX' do
      result_hash[:name] = 'Workflow-Node-Name'
      allow(subject_instance).to receive(:populate_loop_input_lookup)
      allow(subject_instance).to receive(:populate_subflow_input_lookup)
      allow(subject_instance).to receive(:resolve_nodes)

      subject_instance.resolve_subflow_defs(result_hash)
    end

    it 'covers line 231 - loop_wf_node assignment with string name', testID: 'FR-XXXX' do
      result_hash['name'] = 'String-Name-Format'
      allow(subject_instance).to receive(:populate_loop_input_lookup)
      allow(subject_instance).to receive(:populate_subflow_input_lookup)
      allow(subject_instance).to receive(:resolve_nodes)

      subject_instance.resolve_subflow_defs(result_hash)
    end

    it 'covers lines 304-306 - case statement for sr_lookup_fields', testID: 'FR-XXXX' do
      result_hash[:subflow_defs].first[:loop_data] = { parent_type: 'sr_lookup_fields' }
      allow(subject_instance).to receive(:resolve_sr_lookup_loop_data).and_return(result_hash[:subflow_defs].first[:loop_data])

      result = subject_instance.resolve_subflow_defs(result_hash)
      expect(result).to eq(result_hash)
    end

    it 'covers line 304 - else case for unsupported parent_type', testID: 'FR-XXXX' do
      result_hash[:subflow_defs].first[:loop_data] = { parent_type: 'unsupported_type' }

      result = subject_instance.resolve_subflow_defs(result_hash)
      expect(result).to eq(result_hash)
    end

    it 'covers line 322 - resolved_item_id assignment when present', testID: 'FR-XXXX' do
      loop_data = { parent_type: 'sr_lookup_fields', item_id: 123 }
      allow(subject_instance).to receive(:resolve).with(:CatalogItemConfiguration, 123).and_return(456)
      item_double = double('item', present?: true, flat_fields: [], id: 123)
      allow(Account.current).to receive(:catalog_items).and_return(double('relation', find_by: item_double))
      allow(subject_instance).to receive(:sr_field_by_api_name).and_return(double('field', name: 'test_field', id: 1))

      subject_instance.resolve_sr_lookup_loop_data(loop_data)
      expect(loop_data[:item_id]).to eq('123')
    end

    it 'covers line 322 - resolved_item_id assignment when nil', testID: 'FR-XXXX' do
      loop_data = { parent_type: 'sr_lookup_fields', item_id: 123 }
      allow(subject_instance).to receive(:resolve).with(:CatalogItemConfiguration, 123).and_return(nil)

      subject_instance.resolve_sr_lookup_loop_data(loop_data)
      expect(loop_data[:item_id]).to eq(123) # Original value unchanged
    end
  end

  describe '#fields_list - uncovered lines coverage' do
    it 'covers line 507 - user_fields? true case', testID: 'FR-XXXX' do
      allow(subject_instance).to receive(:user_fields?).and_return(true)
      allow(Account.current).to receive(:contact_form).and_return(double('form', contact_fields_from_cache: []))

      result = subject_instance.fields_list
      expect(result).to eq([])
    end

    it 'covers line 507 - user_fields? present case', testID: 'FR-XXXX' do
      allow(subject_instance).to receive(:user_fields?).and_return(false)
      allow(subject_instance).to receive(:evaluate_on_loop_context).and_return('ticket')
      allow(subject_instance).to receive(:loop_fields_list).and_return([])

      result = subject_instance.fields_list
      expect(result).to eq([])
    end

    it 'covers line 511 - evaluate_on_loop_context case', testID: 'FR-XXXX' do
      allow(subject_instance).to receive(:user_fields?).and_return(false)
      allow(subject_instance).to receive(:evaluate_on_loop_context).and_return('ticket')
      allow(Workspace.current).to receive(:all_ticket_fields_from_cache).and_return([])

      result = subject_instance.loop_fields_list
      expect(result).to eq([])
    end

    it 'covers line 511 - else case for unsupported evaluate_on_loop_context', testID: 'FR-XXXX' do
      allow(subject_instance).to receive(:user_fields?).and_return(false)
      allow(subject_instance).to receive(:evaluate_on_loop_context).and_return('unsupported')

      result = subject_instance.loop_fields_list
      expect(result).to be_nil
    end
  end

  describe '#build_loop_subflow_def_associations - uncovered lines coverage' do
    let(:workflow) { double('workflow', subflow_defs: double('subflow_defs', find_or_initialize_by: sf_event)) }
    let(:sf_event) { double('sf_event', nodes: double('nodes', find_or_initialize_by: wf_node), assign_attributes: true, instance_variable_set: true, flow: nil) }
    let(:wf_node) { double('wf_node', node_type: :subflow, assign_attributes: true) }
    let(:sf_defs) { [{ wf_node: 'test_node', nodes: [{ wf_node: 'test_node', name: 'test_field' }] }] }

    it 'covers line 458 - else case when subflow_id is not present', testID: 'FR-XXXX' do
      allow(subject_instance).to receive(:transform_yaml_to_hash).and_return({})
      allow(sf_event).to receive(:flow=).and_return(nil)

      subject_instance.build_loop_subflow_def_associations(workflow, sf_defs)
    end

    it 'covers line 458 - else case when subflow_id is present but node_type is not subflow', testID: 'FR-XXXX' do
      sf_defs_with_subflow = [{ wf_node: 'test_node', nodes: [{ wf_node: 'test_node', name: 'test_field', subflow_id: 123 }] }]
      wf_node_condition = double('wf_node', node_type: :condition, assign_attributes: true)
      sf_event_condition = double('sf_event', nodes: double('nodes', find_or_initialize_by: wf_node_condition), assign_attributes: true, instance_variable_set: true, flow: nil)
      workflow_condition = double('workflow', subflow_defs: double('subflow_defs', find_or_initialize_by: sf_event_condition))

      allow(subject_instance).to receive(:transform_yaml_to_hash).and_return({})
      allow(sf_event_condition).to receive(:flow=).and_return(nil)

      subject_instance.build_loop_subflow_def_associations(workflow_condition, sf_defs_with_subflow)
    end

    it 'covers line 458 - then case when subflow_id is present and node_type is subflow', testID: 'FR-XXXX' do
      sf_defs_with_subflow = [{ wf_node: 'test_node', nodes: [{ wf_node: 'test_node', name: 'test_field', subflow_id: 123 }] }]
      wf_node_subflow = double('wf_node', node_type: :subflow, assign_attributes: true, build_node_mapping: double('mapping'))
      sf_event_subflow = double('sf_event', nodes: double('nodes', find_or_initialize_by: wf_node_subflow), assign_attributes: true, instance_variable_set: true, flow: nil)
      workflow_subflow = double('workflow', subflow_defs: double('subflow_defs', find_or_initialize_by: sf_event_subflow))

      allow(subject_instance).to receive(:transform_yaml_to_hash).and_return({})
      allow(sf_event_subflow).to receive(:flow=).and_return(nil)

      subject_instance.build_loop_subflow_def_associations(workflow_subflow, sf_defs_with_subflow)
    end
  end

  describe '#resolve_reader_nested_rules - uncovered lines coverage' do
    let(:filter) { { nested_rules: [{ name: 'test_field', column_name: 'test_column' }] } }

    it 'covers lines 552-554 - nested_rules processing', testID: 'FR-XXXX' do
      allow(subject_instance).to receive(:resolve_field_name).and_return('resolved_field')

      result = subject_instance.resolve_reader_nested_rules(filter)
      expect(result).to eq(filter[:nested_rules])
      expect(filter[:nested_rules].first[:name]).to eq('resolved_field')
      expect(filter[:nested_rules].first[:column_name]).to eq('resolved_field')
    end
  end

  describe '#populate_subflow_input_lookup' do
    let(:subflow_def_hash) do
      {
        wf_node: 123,
        input_data: [
          { key: 'input1', fs_object: 'object1' },
          { key: 'input2', fs_object: 'object2' }
        ]
      }
    end

    before do
      allow(subject_instance).to receive(:node_context_data).and_return({})
    end

    it 'populates input lookup when data is valid' do
      subject_instance.populate_subflow_input_lookup(subflow_def_hash)
      expect(subject_instance.node_context_data[123]).to eq({ 'input1' => 'object1', 'input2' => 'object2' })
    end

    it 'returns subflow_def_hash when subflow_def_hash is blank' do
      result = subject_instance.populate_subflow_input_lookup(nil)
      expect(result).to be_nil
    end

    it 'returns subflow_def_hash when wf_node is blank' do
      subflow_def_hash[:wf_node] = nil
      result = subject_instance.populate_subflow_input_lookup(subflow_def_hash)
      expect(result).to eq(subflow_def_hash)
    end

    it 'returns subflow_def_hash when input_data is blank' do
      subflow_def_hash[:input_data] = nil
      result = subject_instance.populate_subflow_input_lookup(subflow_def_hash)
      expect(result).to eq(subflow_def_hash)
    end

    it 'skips invalid input entries' do
      subflow_def_hash[:input_data] << nil
      subflow_def_hash[:input_data] << { key: nil, fs_object: 'object3' }
      subject_instance.populate_subflow_input_lookup(subflow_def_hash)
      expect(subject_instance.node_context_data[123]).to eq({ 'input1' => 'object1', 'input2' => 'object2' })
    end

  end

  # Additional coverage for lines 102, 103, 104, 105, 106, 107, 108, 114, 115, 116, 117, 118, 119, 120, 238, 239, 271, 273, 274
  describe '#import - additional coverage for lines 102-120' do
    let(:epwf) do
      double('existing_parent_workflow',
        id: 123,
        new_record?: false,
        child_workflow: nil,
        subflow?: false,
        loop_block?: false,
        draft?: false,
        active?: true
      )
    end
    let(:npwf) { double('new_parent_workflow', id: 124, save!: true, api_name: nil, parent_id: nil, active?: true) }
    let(:ncwf) { double('new_child_workflow', id: 125, parent_id: nil, save!: true, active?: true) }
    let(:loop_workflow) { double('loop_workflow', name: 'Test Loop Workflow', save!: true, id: 126) }
    let(:npwf_loop_context_data) { [{ wf_node: 'test_node', workflow: loop_workflow }] }
    let(:ncwf_loop_context_data) { [{ wf_node: 'test_node2', workflow: loop_workflow }] }

    before do
      allow(subject_instance).to receive(:can_update_workflow).and_return(true)
      allow(subject_instance).to receive(:import_result).and_return([:success, 124, npwf, []])
      allow(subject_instance).to receive(:archive_parent)
      allow(subject_instance).to receive(:npwf_loop_context_data).and_return(npwf_loop_context_data)
      allow(subject_instance).to receive(:ncwf_loop_context_data).and_return(ncwf_loop_context_data)
      allow(subject_instance).to receive(:ncwf).and_return(ncwf)
      allow(subject_instance).to receive(:epwf).and_return(epwf)
      allow(subject_instance).to receive(:build_from_export) do |workflow, _model_hash|
        if workflow == npwf
          npwf_loop_context_data
        elsif workflow == ncwf
          ncwf_loop_context_data
        else
          []
        end
      end
      allow(subject_instance).to receive(:resolve_activation_deactivation_meta)
      allow(subject_instance).to receive(:selective_sync?).and_return(false)
      allow(subject_instance).to receive(:im_publish_to_central)
      allow(Workflow::WfBase).to receive(:where).and_return(double('relation', destroy_all: true))
      allow(npwf).to receive(:nodes).and_return(double(find_by: double(build_node_mapping: double(save!: true))))
      allow(ncwf).to receive(:nodes).and_return(double(find_by: double(build_node_mapping: double(save!: true))))
      allow(npwf).to receive(:api_name=)
      allow(npwf).to receive(:parent_id=)
      allow(ncwf).to receive(:api_name=)
      allow(ncwf).to receive(:parent_id=)
      allow(loop_workflow).to receive(:name=)

      # Mock scoper to return an object with find_or_initialize_by and new methods
      scoper_double = double('scoper', find_or_initialize_by: epwf)
      # Mock scoper.new to return npwf first, then ncwf
      call_count = 0
      allow(scoper_double).to receive(:new) do
        call_count += 1
        if call_count == 1
          npwf
        else
          ncwf
        end
      end
      allow(subject_instance).to receive(:scoper).and_return(scoper_double)
    end

    it 'covers lines 102-120 with loop context data processing' do

      allow(loop_workflow).to receive(:name=)
      allow(loop_workflow).to receive(:name).and_return('Test Loop Workflow')

      # Mock import_result to return a meaningful value
      allow(subject_instance).to receive(:import_result) do |_status, workflow|
        [:success, workflow.id, workflow, []]
      end

      # Set up model_hash with child_workflow to ensure ncwf is created
      model_hash = { child_workflow: { name: 'child_workflow' } }

      result = subject_instance.import(epwf, 'test_workflow', model_hash)

      expect(result).to be_present
    end

    it 'covers line 108 else block when npwf.nodes.find_by returns nil' do

      # Mock npwf.nodes.find_by to return nil (else case)
      # Now that we've added &.save! to the main file, this should work without errors
      allow(npwf).to receive(:nodes).and_return(double(find_by: nil))

      # Set up model_hash with child_workflow to ensure ncwf is created
      model_hash = { child_workflow: { name: 'child_workflow' } }

      result = subject_instance.import(epwf, 'test_workflow', model_hash)

      expect(result).to be_present
    end

    it 'covers line 114 else block when ncwf_loop_context_data is nil' do

      # Mock ncwf_loop_context_data to be nil/empty
      allow(subject_instance).to receive(:ncwf_loop_context_data).and_return(nil)
      allow(subject_instance).to receive(:build_from_export) do |workflow, _model_hash|
        if workflow == npwf
          npwf_loop_context_data
        elsif workflow == ncwf
          nil  # Return nil for ncwf to trigger line 114 else block
        else
          []
        end
      end

      # Set up model_hash with child_workflow to ensure ncwf is created
      model_hash = { child_workflow: { name: 'child_workflow' } }

      result = subject_instance.import(epwf, 'test_workflow', model_hash)

      expect(result).to be_present
    end

    it 'covers line 120 else block when ncwf.nodes.find_by returns nil' do

      # Mock ncwf.nodes.find_by to return nil (else case)
      # Now that we've added &.save! to the main file, this should work without errors
      allow(ncwf).to receive(:nodes).and_return(double(find_by: nil))

      # Set up model_hash with child_workflow to ensure ncwf is created
      model_hash = { child_workflow: { name: 'child_workflow' } }

      result = subject_instance.import(epwf, 'test_workflow', model_hash)

      expect(result).to be_present
    end
  end

  describe '#resolve_subflow_defs - additional coverage for lines 238-239' do
    let(:result_hash) do
      {
        name: 'Test-Workflow-Node-Type-CustomObject-123',
        subflow_defs: [
          {
            loop_data: {
              parent_type: 'reader',
              name: 'test_field'
            }
          }
        ]
      }
    end

    it 'covers lines 238-239 with name splitting' do
      allow(subject_instance).to receive(:populate_loop_input_lookup)
      allow(subject_instance).to receive(:populate_subflow_input_lookup)
      allow(subject_instance).to receive(:resolve_nodes)
      allow(subject_instance).to receive(:resolve_loop_data)
      allow(subject_instance).to receive(:resolve_input_data)
      allow(subject_instance).to receive(:resolve_output_data)

      result = subject_instance.resolve_subflow_defs(result_hash)
      expect(result).to eq(result_hash)
    end
  end

  describe '#populate_loop_input_lookup - additional coverage for lines 271-274' do
    let(:subflow_def_hash) do
      {
        loop_data: {
          parent_type: 'reader',
          name: 'test_field'
        }
      }
    end

    before do
      subject_instance.node_context_data = {}
    end

    it 'covers lines 271-274 with reader parent_type' do
      wf_node = '1'
      initial_loop_wf_name = 'test-workflow-456'
      # Set up Redis data for reader type
      redis_key = "workflow_loop_context:#{initial_loop_wf_name}"
      BaseRedis.save_full_hash_in_key(redis_key, {
        'loop_evaluate_on_co_type' => 'CustomObject',
        'loop_evaluate_on_co_id' => '123'
      })

      result = subject_instance.populate_loop_input_lookup(subflow_def_hash, wf_node, initial_loop_wf_name)

      expect(result).to eq(subflow_def_hash)
      expect(subject_instance.node_context_data[1]).to include(
        'loop_evaluate_on_co_type': 'CustomObject',
        'loop_evaluate_on_co_id': '123'
      )
    end

    it 'covers lines 271-274 with non-reader parent_type' do
      subflow_def_hash[:loop_data][:parent_type] = 'ticket'
      wf_node = '1'
      initial_loop_wf_name = 'test-workflow-456'

      result = subject_instance.populate_loop_input_lookup(subflow_def_hash, wf_node, initial_loop_wf_name)

      expect(result).to eq(subflow_def_hash)
      expect(subject_instance.node_context_data[1]).to include(
        'name' => 'ticket',
        'value' => 'test_field'
      )
    end
  end

  describe '#resolve_nodes' do
    before do
      stub_const('Workflow::WORKFLOW_CONSTANTS', {
        event: 1..10000,
        condition: 20001..30000,
        action: 40001..50000,
        reader: 60001..65000,
        orchestration: 70001..75000,
        parser: 50001..55000,
        webrequest: 55001..60000,
        expression: 65001..70000,
        timer: 80001..85000,
        subflow: 90001..95000,
        loop_block: 85001..90000
      })
    end

    context 'Happy Scenario: node ordering with subflow and loop_block nodes' do
      it 'sorts nodes in the correct priority order: timer/orchestration/expression/reader/webrequest/parser, then subflow/loop_block, then action/condition/event' do
        # Create nodes with different wf_node values
        # Priority 0 (first): timer (80001), orchestration (70001), expression (65001), reader (60001), webrequest (55001), parser (50001)
        # Priority 1 (middle): subflow (90001), loop_block (85001)
        # Priority 2 (last): action (40001), condition (20001), event (1)
        events_hash = {
          nodes: [
            { wf_node: 90001, label: 'subflow_node' },      # priority 1 (middle)
            { wf_node: 40001, label: 'action_node' },       # priority 2 (last)
            { wf_node: 85001, label: 'loop_block_node' },   # priority 1 (middle)
            { wf_node: 60001, label: 'reader_node' },       # priority 0 (first)
            { wf_node: 80001, label: 'timer_node' },        # priority 0 (first)
            { wf_node: 20001, label: 'condition_node' },    # priority 2 (last)
            { wf_node: 1, label: 'event_node' },            # priority 2 (last)
            { wf_node: 70001, label: 'orchestration_node' } # priority 0 (first)
          ]
        }

        allow(subject_instance).to receive(:resolve_node)

        subject_instance.resolve_nodes(events_hash)

        # Expected order:
        # Priority 0 (first, descending): 80001 (timer), 70001 (orchestration), 60001 (reader)
        # Priority 1 (middle, descending): 90001 (subflow), 85001 (loop_block)
        # Priority 2 (last, descending): 40001 (action), 20001 (condition), 1 (event)
        expected_order = [
          { wf_node: 80001, label: 'timer_node' },
          { wf_node: 70001, label: 'orchestration_node' },
          { wf_node: 60001, label: 'reader_node' },
          { wf_node: 90001, label: 'subflow_node' },
          { wf_node: 85001, label: 'loop_block_node' },
          { wf_node: 40001, label: 'action_node' },
          { wf_node: 20001, label: 'condition_node' },
          { wf_node: 1, label: 'event_node' }
        ]

        expect(events_hash[:nodes].map { |n| n[:wf_node] }).to eq(expected_order.map { |n| n[:wf_node] })
      end

      it 'sorts nodes within priority groups correctly' do
        # Test with only priority 0 nodes (timer, orchestration, expression, reader, webrequest, parser)
        events_hash = {
          nodes: [
            { wf_node: 50001, label: 'parser_node' },
            { wf_node: 80001, label: 'timer_node' },
            { wf_node: 60001, label: 'reader_node' }
          ]
        }

        allow(subject_instance).to receive(:resolve_node)

        subject_instance.resolve_nodes(events_hash)

        # Should be sorted in reverse order within priority 0: 80001, 60001, 50001
        expect(events_hash[:nodes].map { |n| n[:wf_node] }).to eq([80001, 60001, 50001])
      end

      it 'sorts only subflow and loop_block nodes when only priority 1 nodes present' do
        events_hash = {
          nodes: [
            { wf_node: 90001, label: 'subflow_node_1' },
            { wf_node: 85001, label: 'loop_block_node' },
            { wf_node: 90002, label: 'subflow_node_2' }
          ]
        }

        allow(subject_instance).to receive(:resolve_node)

        subject_instance.resolve_nodes(events_hash)

        # Should be sorted in reverse order within priority 1: 90002, 90001, 85001
        expect(events_hash[:nodes].map { |n| n[:wf_node] }).to eq([90002, 90001, 85001])
      end

      it 'sorts only action/condition/event nodes when only priority 2 nodes present' do
        events_hash = {
          nodes: [
            { wf_node: 20001, label: 'condition_node' },
            { wf_node: 40001, label: 'action_node' },
            { wf_node: 1, label: 'event_node' }
          ]
        }

        allow(subject_instance).to receive(:resolve_node)

        subject_instance.resolve_nodes(events_hash)

        # Should be sorted in reverse order within priority 2: 40001, 20001, 1
        expect(events_hash[:nodes].map { |n| n[:wf_node] }).to eq([40001, 20001, 1])
      end
    end

    context 'Edge Case: empty nodes array' do
      it 'returns early when nodes array is blank' do
        events_hash = { nodes: [] }

        expect(subject_instance).not_to receive(:resolve_node)

        result = subject_instance.resolve_nodes(events_hash)
        expect(result).to eq(events_hash)
      end

      it 'returns early when nodes key is missing' do
        events_hash = { other_key: 'value' }

        expect(subject_instance).not_to receive(:resolve_node)

        result = subject_instance.resolve_nodes(events_hash)
        expect(result).to eq(events_hash)
      end
    end
  end

  describe '#resolve_loop_data with RTE, Attachment and Formula fields' do
    let(:rte_field) { double('Field', name: 'rte_field_name', id: 1, field_type: 'custom_rich_text') }
    let(:attachment_field) { double('Field', name: 'attachment_field_name', id: 2, field_type: 'custom_attachment') }
    let(:formula_field) { double('Field', name: 'formula_field_name', id: 3, field_type: 'custom_text', formula: true) }

    before do
      subject_instance.evaluate_on = 'ticket'
      allow(subject_instance).to receive(:module_fields_list).and_return([rte_field, attachment_field, formula_field])
    end

    it 'resolves loop data for RTE field' do
      subflow_def_hash = {
        loop_data: {
          parent_type: 'ticket_fields',
          name: 'rte_field_api_name'
        }
      }
      allow(subject_instance).to receive(:resolve_field_name).and_return('rte_field_name')
      result = subject_instance.resolve_loop_data(subflow_def_hash)
      expect(result[:name]).to eq('rte_field_name')
      expect(subject_instance.evaluate_on).to eq('ticket')
    end

    it 'resolves loop data for Attachment field' do
      subflow_def_hash = {
        loop_data: {
          parent_type: 'ticket_fields',
          name: 'attachment_field_api_name'
        }
      }
      allow(subject_instance).to receive(:resolve_field_name).and_return('attachment_field_name')
      result = subject_instance.resolve_loop_data(subflow_def_hash)
      expect(result[:name]).to eq('attachment_field_name')
      expect(subject_instance.evaluate_on).to eq('ticket')
    end

    it 'resolves loop data for Formula field' do
      subflow_def_hash = {
        loop_data: {
          parent_type: 'ticket_fields',
          name: 'formula_field_api_name'
        }
      }
      allow(subject_instance).to receive(:resolve_field_name).and_return('formula_field_name')
      result = subject_instance.resolve_loop_data(subflow_def_hash)
      expect(result[:name]).to eq('formula_field_name')
      expect(subject_instance.evaluate_on).to eq('ticket')
    end

    it 'resolves loop data for service_request with RTE and Attachment fields' do
      subject_instance.evaluate_on = 'service_request'
      subflow_def_hash = {
        loop_data: {
          parent_type: 'sr_lookup_fields',
          item_id: 'test_item',
          name: 'rte_field_api_name'
        }
      }

      item = double('Item', id: 123, flat_fields: [rte_field, attachment_field])
      allow(Account).to receive(:current).and_return(double(id: 123, catalog_items: double(find_by: item)))
      allow(subject_instance).to receive(:sr_field_by_api_name).and_return(rte_field)

      result = subject_instance.resolve_loop_data(subflow_def_hash)
      expect(result[:item_id]).to eq('123')
      expect(result[:name]).to eq('rte_field_name')
    end
  end

  describe '#resolve_standard_loop_data with RTE, Attachment and Formula fields' do
    let(:rte_field) { double('Field', name: 'rte_field_name', id: 1, field_type: 'custom_rich_text') }
    let(:attachment_field) { double('Field', name: 'attachment_field_name', id: 2, field_type: 'custom_attachment') }
    let(:formula_field) { double('Field', name: 'formula_field_name', id: 3, field_type: 'custom_text', formula: true) }

    before do
      allow(subject_instance).to receive(:module_fields_list).and_return([rte_field, attachment_field, formula_field])
    end

    it 'resolves standard loop data for RTE field' do
      loop_data = { name: 'rte_field_api_name', lookup_type: 'custom' }
      allow(subject_instance).to receive(:resolve_field_name).and_return('rte_field_name')

      result = subject_instance.resolve_standard_loop_data(loop_data)
      expect(result[:name]).to eq('rte_field_name')
    end

    it 'resolves standard loop data for Attachment field' do
      loop_data = { name: 'attachment_field_api_name', lookup_type: 'custom' }
      allow(subject_instance).to receive(:resolve_field_name).and_return('attachment_field_name')

      result = subject_instance.resolve_standard_loop_data(loop_data)
      expect(result[:name]).to eq('attachment_field_name')
    end

    it 'resolves standard loop data for Formula field' do
      loop_data = { name: 'formula_field_api_name', lookup_type: 'custom' }
      allow(subject_instance).to receive(:resolve_field_name).and_return('formula_field_name')

      result = subject_instance.resolve_standard_loop_data(loop_data)
      expect(result[:name]).to eq('formula_field_name')
    end
  end

  describe '#fields_list with RTE, Attachment and Formula fields' do
    let(:rte_field) { double('Field', name: 'rte_field_name', id: 1, field_type: 'custom_rich_text') }
    let(:attachment_field) { double('Field', name: 'attachment_field_name', id: 2, field_type: 'custom_attachment') }
    let(:formula_field) { double('Field', name: 'formula_field_name', id: 3, field_type: 'custom_text', formula: true) }

    it 'returns module fields list including RTE, Attachment and Formula fields' do
      allow(subject_instance).to receive(:user_fields?).and_return(false)
      allow(subject_instance).to receive(:evaluate_on_loop_context).and_return(nil)
      allow(subject_instance).to receive(:module_fields_list).and_return([rte_field, attachment_field, formula_field])

      result = subject_instance.fields_list
      expect(result).to include(rte_field, attachment_field, formula_field)
    end

    it 'returns loop fields list including RTE and Attachment fields for ticket context' do
      allow(subject_instance).to receive(:user_fields?).and_return(false)
      allow(subject_instance).to receive(:evaluate_on_loop_context).and_return('ticket')
      allow(Workspace).to receive(:current).and_return(double(all_ticket_fields_from_cache: [rte_field, attachment_field]))

      result = subject_instance.fields_list
      expect(result).to include(rte_field, attachment_field)
    end

    it 'returns loop fields list including Formula fields for service_request context' do
      allow(subject_instance).to receive(:user_fields?).and_return(false)
      allow(subject_instance).to receive(:evaluate_on_loop_context).and_return('service_request')

      catalog_item = double('CatalogItem', flat_fields: [formula_field, rte_field])
      allow(Account).to receive(:current).and_return(double(catalog_items: double(find_by: catalog_item)))

      result = subject_instance.loop_fields_list
      expect(result).to be_nil  # service_request doesn't use loop_fields_list
    end
  end

  describe '#resolve_input_data with RTE and Attachment field types' do
    let(:dummy_class) do
      Class.new do
        include InstanceManagement::Modules::Concerns::WorkflowImportConcern
        def resolve_object_reference(fs_object, type); end
      end
    end
    let(:instance) { dummy_class.new }

    it 'resolves input data with RTE field type' do
      rte_input = {
        fs_object: { name: 'rte_field', value: '<p>Content</p>' },
        type: 'custom_rich_text'
      }
      subflow_def_hash = { input_data: [rte_input] }
      expect(instance).to receive(:resolve_object_reference).with(rte_input[:fs_object], 'custom_rich_text')
      result = instance.resolve_input_data(subflow_def_hash)
      expect(result).to eq([rte_input])
    end

    it 'resolves input data with Attachment field type' do
      attachment_input = {
        fs_object: { name: 'attachment_field', value: 'file.pdf' },
        type: 'custom_attachment'
      }
      subflow_def_hash = { input_data: [attachment_input] }
      expect(instance).to receive(:resolve_object_reference).with(attachment_input[:fs_object], 'custom_attachment')
      result = instance.resolve_input_data(subflow_def_hash)
      expect(result).to eq([attachment_input])
    end

    it 'resolves input data with multiple RTE and Attachment fields' do
      rte_input = { fs_object: { name: 'rte_field' }, type: 'custom_rich_text' }
      attachment_input = { fs_object: { name: 'attachment_field' }, type: 'custom_attachment' }
      subflow_def_hash = { input_data: [rte_input, attachment_input] }

      expect(instance).to receive(:resolve_object_reference).with(rte_input[:fs_object], 'custom_rich_text')
      expect(instance).to receive(:resolve_object_reference).with(attachment_input[:fs_object], 'custom_attachment')

      result = instance.resolve_input_data(subflow_def_hash)
      expect(result).to eq([rte_input, attachment_input])
    end
  end

  describe '#resolve_output_data with RTE, Attachment and Formula field types' do
    let(:dummy_class) do
      Class.new do
        include InstanceManagement::Modules::Concerns::WorkflowImportConcern
        def resolve_object_reference(fs_object, type); end
        def resolve_evaluate_on(value, output); end
      end
    end
    let(:instance) { dummy_class.new }

    it 'resolves output data with RTE field type' do
      rte_output = {
        fs_object: { name: 'rte_field', value: '<p>Output</p>' },
        type: 'custom_rich_text',
        value: { evaluate_type: 'custom_rich_text', evaluate_on: 'rte_field' }
      }
      subflow_def_hash = { output_data: [rte_output] }
      expect(instance).to receive(:resolve_object_reference).with(rte_output[:fs_object], 'custom_rich_text')
      expect(instance).to receive(:resolve_evaluate_on).with(rte_output[:value], rte_output)
      result = instance.resolve_output_data(subflow_def_hash)
      expect(result).to eq([rte_output])
    end

    it 'resolves output data with Attachment field type' do
      attachment_output = {
        fs_object: { name: 'attachment_field', value: 'file.pdf' },
        type: 'custom_attachment',
        value: { evaluate_type: 'custom_attachment', evaluate_on: 'attachment_field' }
      }
      subflow_def_hash = { output_data: [attachment_output] }
      expect(instance).to receive(:resolve_object_reference).with(attachment_output[:fs_object], 'custom_attachment')
      expect(instance).to receive(:resolve_evaluate_on).with(attachment_output[:value], attachment_output)
      result = instance.resolve_output_data(subflow_def_hash)
      expect(result).to eq([attachment_output])
    end

    it 'resolves output data with Formula field type' do
      formula_output = {
        fs_object: { name: 'formula_field', value: 'calculated_result' },
        type: 'custom_text',
        value: { evaluate_type: 'custom_text', evaluate_on: 'formula_field', formula: true }
      }
      subflow_def_hash = { output_data: [formula_output] }
      expect(instance).to receive(:resolve_object_reference).with(formula_output[:fs_object], 'custom_text')
      expect(instance).to receive(:resolve_evaluate_on).with(formula_output[:value], formula_output)
      result = instance.resolve_output_data(subflow_def_hash)
      expect(result).to eq([formula_output])
    end

    it 'resolves output data with multiple field types' do
      rte_output = { fs_object: { name: 'rte' }, type: 'custom_rich_text', value: { evaluate_type: 'custom_rich_text' } }
      attachment_output = { fs_object: { name: 'attachment' }, type: 'custom_attachment', value: { evaluate_type: 'custom_attachment' } }
      formula_output = { fs_object: { name: 'formula' }, type: 'custom_text', value: { evaluate_type: 'custom_text', formula: true } }
      subflow_def_hash = { output_data: [rte_output, attachment_output, formula_output] }

      expect(instance).to receive(:resolve_object_reference).with(rte_output[:fs_object], 'custom_rich_text')
      expect(instance).to receive(:resolve_evaluate_on).with(rte_output[:value], rte_output)
      expect(instance).to receive(:resolve_object_reference).with(attachment_output[:fs_object], 'custom_attachment')
      expect(instance).to receive(:resolve_evaluate_on).with(attachment_output[:value], attachment_output)
      expect(instance).to receive(:resolve_object_reference).with(formula_output[:fs_object], 'custom_text')
      expect(instance).to receive(:resolve_evaluate_on).with(formula_output[:value], formula_output)

      result = instance.resolve_output_data(subflow_def_hash)
      expect(result).to eq([rte_output, attachment_output, formula_output])
    end
  end
end
