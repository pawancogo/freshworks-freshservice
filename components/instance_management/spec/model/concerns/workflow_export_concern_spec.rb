# frozen_string_literal: true

require 'rspec'

# Add minimal Rails-like extensions for the test
class Object
  def blank?
    respond_to?(:empty?) ? !!empty? : !self
  end unless method_defined?(:blank?)
end

class NilClass
  def blank?
    true
  end unless method_defined?(:blank?)
end

class Array
  def blank?
    empty?
  end unless method_defined?(:blank?)
end

# Mock the dependency modules
module InstanceManagement
  module WorkflowEventExportConcern
  end

  module WorkflowNodeExportConcern
  end
end

RSpec.describe ::InstanceManagement::WorkflowExportConcern, type: :module do
  let(:dummy_class) do
    Class.new do
      include ::InstanceManagement::WorkflowExportConcern

      def node_context_data
        @node_context_data ||= {}
      end

      attr_reader :evaluate_on, :evaluate_on_loop_context
      attr_writer :evaluate_on

    end
  end

  let(:instance) { dummy_class.new }

  describe '#transform_loop_block_node' do
    let(:workspace) { double('Workspace') }
    let(:workflows) { double('Workflows') }
    let(:loop_workflow) { double('LoopWorkflow') }
    let(:dependency_hash) { {} }

    before do
      allow(Workspace).to receive(:current).and_return(workspace)
      allow(workspace).to receive(:workflows).and_return(workflows)
      allow(workflows).to receive(:find).and_return(loop_workflow)
      allow(instance).to receive(:dependency_hash).and_return(dependency_hash)
      allow(::WorkflowBlueprint).to receive(:render_as_hash).and_return({ dependencies: %w[dep1 dep2] })
    end

    context 'when loop_hash is present' do
      let(:node_hash) do
        {
          loop_block: {
            loop_hash: { id: 123, name: 'test' },
            id: 456
          }
        }
      end

      it 'processes loop dependencies and returns node_hash' do
        expect(workspace.workflows).to receive(:find).with(456)
        expect(::WorkflowBlueprint).to receive(:render_as_hash)
          .with(loop_workflow, { view: :config_dependencies })
          .and_return({ dependencies: %w[dep1 dep2] })

        result = instance.transform_loop_block_node(node_hash)

        expect(result).to eq(node_hash)
        expect(dependency_hash[:dependencies]).to eq([%w[dep1 dep2]])
      end
    end

    context 'when loop_hash is blank' do
      let(:node_hash) do
        {
          loop_block: {
            loop_hash: nil,
            id: 456
          }
        }
      end

      it 'returns node_hash without processing loop_hash' do
        result = instance.transform_loop_block_node(node_hash)
        expect(result).to eq(node_hash)
      end
    end

    context 'when loop_dependencies is blank' do
      let(:node_hash) do
        {
          loop_block: {
            loop_hash: { id: 123, name: 'test' },
            id: 456
          }
        }
      end

      before do
        allow(::WorkflowBlueprint).to receive(:render_as_hash)
          .and_return({ dependencies: nil })
      end

      it 'does not add dependencies when loop_dependencies is blank' do
        result = instance.transform_loop_block_node(node_hash)
        expect(result).to eq(node_hash)
        expect(dependency_hash[:dependencies]).to eq([])
      end
    end
  end

  describe '#transform_subflow_defs' do
    context 'when subflow_defs_hash is blank' do
      it 'returns the original result_hash when subflow_defs is nil' do
        result_hash = { subflow_defs: nil, other_data: 'test' }

        result = instance.transform_subflow_defs(result_hash)

        expect(result).to eq(result_hash)
        expect(result).to be(result_hash) # Same object reference
      end

      it 'returns the original result_hash when subflow_defs is empty array' do
        result_hash = { subflow_defs: [], other_data: 'test' }

        result = instance.transform_subflow_defs(result_hash)

        expect(result).to eq(result_hash)
        expect(result).to be(result_hash)
      end

      it 'returns the original result_hash when subflow_defs key is missing' do
        result_hash = { other_data: 'test' }

        result = instance.transform_subflow_defs(result_hash)

        expect(result).to eq(result_hash)
        expect(result).to be(result_hash)
      end

      it 'does not call transform_nodes when subflow_defs is blank' do
        result_hash = { subflow_defs: nil }

        expect(instance).not_to receive(:transform_nodes)

        instance.transform_subflow_defs(result_hash)
      end
    end

    context 'when subflow_defs_hash has data' do
      it 'calls transform_nodes for each event_hash in subflow_defs' do
        eventhash1 = { nodes: [{ wf_node: 1 }] }
        eventhash2 = { nodes: [{ wf_node: 2 }] }
        result_hash = {
          subflow_defs: [eventhash1, eventhash2],
          other_data: 'test'
        }

        expect(instance).to receive(:transform_nodes).with(eventhash1).once.ordered
        expect(instance).to receive(:transform_nodes).with(eventhash2).once.ordered

        instance.transform_subflow_defs(result_hash)
      end

      it 'handles a single event_hash in subflow_defs' do
        event_hash = { nodes: [{ wf_node: 1, data: 'test' }] }
        result_hash = { subflow_defs: [event_hash] }

        expect(instance).to receive(:transform_nodes).with(event_hash).once

        instance.transform_subflow_defs(result_hash)
      end

      it 'handles multiple event_hashes in subflow_defs in order' do
        event_hashes = [
          { nodes: [{ wf_node: 1 }] },
          { nodes: [{ wf_node: 2 }] },
          { nodes: [{ wf_node: 3 }] }
        ]
        result_hash = { subflow_defs: event_hashes }

        event_hashes.each do |event_hash|
          expect(instance).to receive(:transform_nodes).with(event_hash).once.ordered
        end

        instance.transform_subflow_defs(result_hash)
      end

      it 'returns the original result_hash after processing' do
        event_hash = { nodes: [{ wf_node: 1 }] }
        result_hash = {
          subflow_defs: [event_hash],
          other_data: 'preserved'
        }

        allow(instance).to receive(:transform_nodes)

        returned_hash = instance.transform_subflow_defs(result_hash)

        expect(returned_hash).to be(result_hash) # Same object reference
        expect(returned_hash[:other_data]).to eq('preserved')
        expect(returned_hash[:subflow_defs]).to eq([event_hash])
      end
    end

    context 'behavior verification' do
      it 'does not modify the original result_hash structure' do
        original_data = 'test'
        original_subflow_defs = [{ nodes: [{ wf_node: 1 }] }]
        result_hash = {
          subflow_defs: original_subflow_defs.dup,
          other_data: original_data
        }

        allow(instance).to receive(:transform_nodes)

        instance.transform_subflow_defs(result_hash)

        expect(result_hash[:other_data]).to eq(original_data)
        expect(result_hash[:subflow_defs]).to eq(original_subflow_defs)
      end

      it 'uses blank? method correctly to check if subflow_defs_hash is blank' do
        # Test with various blank values
        [nil, [], ''].each do |blank_value|
          result_hash = { subflow_defs: blank_value }
          expect(instance).not_to receive(:transform_nodes)
          instance.transform_subflow_defs(result_hash)
        end
      end
    end

    context 'loop-related functionality' do
      it 'calls populate_loop_input_lookup with correct parameters' do
        subflow_def_hash = { wf_node: 123 }
        result_hash = {
          subflow_defs: [subflow_def_hash],
          name: 'test-workflow-456'
        }

        allow(instance).to receive(:transform_nodes)
        allow(instance).to receive(:populate_subflow_input_lookup)
        allow(instance).to receive(:transform_loop_data)
        allow(instance).to receive(:transform_input_data)
        allow(instance).to receive(:transform_output_data)

        expect(instance).to receive(:populate_loop_input_lookup).with(subflow_def_hash, 'workflow', 'test-workflow-456')

        instance.transform_subflow_defs(result_hash)
      end

      it 'calls populate_loop_input_lookup with name from string key' do
        subflow_def_hash = { wf_node: 123 }
        result_hash = {
          subflow_defs: [subflow_def_hash],
          'name' => 'test-workflow-789'
        }

        allow(instance).to receive(:transform_nodes)
        allow(instance).to receive(:populate_subflow_input_lookup)
        allow(instance).to receive(:transform_loop_data)
        allow(instance).to receive(:transform_input_data)
        allow(instance).to receive(:transform_output_data)

        expect(instance).to receive(:populate_loop_input_lookup).with(subflow_def_hash, 'workflow', 'test-workflow-789')

        instance.transform_subflow_defs(result_hash)
      end

      it 'calls all required methods for each subflow_def_hash' do
        subflow_def_hash = { wf_node: 123 }
        result_hash = {
          subflow_defs: [subflow_def_hash],
          name: 'test-workflow-456'
        }

        expect(instance).to receive(:populate_loop_input_lookup).with(subflow_def_hash, 'workflow', 'test-workflow-456')
        expect(instance).to receive(:populate_subflow_input_lookup).with(subflow_def_hash)
        expect(instance).to receive(:transform_nodes).with(subflow_def_hash)
        expect(instance).to receive(:transform_loop_data).with(subflow_def_hash)
        expect(instance).to receive(:transform_input_data).with(subflow_def_hash)
        expect(instance).to receive(:transform_output_data).with(subflow_def_hash)

        instance.transform_subflow_defs(result_hash)
      end

      it 'handles nil loop_wf_node when name does not contain dash' do
        subflow_def_hash = { wf_node: 123 }
        result_hash = {
          subflow_defs: [subflow_def_hash],
          name: 'testworkflow'
        }

        allow(instance).to receive(:transform_nodes)
        allow(instance).to receive(:populate_subflow_input_lookup)
        allow(instance).to receive(:transform_loop_data)
        allow(instance).to receive(:transform_input_data)
        allow(instance).to receive(:transform_output_data)

        expect(instance).to receive(:populate_loop_input_lookup).with(subflow_def_hash, nil, 'testworkflow')

        instance.transform_subflow_defs(result_hash)
      end
    end
  end

  # Happy Scenario: Testing new methods for lines 33-36, 41-57
  describe '#transform_subflow_defs with new input/output data handling' do
    let(:dummy_class) do
      Class.new do
        include ::InstanceManagement::WorkflowExportConcern

        def transform_nodes(event_hash)
          # Mock implementation
        end

        def transform_input_data(subflow_def_hash)
          # Mock implementation
        end

        def transform_output_data(subflow_def_hash)
          # Mock implementation
        end
      end
    end

    let(:instance) { dummy_class.new }

    it 'calls transform_input_data and transform_output_data for each subflow_def_hash' do
      subflow_def1 = { nodes: [{ wf_node: 1 }], input_data: [{ fs_object: { name: 'input1' } }], output_data: [{ fs_object: { name: 'output1' } }] }
      subflow_def2 = { nodes: [{ wf_node: 2 }], input_data: [{ fs_object: { name: 'input2' } }], output_data: [{ fs_object: { name: 'output2' } }] }
      result_hash = { subflow_defs: [subflow_def1, subflow_def2] }

      expect(instance).to receive(:transform_nodes).with(subflow_def1).ordered
      expect(instance).to receive(:transform_input_data).with(subflow_def1).ordered
      expect(instance).to receive(:transform_output_data).with(subflow_def1).ordered
      expect(instance).to receive(:transform_nodes).with(subflow_def2).ordered
      expect(instance).to receive(:transform_input_data).with(subflow_def2).ordered
      expect(instance).to receive(:transform_output_data).with(subflow_def2).ordered

      instance.transform_subflow_defs(result_hash)
    end
  end

  describe '#transform_input_data' do
    let(:dummy_class) do
      Class.new do
        include ::InstanceManagement::WorkflowExportConcern

        def transform_object_reference(fs_object, type)
          # Mock implementation
        end
      end
    end

    let(:instance) { dummy_class.new }

    it 'returns subflow_def_hash when input_data is blank' do
      subflow_def_hash = { input_data: nil, other: 'data' }

      result = instance.transform_input_data(subflow_def_hash)

      expect(result).to be(subflow_def_hash)
      expect(result[:other]).to eq('data')
    end

    it 'calls transform_object_reference for each input with fs_object and type' do
      input1 = { fs_object: { name: 'input1', value: 'val1' }, type: 'custom_objects' }
      input2 = { fs_object: { name: 'input2', value: 'val2' }, type: 'ticket_fields' }
      subflow_def_hash = { input_data: [input1, input2] }

      expect(instance).to receive(:transform_object_reference).with(input1[:fs_object], input1[:type]).ordered
      expect(instance).to receive(:transform_object_reference).with(input2[:fs_object], input2[:type]).ordered

      result = instance.transform_input_data(subflow_def_hash)

      expect(result).to eq([input1, input2])
    end

    it 'handles empty input_data array' do
      subflow_def_hash = { input_data: [], other: 'data' }

      expect(instance).not_to receive(:transform_object_reference)

      result = instance.transform_input_data(subflow_def_hash)

      expect(result).to be(subflow_def_hash)
    end
  end

  describe '#transform_output_data' do
    let(:dummy_class) do
      Class.new do
        include ::InstanceManagement::WorkflowExportConcern

        def transform_object_reference(fs_object, type)
          # Mock implementation
        end

        def transform_evaluate_on(value, output)
          # Mock implementation
        end
      end
    end

    let(:instance) { dummy_class.new }

    it 'returns subflow_def_hash when output_data is blank' do
      subflow_def_hash = { output_data: nil, other: 'data' }

      result = instance.transform_output_data(subflow_def_hash)

      expect(result).to be(subflow_def_hash)
      expect(result[:other]).to eq('data')
    end

    it 'calls transform_object_reference and transform_evaluate_on for each output' do
      output1 = { fs_object: { name: 'output1', value: 'val1' }, type: 'custom_objects', value: { evaluate_type: 'custom_objects', evaluate_on: 'field1' } }
      output2 = { fs_object: { name: 'output2', value: 'val2' }, type: 'ticket_fields', value: { evaluate_type: 'ticket_fields', evaluate_on: 'field2' } }
      subflow_def_hash = { output_data: [output1, output2] }

      expect(instance).to receive(:transform_object_reference).with(output1[:fs_object], output1[:type]).ordered
      expect(instance).to receive(:transform_evaluate_on).with(output1[:value], output1).ordered
      expect(instance).to receive(:transform_object_reference).with(output2[:fs_object], output2[:type]).ordered
      expect(instance).to receive(:transform_evaluate_on).with(output2[:value], output2).ordered

      result = instance.transform_output_data(subflow_def_hash)

      expect(result).to eq([output1, output2])
    end

    it 'handles empty output_data array' do
      subflow_def_hash = { output_data: [], other: 'data' }

      expect(instance).not_to receive(:transform_object_reference)
      expect(instance).not_to receive(:transform_evaluate_on)

      result = instance.transform_output_data(subflow_def_hash)

      expect(result).to be(subflow_def_hash)
    end
  end

  describe '#transform_input_data' do
    let(:dummy_class) do
      Class.new do
        include ::InstanceManagement::WorkflowExportConcern

        def transform_object_reference(fs_object, type)
          # Mock implementation
        end
      end
    end

    let(:instance) { dummy_class.new }

    it 'returns subflow_def_hash when input_data is blank' do
      subflow_def_hash = { input_data: nil, other: 'data' }

      result = instance.transform_input_data(subflow_def_hash)

      expect(result).to be(subflow_def_hash)
    end

    it 'calls transform_object_reference for each input' do
      input1 = { fs_object: { name: 'input1' }, type: 'custom_objects' }
      input2 = { fs_object: { name: 'input2' }, type: 'ticket_fields' }
      subflow_def_hash = { input_data: [input1, input2] }

      expect(instance).to receive(:transform_object_reference).with(input1[:fs_object], input1[:type])
      expect(instance).to receive(:transform_object_reference).with(input2[:fs_object], input2[:type])

      instance.transform_input_data(subflow_def_hash)
    end
  end

  describe '#transform_output_data' do
    let(:dummy_class) do
      Class.new do
        include ::InstanceManagement::WorkflowExportConcern

        def transform_object_reference(fs_object, type)
          # Mock implementation
        end

        def transform_evaluate_on(value, output)
          # Mock implementation
        end
      end
    end

    let(:instance) { dummy_class.new }

    it 'returns subflow_def_hash when output_data is blank' do
      subflow_def_hash = { output_data: nil, other: 'data' }

      result = instance.transform_output_data(subflow_def_hash)

      expect(result).to be(subflow_def_hash)
    end

    it 'calls transform_object_reference and transform_evaluate_on for each output' do
      output = { fs_object: { name: 'output1' }, type: 'custom_objects', value: { evaluate_type: 'custom_objects' } }
      subflow_def_hash = { output_data: [output] }

      expect(instance).to receive(:transform_object_reference).with(output[:fs_object], output[:type])
      expect(instance).to receive(:transform_evaluate_on).with(output[:value], output)

      instance.transform_output_data(subflow_def_hash)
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
      @node_context_data = {}
      allow(instance).to receive(:node_context_data).and_return(@node_context_data)
    end

    it 'populates input lookup when data is valid' do
      result = instance.populate_subflow_input_lookup(subflow_def_hash)
      expect(result).to eq(subflow_def_hash)
      expect(@node_context_data[123]).to eq({ 'input1' => 'object1', 'input2' => 'object2' })
    end

    it 'returns subflow_def_hash when subflow_def_hash is blank' do
      result = instance.populate_subflow_input_lookup(nil)
      expect(result).to be_nil
    end

    it 'returns subflow_def_hash when wf_node is blank' do
      subflow_def_hash[:wf_node] = nil
      result = instance.populate_subflow_input_lookup(subflow_def_hash)
      expect(result).to eq(subflow_def_hash)
    end

    it 'returns subflow_def_hash when input_data is blank' do
      subflow_def_hash[:input_data] = nil
      result = instance.populate_subflow_input_lookup(subflow_def_hash)
      expect(result).to eq(subflow_def_hash)
    end

    it 'skips invalid input entries' do
      subflow_def_hash[:input_data] << nil
      subflow_def_hash[:input_data] << { key: nil, fs_object: 'object3' }
      result = instance.populate_subflow_input_lookup(subflow_def_hash)
      expect(result).to eq(subflow_def_hash)
      expect(@node_context_data[123]).to eq({ 'input1' => 'object1', 'input2' => 'object2' })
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
      result = instance.populate_loop_input_lookup(subflow_def_hash, 123, 'test-workflow-456')
      expect(result).to eq(subflow_def_hash)
      expect(instance.node_context_data[123]).to eq({
        'name' => 'ticket_fields',
        'value' => 'test_field'
      })
    end

    it 'returns subflow_def_hash when subflow_def_hash is blank' do
      result = instance.populate_loop_input_lookup(nil, 123, 'test-workflow-456')
      expect(result).to be_nil
    end

    it 'returns subflow_def_hash when wf_node is blank' do
      result = instance.populate_loop_input_lookup(subflow_def_hash, nil, 'test-workflow-456')
      expect(result).to eq(subflow_def_hash)
    end

    it 'returns subflow_def_hash when loop_data is blank' do
      subflow_def_hash[:loop_data] = nil
      result = instance.populate_loop_input_lookup(subflow_def_hash, 123, 'test-workflow-456')
      expect(result).to eq(subflow_def_hash)
    end
  end

  describe '#transform_loop_data' do
    let(:subflow_def_hash) do
      {
        loop_data: {
          parent_type: 'ticket_fields',
          name: 'test_field'
        }
      }
    end

    before do
      instance.evaluate_on = 'original'
    end

    it 'transforms service request loop data' do
      subflow_def_hash[:loop_data][:parent_type] = 'sr_lookup_fields'
      allow(instance).to receive(:transform_service_request_loop_data).and_return(subflow_def_hash[:loop_data])

      result = instance.transform_loop_data(subflow_def_hash)

      expect(instance).to have_received(:transform_service_request_loop_data)
      expect(instance.evaluate_on).to eq('original')
      expect(result).to eq(subflow_def_hash[:loop_data])
    end

    it 'transforms standard loop data' do
      allow(instance).to receive(:transform_standard_loop_data).and_return(subflow_def_hash[:loop_data])

      result = instance.transform_loop_data(subflow_def_hash)

      expect(instance).to have_received(:transform_standard_loop_data)
      expect(instance.evaluate_on).to eq('original')
      expect(result).to eq(subflow_def_hash[:loop_data])
    end

    it 'returns subflow_def_hash when loop_data is blank' do
      subflow_def_hash[:loop_data] = nil
      result = instance.transform_loop_data(subflow_def_hash)
      expect(result).to eq(subflow_def_hash)
    end

    it 'handles loop_data with no parent_type' do
      subflow_def_hash[:loop_data].delete(:parent_type)
      result = instance.transform_loop_data(subflow_def_hash)
      expect(result).to eq(subflow_def_hash[:loop_data])
    end

    it 'handles loop_data with condition present (lines 145-147)', testID: 'FR-XXXX' do
      subflow_def_hash[:loop_data] = {
        condition: { field: 'test_field', operator: 'equals', value: 'test_value' }
      }
      allow(instance).to receive(:transform_condition_node).and_return({ field: 'transformed_field' })
      result = instance.transform_loop_data(subflow_def_hash)
      expect(instance).to have_received(:transform_condition_node).with({ field: 'test_field', operator: 'equals', value: 'test_value' })
      expect(result[:condition]).to eq({ field: 'transformed_field' })
      expect(instance.evaluate_on).to eq('original')
    end
  end

  describe '#transform_service_request_loop_data' do
    let(:loop_data) do
      {
        item_id: '123',
        name: 'test_field'
      }
    end

    let(:item) { double('Item', id: 123, flat_fields: []) }
    let(:field) { double('Field', name: 'test_field') }

    before do
      allow(Account).to receive(:current).and_return(double(catalog_items: double(find_by: item)))
      allow(instance).to receive(:sr_field_to_api_name).and_return(field)
      allow(instance).to receive(:construct_dependency).and_return('constructed_dependency')
    end

    it 'transforms service request loop data successfully' do
      result = instance.transform_service_request_loop_data(loop_data)

      expect(result[:item_id]).to eq('constructed_dependency')
      expect(result[:name]).to eq('constructed_dependency')
      expect(result[:field_id]).to eq('constructed_dependency')
    end

    it 'returns loop_data when item is blank' do
      allow(Account).to receive(:current).and_return(double(catalog_items: double(find_by: nil)))
      result = instance.transform_service_request_loop_data(loop_data)
      expect(result).to eq(loop_data)
    end

    it 'returns loop_data when item_field is blank' do
      allow(instance).to receive(:sr_field_to_api_name).and_return(nil)
      result = instance.transform_service_request_loop_data(loop_data)
      expect(result).to eq(loop_data)
    end
  end

  describe '#transform_standard_loop_data' do
    let(:loop_data) do
      {
        name: 'test_field',
        lookup_type: 'custom'
      }
    end

    before do
      allow(instance).to receive(:set_evaluate_on_for_loop_data)
      allow(instance).to receive(:transform_field_name).and_return('transformed_field')
      allow(instance).to receive(:transform_reader_nested_rules).and_return(loop_data)
    end

    it 'transforms standard loop data with custom lookup' do
      result = instance.transform_standard_loop_data(loop_data)

      expect(result[:name]).to eq('transformed_field')
      expect(instance).to have_received(:transform_field_name).with('test_field', nil, :name)
      expect(instance).to have_received(:transform_reader_nested_rules)
    end

    it 'transforms standard loop data without lookup type' do
      loop_data.delete(:lookup_type)
      result = instance.transform_standard_loop_data(loop_data)

      expect(result[:name]).to eq('transformed_field')
      expect(instance).to have_received(:transform_field_name).with('test_field', nil, :name)
    end
  end

  describe '#transform_field_to_api_name' do
    let(:field) { double('Field', name: 'test_field', prefered_col_name: 'col_name', column_name: 'col_name', custom_fetch: 'test_field') }

    before do
      allow(instance).to receive(:evaluate_on).and_return('ticket')
      allow(instance).to receive(:fields_list).and_return([field])
      allow(instance).to receive(:construct_dependency).and_return('constructed_dependency')
      allow(instance).to receive(:field_module_type).and_return('TestFieldConfiguration')
    end

    it 'uses custom_fetch_by when provided' do
      instance.transform_field_to_api_name('test_field', :custom, :custom_fetch)

      expect(instance).to have_received(:construct_dependency).with(field, 'test_field', 'TestFieldConfiguration')
    end

    it 'uses prefered_col_name for custom field types' do
      allow(instance).to receive(:evaluate_on).and_return('ticket')
      instance.transform_field_to_api_name('test_field', :custom_field)

      expect(instance).to have_received(:construct_dependency)
    end
  end

  describe '#fields_list' do
    it 'returns contact fields when user_fields is true' do
      allow(instance).to receive(:user_fields?).and_return(true)
      allow(Account).to receive(:current).and_return(double(contact_form: double(contact_fields_from_cache: ['contact_field'])))

      result = instance.fields_list
      expect(result).to eq(['contact_field'])
    end

    it 'returns loop fields when evaluate_on_loop_context is present' do
      allow(instance).to receive(:user_fields?).and_return(false)
      allow(instance).to receive(:evaluate_on_loop_context).and_return('ticket')
      allow(instance).to receive(:loop_fields_list).and_return(['loop_field'])

      result = instance.fields_list
      expect(result).to eq(['loop_field'])
    end

    it 'returns module fields by default' do
      allow(instance).to receive(:user_fields?).and_return(false)
      allow(instance).to receive(:evaluate_on_loop_context).and_return(nil)
      allow(instance).to receive(:module_fields_list).and_return(['module_field'])

      result = instance.fields_list
      expect(result).to eq(['module_field'])
    end
  end

  describe '#loop_fields_list' do
    it 'returns ticket fields for ticket context' do
      allow(instance).to receive(:evaluate_on_loop_context).and_return('ticket')
      allow(Workspace).to receive(:current).and_return(double(all_ticket_fields_from_cache: ['ticket_field']))

      result = instance.loop_fields_list
      expect(result).to eq(['ticket_field'])
    end

    it 'returns problem fields for problem context' do
      allow(instance).to receive(:evaluate_on_loop_context).and_return('problem')
      allow(Workspace).to receive(:current).and_return(double(all_problem_fields_from_cache: ['problem_field']))

      result = instance.loop_fields_list
      expect(result).to eq(['problem_field'])
    end

    it 'returns change fields for change context' do
      allow(instance).to receive(:evaluate_on_loop_context).and_return('change')
      allow(Workspace).to receive(:current).and_return(double(all_change_fields_from_cache: ['change_field']))

      result = instance.loop_fields_list
      expect(result).to eq(['change_field'])
    end

    it 'returns release fields for release context' do
      allow(instance).to receive(:evaluate_on_loop_context).and_return('release')
      allow(Workspace).to receive(:current).and_return(double(all_release_fields_from_cache: ['release_field']))

      result = instance.loop_fields_list
      expect(result).to eq(['release_field'])
    end

    it 'returns task fields for task context' do
      allow(instance).to receive(:evaluate_on_loop_context).and_return('task')
      allow(instance).to receive(:evaluate_on).and_return('ticket')
      allow(Task::TaskFormHelper).to receive(:task_form_fields).and_return(['task_field'])

      result = instance.loop_fields_list
      expect(result).to eq(['task_field'])
    end
  end

  describe '#set_evaluate_on_for_loop_data' do
    let(:dummy_class) do
      Class.new do
        include ::InstanceManagement::WorkflowExportConcern
        attr_accessor :evaluate_on
      end
    end

    let(:instance) { dummy_class.new }

    it 'sets evaluate_on to requester for requested_for_fields', testID: 'FR-XXXX' do
      loop_data = { parent_type: 'requested_for_fields' }
      instance.set_evaluate_on_for_loop_data(loop_data)
      expect(instance.evaluate_on).to eq('requester')
    end

    it 'sets evaluate_on to requester for requester_fields', testID: 'FR-XXXX' do
      loop_data = { parent_type: 'requester_fields' }
      instance.set_evaluate_on_for_loop_data(loop_data)
      expect(instance.evaluate_on).to eq('requester')
    end

    it 'sets evaluate_on to ticket for ticket_fields', testID: 'FR-XXXX' do
      loop_data = { parent_type: 'ticket_fields' }
      instance.set_evaluate_on_for_loop_data(loop_data)
      expect(instance.evaluate_on).to eq('ticket')
    end

    it 'sets evaluate_on to problem for problem_fields', testID: 'FR-XXXX' do
      loop_data = { parent_type: 'problem_fields' }
      instance.set_evaluate_on_for_loop_data(loop_data)
      expect(instance.evaluate_on).to eq('problem')
    end

    it 'sets evaluate_on to change for change_fields', testID: 'FR-XXXX' do
      loop_data = { parent_type: 'change_fields' }
      instance.set_evaluate_on_for_loop_data(loop_data)
      expect(instance.evaluate_on).to eq('change')
    end

    it 'sets evaluate_on to release for release_fields', testID: 'FR-XXXX' do
      loop_data = { parent_type: 'release_fields' }
      instance.set_evaluate_on_for_loop_data(loop_data)
      expect(instance.evaluate_on).to eq('release')
    end

    it 'does not set evaluate_on for unsupported parent_type', testID: 'FR-XXXX' do
      loop_data = { parent_type: 'unsupported_fields' }
      instance.set_evaluate_on_for_loop_data(loop_data)
      expect(instance.evaluate_on).to be_nil
    end
  end

  describe '#loop_fields_list case branches' do
    let(:dummy_class) do
      Class.new do
        include ::InstanceManagement::WorkflowExportConcern
        attr_reader :evaluate_on_loop_context
      end
    end

    let(:instance) { dummy_class.new }

    it 'covers ticket case branch in loop_fields_list', testID: 'FR-XXXX' do
      allow(instance).to receive(:evaluate_on_loop_context).and_return('ticket')
      allow(Workspace).to receive(:current).and_return(double(all_ticket_fields_from_cache: ['ticket_field']))

      result = instance.loop_fields_list
      expect(result).to eq(['ticket_field'])
    end

    it 'covers problem case branch in loop_fields_list', testID: 'FR-XXXX' do
      allow(instance).to receive(:evaluate_on_loop_context).and_return('problem')
      allow(Workspace).to receive(:current).and_return(double(all_problem_fields_from_cache: ['problem_field']))

      result = instance.loop_fields_list
      expect(result).to eq(['problem_field'])
    end

    it 'covers change case branch in loop_fields_list', testID: 'FR-XXXX' do
      allow(instance).to receive(:evaluate_on_loop_context).and_return('change')
      allow(Workspace).to receive(:current).and_return(double(all_change_fields_from_cache: ['change_field']))

      result = instance.loop_fields_list
      expect(result).to eq(['change_field'])
    end

    it 'covers release case branch in loop_fields_list', testID: 'FR-XXXX' do
      allow(instance).to receive(:evaluate_on_loop_context).and_return('release')
      allow(Workspace).to receive(:current).and_return(double(all_release_fields_from_cache: ['release_field']))

      result = instance.loop_fields_list
      expect(result).to eq(['release_field'])
    end

    it 'covers else case when evaluate_on_loop_context does not match any when conditions', testID: 'FR-XXXX' do
      allow(instance).to receive(:evaluate_on_loop_context).and_return('unsupported_context')

      result = instance.loop_fields_list
      expect(result).to be_nil
    end

    it 'covers else case with nil evaluate_on_loop_context', testID: 'FR-XXXX' do
      allow(instance).to receive(:evaluate_on_loop_context).and_return(nil)

      result = instance.loop_fields_list
      expect(result).to be_nil
    end
  end

  # Happy Scenario: Testing new methods for lines 33-36, 41-57
  describe '#transform_subflow_defs with new input/output data handling' do
    let(:dummy_class) do
      Class.new do
        include ::InstanceManagement::WorkflowExportConcern

        def transform_nodes(event_hash)
          # Mock implementation
        end

        def transform_input_data(subflow_def_hash)
          # Mock implementation
        end

        def transform_output_data(subflow_def_hash)
          # Mock implementation
        end
      end
    end

    let(:instance) { dummy_class.new }

    it 'calls transform_input_data and transform_output_data for each subflow_def_hash' do
      subflow_def1 = { nodes: [{ wf_node: 1 }], input_data: [{ fs_object: { name: 'input1' } }], output_data: [{ fs_object: { name: 'output1' } }] }
      subflow_def2 = { nodes: [{ wf_node: 2 }], input_data: [{ fs_object: { name: 'input2' } }], output_data: [{ fs_object: { name: 'output2' } }] }
      result_hash = { subflow_defs: [subflow_def1, subflow_def2] }

      expect(instance).to receive(:transform_nodes).with(subflow_def1).ordered
      expect(instance).to receive(:transform_input_data).with(subflow_def1).ordered
      expect(instance).to receive(:transform_output_data).with(subflow_def1).ordered
      expect(instance).to receive(:transform_nodes).with(subflow_def2).ordered
      expect(instance).to receive(:transform_input_data).with(subflow_def2).ordered
      expect(instance).to receive(:transform_output_data).with(subflow_def2).ordered

      instance.transform_subflow_defs(result_hash)
    end
  end

  describe '#transform_input_data' do
    let(:dummy_class) do
      Class.new do
        include ::InstanceManagement::WorkflowExportConcern

        def transform_object_reference(fs_object, type)
          # Mock implementation
        end
      end
    end

    let(:instance) { dummy_class.new }

    it 'returns subflow_def_hash when input_data is blank' do
      subflow_def_hash = { input_data: nil, other: 'data' }

      result = instance.transform_input_data(subflow_def_hash)

      expect(result).to be(subflow_def_hash)
      expect(result[:other]).to eq('data')
    end

    it 'calls transform_object_reference for each input with fs_object and type' do
      input1 = { fs_object: { name: 'input1', value: 'val1' }, type: 'custom_objects' }
      input2 = { fs_object: { name: 'input2', value: 'val2' }, type: 'ticket_fields' }
      subflow_def_hash = { input_data: [input1, input2] }

      expect(instance).to receive(:transform_object_reference).with(input1[:fs_object], input1[:type]).ordered
      expect(instance).to receive(:transform_object_reference).with(input2[:fs_object], input2[:type]).ordered

      result = instance.transform_input_data(subflow_def_hash)

      expect(result).to eq([input1, input2])
    end

    it 'handles empty input_data array' do
      subflow_def_hash = { input_data: [], other: 'data' }

      expect(instance).not_to receive(:transform_object_reference)

      result = instance.transform_input_data(subflow_def_hash)

      expect(result).to be(subflow_def_hash)
    end
  end

  describe '#transform_output_data' do
    let(:dummy_class) do
      Class.new do
        include ::InstanceManagement::WorkflowExportConcern

        def transform_object_reference(fs_object, type)
          # Mock implementation
        end

        def transform_evaluate_on(value, output)
          # Mock implementation
        end
      end
    end

    let(:instance) { dummy_class.new }

    it 'returns subflow_def_hash when output_data is blank' do
      subflow_def_hash = { output_data: nil, other: 'data' }

      result = instance.transform_output_data(subflow_def_hash)

      expect(result).to be(subflow_def_hash)
      expect(result[:other]).to eq('data')
    end

    it 'calls transform_object_reference and transform_evaluate_on for each output' do
      output1 = { fs_object: { name: 'output1', value: 'val1' }, type: 'custom_objects', value: { evaluate_type: 'custom_objects', evaluate_on: 'field1' } }
      output2 = { fs_object: { name: 'output2', value: 'val2' }, type: 'ticket_fields', value: { evaluate_type: 'ticket_fields', evaluate_on: 'field2' } }
      subflow_def_hash = { output_data: [output1, output2] }

      expect(instance).to receive(:transform_object_reference).with(output1[:fs_object], output1[:type]).ordered
      expect(instance).to receive(:transform_evaluate_on).with(output1[:value], output1).ordered
      expect(instance).to receive(:transform_object_reference).with(output2[:fs_object], output2[:type]).ordered
      expect(instance).to receive(:transform_evaluate_on).with(output2[:value], output2).ordered

      result = instance.transform_output_data(subflow_def_hash)

      expect(result).to eq([output1, output2])
    end

    it 'handles empty output_data array' do
      subflow_def_hash = { output_data: [], other: 'data' }

      expect(instance).not_to receive(:transform_object_reference)
      expect(instance).not_to receive(:transform_evaluate_on)

      result = instance.transform_output_data(subflow_def_hash)

      expect(result).to be(subflow_def_hash)
    end
  end

  describe '#transform_input_data' do
    let(:dummy_class) do
      Class.new do
        include ::InstanceManagement::WorkflowExportConcern

        def transform_object_reference(fs_object, type)
          # Mock implementation
        end
      end
    end

    let(:instance) { dummy_class.new }

    it 'returns subflow_def_hash when input_data is blank' do
      subflow_def_hash = { input_data: nil, other: 'data' }

      result = instance.transform_input_data(subflow_def_hash)

      expect(result).to be(subflow_def_hash)
    end

    it 'calls transform_object_reference for each input' do
      input1 = { fs_object: { name: 'input1' }, type: 'custom_objects' }
      input2 = { fs_object: { name: 'input2' }, type: 'ticket_fields' }
      subflow_def_hash = { input_data: [input1, input2] }

      expect(instance).to receive(:transform_object_reference).with(input1[:fs_object], input1[:type])
      expect(instance).to receive(:transform_object_reference).with(input2[:fs_object], input2[:type])

      instance.transform_input_data(subflow_def_hash)
    end
  end

  describe '#transform_output_data' do
    let(:dummy_class) do
      Class.new do
        include ::InstanceManagement::WorkflowExportConcern

        def transform_object_reference(fs_object, type)
          # Mock implementation
        end

        def transform_evaluate_on(value, output)
          # Mock implementation
        end
      end
    end

    let(:instance) { dummy_class.new }

    it 'returns subflow_def_hash when output_data is blank' do
      subflow_def_hash = { output_data: nil, other: 'data' }

      result = instance.transform_output_data(subflow_def_hash)

      expect(result).to be(subflow_def_hash)
    end

    it 'calls transform_object_reference and transform_evaluate_on for each output' do
      output = { fs_object: { name: 'output1' }, type: 'custom_objects', value: { evaluate_type: 'custom_objects' } }
      subflow_def_hash = { output_data: [output] }

      expect(instance).to receive(:transform_object_reference).with(output[:fs_object], output[:type])
      expect(instance).to receive(:transform_evaluate_on).with(output[:value], output)

      instance.transform_output_data(subflow_def_hash)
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
      allow(instance).to receive(:node_context_data).and_return({})
    end

    it 'populates input lookup when data is valid' do
      instance.populate_subflow_input_lookup(subflow_def_hash)
      expect(instance.node_context_data[123]).to eq({ 'input1' => 'object1', 'input2' => 'object2' })
    end

    it 'returns subflow_def_hash when subflow_def_hash is blank' do
      result = instance.populate_subflow_input_lookup(nil)
      expect(result).to be_nil
    end

    it 'returns subflow_def_hash when wf_node is blank' do
      subflow_def_hash[:wf_node] = nil
      result = instance.populate_subflow_input_lookup(subflow_def_hash)
      expect(result).to eq(subflow_def_hash)
    end

    it 'returns subflow_def_hash when input_data is blank' do
      subflow_def_hash[:input_data] = nil
      result = instance.populate_subflow_input_lookup(subflow_def_hash)
      expect(result).to eq(subflow_def_hash)
    end

    it 'skips invalid input entries' do
      subflow_def_hash[:input_data] << nil
      subflow_def_hash[:input_data] << { key: nil, fs_object: 'object3' }
      instance.populate_subflow_input_lookup(subflow_def_hash)
      expect(instance.node_context_data[123]).to eq({ 'input1' => 'object1', 'input2' => 'object2' })
    end

  end

  describe '#transform_value_to_api_name' do
    let(:export_concern_class) do
      Class.new do
        include InstanceManagement::WorkflowExportConcern
      end
    end

    let(:instance) { export_concern_class.new }

    context 'when field_name is in REMOTE_FIELD_ENTITY_MAP' do
      before do
        # Mock the REMOTE_FIELD_ENTITY_MAP constant
        stub_const('InstanceManagement::InternalInstanceConfig::Constants::REMOTE_FIELD_ENTITY_MAP', {
          associated_d42_device_ids: { entity_type: 'Device', module_type: 'D42DeviceConfiguration' },
          associated_d42_resource_ids: { entity_type: 'Resource', module_type: 'D42ResourceConfiguration' },
          associated_d42_asset_ids: { entity_type: 'Asset', module_type: 'D42AssetConfiguration' },
          physicalsubtype_id: { entity_type: 'physicalsubtype', module_type: 'D42PhysicalSubtypeConfiguration' },
          asset_type_id: { entity_type: 'AssetType', module_type: 'D42AssetTypeConfiguration' }
        })
      end

      it 'calls construct_remote_dependency_config for associated_d42_device_ids' do
        field_name = :associated_d42_device_ids
        field_value = 123
        entity_field = false

        expect(instance).to receive(:construct_remote_dependency_config).with(field_name, field_value).and_return('remote_result')

        result = instance.transform_value_to_api_name(field_value, field_name, entity_field)

        expect(result).to eq('remote_result')
      end

      it 'calls construct_remote_dependency_config for associated_d42_resource_ids' do
        field_name = :associated_d42_resource_ids
        field_value = 456
        entity_field = false

        expect(instance).to receive(:construct_remote_dependency_config).with(field_name, field_value).and_return('remote_resource_result')

        result = instance.transform_value_to_api_name(field_value, field_name, entity_field)

        expect(result).to eq('remote_resource_result')
      end

      it 'calls construct_remote_dependency_config for associated_d42_asset_ids' do
        field_name = :associated_d42_asset_ids
        field_value = 789
        entity_field = false

        expect(instance).to receive(:construct_remote_dependency_config).with(field_name, field_value).and_return('remote_asset_result')

        result = instance.transform_value_to_api_name(field_value, field_name, entity_field)

        expect(result).to eq('remote_asset_result')
      end

      it 'calls construct_remote_dependency_config for physicalsubtype_id' do
        field_name = :physicalsubtype_id
        field_value = 786
        entity_field = false

        expect(instance).to receive(:construct_remote_dependency_config).with(field_name, field_value).and_return('remote_physicalsubtype_result')

        result = instance.transform_value_to_api_name(field_value, field_name, entity_field)

        expect(result).to eq('remote_physicalsubtype_result')
      end

      it 'calls construct_remote_dependency_config for asset_type_id' do
        field_name = :asset_type_id
        field_value = 687
        entity_field = false

        expect(instance).to receive(:construct_remote_dependency_config).with(field_name, field_value).and_return('remote_asset_type_result')

        result = instance.transform_value_to_api_name(field_value, field_name, entity_field)

        expect(result).to eq('remote_asset_type_result')
      end

      it 'handles string field values for remote dependencies' do
        field_name = :associated_d42_device_ids
        field_value = 'device_123'
        entity_field = false

        expect(instance).to receive(:construct_remote_dependency_config).with(field_name, field_value).and_return('remote_dependency_result_device_123')

        result = instance.transform_value_to_api_name(field_value, field_name, entity_field)

        expect(result).to eq('remote_dependency_result_device_123')
      end
    end
  end

  # Additional coverage for lines 46, 47, 59, 60, 61, 62, 63, 64, 65, 69, 70, 75
  describe '#transform_subflow_defs - additional coverage' do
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

    it 'covers lines 46-47 with name splitting' do
      allow(instance).to receive(:populate_loop_input_lookup)
      allow(instance).to receive(:populate_subflow_input_lookup)
      allow(instance).to receive(:transform_nodes)
      allow(instance).to receive(:transform_loop_data)
      allow(instance).to receive(:transform_input_data)
      allow(instance).to receive(:transform_output_data)

      result = instance.transform_subflow_defs(result_hash)
      expect(result).to eq(result_hash)
    end

    it 'covers lines 46-47 with string name' do
      result_hash[:name] = 'Test-Workflow-Node-Type-CustomObject-123'
      allow(instance).to receive(:populate_loop_input_lookup)
      allow(instance).to receive(:populate_subflow_input_lookup)
      allow(instance).to receive(:transform_nodes)
      allow(instance).to receive(:transform_loop_data)
      allow(instance).to receive(:transform_input_data)
      allow(instance).to receive(:transform_output_data)

      result = instance.transform_subflow_defs(result_hash)
      expect(result).to eq(result_hash)
    end
  end

  describe '#populate_loop_input_lookup - additional coverage' do
    let(:subflow_def_hash) do
      {
        loop_data: {
          parent_type: 'reader',
          name: 'test_field'
        }
      }
    end

    before do
      instance.node_context_data = {}
    end

    it 'covers lines 59-75 with reader parent_type' do
      wf_node = '1'
      initial_loop_wf_name = 'test-workflow-456'
      # Set up Redis data for reader type
      redis_key = "workflow_loop_context:#{initial_loop_wf_name}"
      BaseRedis.save_full_hash_in_key(redis_key, {
        'loop_evaluate_on_co_type' => 'CustomObject',
        'loop_evaluate_on_co_id' => '123'
      })
      result = instance.populate_loop_input_lookup(subflow_def_hash, wf_node, initial_loop_wf_name)
      expect(result).to eq(subflow_def_hash)
      expect(instance.node_context_data[1]).to include(
        'loop_evaluate_on_co_type': 'CustomObject',
        'loop_evaluate_on_co_id': '123'
      )
    end

    it 'covers lines 59-75 with non-reader parent_type' do
      subflow_def_hash[:loop_data][:parent_type] = 'ticket'
      wf_node = '1'
      initial_loop_wf_name = 'test-workflow-456'
      result = instance.populate_loop_input_lookup(subflow_def_hash, wf_node, initial_loop_wf_name)
      expect(result).to eq(subflow_def_hash)
      expect(instance.node_context_data[1]).to include(
        'name' => 'ticket',
        'value' => 'test_field'
      )
    end

    it 'covers lines 59-60 with blank subflow_def_hash' do
      result = instance.populate_loop_input_lookup({}, '1', 'test-workflow-456')
      expect(result).to eq({})
    end

    it 'covers lines 59-60 with blank wf_node' do
      result = instance.populate_loop_input_lookup(subflow_def_hash, '', 'test-workflow-456')
      expect(result).to eq(subflow_def_hash)
    end

    it 'covers lines 62-63 with blank loop_data' do
      subflow_def_hash[:loop_data] = nil
      result = instance.populate_loop_input_lookup(subflow_def_hash, '1', 'test-workflow-456')
      expect(result).to eq(subflow_def_hash)
    end
  end

  describe '#transform_nodes' do
    let(:dummy_class) do
      Class.new do
        include ::InstanceManagement::WorkflowExportConcern

        def transform_node(node_hash)
          # Mock implementation
        end
      end
    end

    let(:instance) { dummy_class.new }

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
            { wf_node: 85001, label: 'loop_block_node' },    # priority 1 (middle)
            { wf_node: 60001, label: 'reader_node' },       # priority 0 (first)
            { wf_node: 80001, label: 'timer_node' },        # priority 0 (first)
            { wf_node: 20001, label: 'condition_node' },    # priority 2 (last)
            { wf_node: 1, label: 'event_node' },            # priority 2 (last)
            { wf_node: 70001, label: 'orchestration_node' } # priority 0 (first)
          ]
        }

        allow(instance).to receive(:transform_node)

        instance.transform_nodes(events_hash)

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

        allow(instance).to receive(:transform_node)

        instance.transform_nodes(events_hash)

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

        allow(instance).to receive(:transform_node)

        instance.transform_nodes(events_hash)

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

        allow(instance).to receive(:transform_node)

        instance.transform_nodes(events_hash)

        # Should be sorted in reverse order within priority 2: 40001, 20001, 1
        expect(events_hash[:nodes].map { |n| n[:wf_node] }).to eq([40001, 20001, 1])
      end
    end

    context 'Edge Case: empty nodes array' do
      it 'returns early when nodes array is blank' do
        events_hash = { nodes: [] }

        expect(instance).not_to receive(:transform_node)

        result = instance.transform_nodes(events_hash)
        expect(result).to eq(events_hash)
      end

      it 'returns early when nodes key is missing' do
        events_hash = { other_key: 'value' }

        expect(instance).not_to receive(:transform_node)

        result = instance.transform_nodes(events_hash)
        expect(result).to eq(events_hash)
      end
    end
  end
end
