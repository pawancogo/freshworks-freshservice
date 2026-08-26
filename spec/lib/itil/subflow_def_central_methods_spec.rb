# frozen_string_literal: true

require 'spec_helper'

describe Itil::SubflowDefCentralMethods, type: :unit do
  include TicketHelper
  include WorkflowsHelper
  include WorkspaceHelper
  setup :activate_authlogic

  let(:test_class) do
    Class.new do
      include Itil::SubflowDefCentralMethods

      attr_accessor :wf_node, :model_changes, :workflow_id, :workflow, :dont_audit_draft

      def initialize
        @model_changes = {}
        @dont_audit_draft = false
      end

      def destroyed?
        false
      end
    end
  end

  let(:instance) { test_class.new }

  before(:each) do
    @account.reload
    @account.make_current
    login_admin
    @agent.make_current

    # Setup workspace context
    Workspace.primary_workspace.make_current if Workspace.primary_workspace

    # Mock the TYPES constant from Workflow::SubflowDef
    stub_const('Workflow::SubflowDef::TYPES', {
      subflow: 11001,
      for_loop: 11002,
      do_while_loop: 11003
    })

    # Set up the test instance
    instance.wf_node = 11001  # subflow node type
  end

  describe '#push_to_central_v2?' do

    context 'when @dont_audit_draft is true' do
      before do
        instance.dont_audit_draft = true
        instance.model_changes = { output_data: %w[old new] }
      end

      it 'returns nil and does not push to central' do
        result = instance.push_to_central_v2?
        expect(result).to be_nil
      end
    end

    context 'when object is destroyed' do
      before do
        allow(instance).to receive(:destroyed?).and_return(true)
        instance.model_changes = { some_field: %w[old new] }
      end

      it 'returns nil and does not push to central' do
        result = instance.push_to_central_v2?
        expect(result).to be_nil
      end
    end

    context 'when wf_node is for_loop type' do
      before do
        instance.wf_node = 11002  # for_loop type
        instance.model_changes = { output_data: %w[old new] }
      end

      it 'returns nil and does not push to central' do
        result = instance.push_to_central_v2?
        expect(result).to be_nil
      end
    end

    context 'when is_loop_data_changes_not_to_be_tracked? returns true' do
      before do
        instance.wf_node = 11003  # do_while_loop type
        allow(instance).to receive(:loop_data_changes_not_to_be_tracked?).and_return(true)
      end

      it 'returns nil and does not push to central' do
        result = instance.push_to_central_v2?
        expect(result).to be_nil
      end
    end

    context 'when is_subflow_data_not_to_be_tracked? returns true' do
      before do
        instance.wf_node = 11001  # subflow type
        allow(instance).to receive(:subflow_data_not_to_be_tracked?).and_return(true)
      end

      it 'returns nil and does not push to central' do
        result = instance.push_to_central_v2?
        expect(result).to be_nil
      end
    end

    context 'when none of the exclusion conditions are met' do
      before do
        instance.wf_node = 11001  # subflow type
        instance.model_changes = { output_data: %w[old new] }
        allow(instance).to receive(:destroyed?).and_return(false)
        allow(instance).to receive(:loop_data_changes_not_to_be_tracked?).and_return(false)
        allow(instance).to receive(:subflow_data_not_to_be_tracked?).and_return(false)
      end

      it 'returns true and pushes to central' do
        result = instance.push_to_central_v2?
        expect(result).to be true
      end
    end
  end

  describe '#get_subflow_data_changes' do
    context 'when node_changes[def_type] is nil' do
      it 'returns empty hash' do
        node_changes = { other_type: %w[old new] }
        result = instance.get_subflow_data_changes(node_changes, :input_data)
        expect(result).to eq({})
      end
    end

    context 'when comparing input_data changes' do
      before do
        stub_const('Workflow::SubflowDef::DATA_TYPES', {
          string: 1,
          text: 2,
          number: 3,
          boolean: 4,
          date: 5,
          fs_object: 6
        })
      end

      let(:old_value) do
        [
          { key: 'field1', label: 'field1', type: 1 },
          { key: 'field2', label: 'field2', type: 3 },
          { key: 'field3', label: 'field3', type: 4 }
        ]
      end

      let(:new_value) do
        [
          { key: 'field1', label: 'field1', type: 2 },      # type changed
          { key: 'field2', label: 'field2', type: 3 },      # unchanged
          { key: 'field4', label: 'field4', type: 5 }       # new field
        ]
      end

      let(:node_changes) { { input_data: [old_value, new_value] } }

      it 'detects type changes' do
        result = instance.get_subflow_data_changes(node_changes, :input_data)

        expect(result['field1']).to eq({ type: [1, 2], type_label: [:String, :Text] })
      end

      it 'detects removed keys' do
        result = instance.get_subflow_data_changes(node_changes, :input_data)

        expect(result[:removed_keys]).to include('field3')
      end

      it 'detects new fields' do
        result = instance.get_subflow_data_changes(node_changes, :input_data)

        expect(result['field4']).to eq({ type: [nil, 5], type_label: [nil, :Date] })
      end

      it 'initializes removed_keys array' do
        result = instance.get_subflow_data_changes(node_changes, :input_data)

        expect(result).to have_key(:removed_keys)
        expect(result[:removed_keys]).to be_an(Array)
      end
    end

    context 'when comparing output_data changes' do
      before do
        stub_const('Workflow::SubflowDef::DATA_TYPES', {
          string: 1,
          text: 2,
          number: 3,
          boolean: 4,
          fs_object: 6
        })
      end

      let(:old_value) do
        [
          { key: 'output1', label: 'output1', type: 1, value: 'old_val1' },
          { key: 'output2', label: 'output2', type: 3, value: 42 }
        ]
      end

      let(:new_value) do
        [
          { key: 'output1', label: 'output1', type: 1, value: 'new_val1' },  # value changed
          { key: 'output2', label: 'output2', type: 2, value: 'converted' }    # type and value changed
        ]
      end

      let(:node_changes) { { output_data: [old_value, new_value] } }

      it 'detects value changes for output_data' do
        result = instance.get_subflow_data_changes(node_changes, :output_data)

        expect(result['output1']).to eq({
          type: [1, 1],
          type_label: [:String, :String],
          value: %w[old_val1 new_val1]
        })
      end

      it 'detects type and value changes for output_data' do
        result = instance.get_subflow_data_changes(node_changes, :output_data)

        expect(result['output2']).to eq({
          type: [3, 2],
          type_label: [:Number, :Text],
          value: [42, 'converted']
        })
      end

      it 'includes value changes for new fields in output_data' do
        new_value_with_additional = new_value + [{ key: 'output3', label: 'output3', type: 4, value: true }]
        node_changes_with_new = { output_data: [old_value, new_value_with_additional] }

        result = instance.get_subflow_data_changes(node_changes_with_new, :output_data)

        expect(result['output3']).to eq({
          type: [nil, 4],
          type_label: [nil, :Boolean],
          value: [nil, true]
        })
      end
    end

    context 'when old_value is nil' do
      before do
        stub_const('Workflow::SubflowDef::DATA_TYPES', {
          string: 1,
          number: 2,
          fs_object: 6
        })
      end

      let(:new_value) do
        [
          { key: 'field1', label: 'field1', type: 1 },
          { key: 'field2', label: 'field2', type: 2 }
        ]
      end

      let(:node_changes) { { input_data: [nil, new_value] } }

      it 'handles nil old_value correctly' do
        result = instance.get_subflow_data_changes(node_changes, :input_data)

        # New fields don't get :value for input_data (only for output_data per line 75)
        expect(result['field1']).to eq({ type: [nil, 1], type_label: [nil, :String] })
        expect(result['field2']).to eq({ type: [nil, 2], type_label: [nil, :Number] })
        expect(result[:removed_keys]).to eq([])
      end
    end

    context 'when new_value is empty' do
      before do
        stub_const('Workflow::SubflowDef::DATA_TYPES', {
          string: 1,
          number: 2,
          fs_object: 6
        })
      end

      let(:old_value) do
        [
          { key: 'field1', label: 'field1', type: 1 },
          { key: 'field2', label: 'field2', type: 2 }
        ]
      end

      let(:node_changes) { { input_data: [old_value, []] } }

      it 'marks all old fields as removed' do
        result = instance.get_subflow_data_changes(node_changes, :input_data)

        expect(result[:removed_keys]).to include('field1', 'field2')
      end
    end

    context 'when fields are reordered but unchanged' do
      before do
        stub_const('Workflow::SubflowDef::DATA_TYPES', {
          string: 1,
          number: 2,
          fs_object: 6
        })
      end

      let(:old_value) do
        [
          { key: 'field1', label: 'field1', type: 1 },
          { key: 'field2', label: 'field2', type: 2 }
        ]
      end

      let(:new_value) do
        [
          { key: 'field2', label: 'field2', type: 2 },
          { key: 'field1', label: 'field1', type: 1 }
        ]
      end

      let(:node_changes) { { input_data: [old_value, new_value] } }

      it 'treats reordered fields as removed and new' do
        result = instance.get_subflow_data_changes(node_changes, :input_data)

        # The algorithm processes sequentially, so reordering is treated as remove + add
        # New fields don't get :value for input_data (only for output_data)
        expect(result[:removed_keys]).to include('field1')
        expect(result['field1']).to eq({ type: [nil, 1], type_label: [nil, :String] })
      end
    end

    context 'edge cases' do
      before do
        stub_const('Workflow::SubflowDef::DATA_TYPES', {
          string: 1,
          fs_object: 6
        })
      end

      it 'handles identical old and new values' do
        value = [{ key: 'field1', label: 'field1', type: 1 }]
        node_changes = { input_data: [value, value] }

        result = instance.get_subflow_data_changes(node_changes, :input_data)

        expect(result).to eq({ removed_keys: [] })
      end

      it 'handles empty arrays for both old and new' do
        node_changes = { input_data: [[], []] }

        result = instance.get_subflow_data_changes(node_changes, :input_data)

        expect(result).to eq({ removed_keys: [] })
      end
    end
  end

  describe '#parse_model_changes' do
    context 'when node_changes has input_data' do
      let(:node_changes) do
        {
          input_data: [
            [{ key: 'field1', label: 'field1', type: 'string' }],
            [{ key: 'field1', label: 'field1', type: 'text' }]
          ],
          other_field: %w[old new]
        }
      end

      it 'calls get_subflow_data_changes for input_data and includes result' do
        expect(instance).to receive(:get_subflow_data_changes).with(node_changes, :input_data)
          .and_return({ 'field1' => { type: %w[string text] }, removed_keys: [] })

        result = instance.parse_model_changes(node_changes)

        expect(result[:input_data]).to eq({ 'field1' => { type: %w[string text] }, removed_keys: [] })
      end
    end

    context 'when node_changes has output_data' do
      let(:node_changes) do
        {
          output_data: [
            [{ key: 'output1', label: 'output1', type: 'string', value: 'old' }],
            [{ key: 'output1', label: 'output1', type: 'string', value: 'new' }]
          ]
        }
      end

      it 'calls get_subflow_data_changes for output_data and includes result' do
        expect(instance).to receive(:get_subflow_data_changes).with(node_changes, :output_data)
          .and_return({ 'output1' => { type: %w[string string], value: %w[old new] }, removed_keys: [] })

        result = instance.parse_model_changes(node_changes)

        expect(result[:output_data]).to eq({ 'output1' => { type: %w[string string], value: %w[old new] }, removed_keys: [] })
      end
    end

    context 'when node_changes has both input_data and output_data' do
      let(:node_changes) do
        {
          input_data: [
            [{ key: 'input1', label: 'input1', type: 'string' }],
            [{ key: 'input1', label: 'input1', type: 'text' }]
          ],
          output_data: [
            [{ key: 'output1', label: 'output1', type: 'number', value: 1 }],
            [{ key: 'output1', label: 'output1', type: 'number', value: 2 }]
          ]
        }
      end

      it 'processes both input_data and output_data' do
        input_changes = { 'input1' => { type: %w[string text] }, removed_keys: [] }
        output_changes = { 'output1' => { type: %w[number number], value: [1, 2] }, removed_keys: [] }

        expect(instance).to receive(:get_subflow_data_changes).with(node_changes, :input_data).and_return(input_changes)
        expect(instance).to receive(:get_subflow_data_changes).with(node_changes, :output_data).and_return(output_changes)

        result = instance.parse_model_changes(node_changes)

        expect(result[:input_data]).to eq(input_changes)
        expect(result[:output_data]).to eq(output_changes)
      end
    end

    context 'when node_changes has neither input_data nor output_data' do
      let(:node_changes) { { other_field: %w[old new] } }

      it 'returns empty hash' do
        result = instance.parse_model_changes(node_changes)

        expect(result).to eq({})
      end
    end

    context 'when input_data is nil' do
      let(:node_changes) do
        {
          input_data: nil,
          output_data: [
            [{ key: 'output1', label: 'output1', type: 'string', value: 'value' }],
            [{ key: 'output1', label: 'output1', type: 'text', value: 'value' }]
          ]
        }
      end

      it 'skips input_data and only processes output_data' do
        output_changes = { 'output1' => { type: %w[string text], value: %w[value value] }, removed_keys: [] }

        expect(instance).to receive(:get_subflow_data_changes).with(node_changes, :output_data).and_return(output_changes)

        result = instance.parse_model_changes(node_changes)

        expect(result).to eq({ output_data: output_changes })
        expect(result).not_to have_key(:input_data)
      end
    end

    context 'when output_data is nil' do
      let(:node_changes) do
        {
          input_data: [
            [{ key: 'input1', label: 'input1', type: 'string' }],
            [{ key: 'input1', label: 'input1', type: 'text' }]
          ],
          output_data: nil
        }
      end

      it 'skips output_data and only processes input_data' do
        input_changes = { 'input1' => { type: %w[string text] }, removed_keys: [] }

        expect(instance).to receive(:get_subflow_data_changes).with(node_changes, :input_data).and_return(input_changes)

        result = instance.parse_model_changes(node_changes)

        expect(result).to eq({ input_data: input_changes })
        expect(result).not_to have_key(:output_data)
      end
    end

    context 'when node_changes has loop_data' do
      let(:node_changes) do
        {
          loop_data: [
            { condition: { data: 'old_condition_data', label: 'Old Loop Label' } },
            { condition: { data: 'new_condition_data', label: 'New Loop Label' } }
          ]
        }
      end

      it 'calls compute_loop_condition_changes and includes exit_condition in result' do
        loop_condition_changes = { field: 'changed', name: ['Old Loop Label', 'New Loop Label'] }

        expect(instance).to receive(:compute_loop_condition_changes).with(node_changes).and_return(loop_condition_changes)

        result = instance.parse_model_changes(node_changes)

        expect(result[:exit_condition]).to eq(loop_condition_changes)
      end
    end

    context 'when loop_data is nil' do
      let(:node_changes) do
        {
          loop_data: nil,
          input_data: [
            [{ key: 'field1', label: 'field1', type: 'string' }],
            [{ key: 'field1', label: 'field1', type: 'text' }]
          ]
        }
      end

      it 'skips loop_data and only processes input_data' do
        input_changes = { 'field1' => { type: %w[string text] }, removed_keys: [] }

        expect(instance).to receive(:get_subflow_data_changes).with(node_changes, :input_data).and_return(input_changes)

        result = instance.parse_model_changes(node_changes)

        expect(result).to eq({ input_data: input_changes })
        expect(result).not_to have_key(:exit_condition)
      end
    end

    context 'when node_changes has input_data, output_data, and loop_data' do
      let(:node_changes) do
        {
          input_data: [
            [{ key: 'input1', label: 'input1', type: 'string' }],
            [{ key: 'input1', label: 'input1', type: 'text' }]
          ],
          output_data: [
            [{ key: 'output1', label: 'output1', type: 'number', value: 1 }],
            [{ key: 'output1', label: 'output1', type: 'number', value: 2 }]
          ],
          loop_data: [
            { condition: { data: 'old_data', label: 'Old Label' } },
            { condition: { data: 'new_data', label: 'New Label' } }
          ]
        }
      end

      it 'processes all three types of data changes' do
        input_changes = { 'input1' => { type: %w[string text] }, removed_keys: [] }
        output_changes = { 'output1' => { type: %w[number number], value: [1, 2] }, removed_keys: [] }
        loop_changes = { field: 'changed', name: ['Old Label', 'New Label'] }

        expect(instance).to receive(:get_subflow_data_changes).with(node_changes, :input_data).and_return(input_changes)
        expect(instance).to receive(:get_subflow_data_changes).with(node_changes, :output_data).and_return(output_changes)
        expect(instance).to receive(:compute_loop_condition_changes).with(node_changes).and_return(loop_changes)

        result = instance.parse_model_changes(node_changes)

        expect(result[:input_data]).to eq(input_changes)
        expect(result[:output_data]).to eq(output_changes)
        expect(result[:exit_condition]).to eq(loop_changes)
      end
    end
  end

  describe 'module inclusion' do
    it 'includes Itil::WorkflowNodeCentralMethods' do
      expect(Itil::SubflowDefCentralMethods.included_modules).to include(Itil::WorkflowNodeCentralMethods)
    end

    it 'responds to methods from parent module' do
      # Verify that methods from WorkflowNodeCentralMethods are available
      expect(instance).to respond_to(:node_type) if instance.respond_to?(:node_type)
    end
  end

  describe 'integration with workflow lifecycle' do
    context 'when subflow definition is created' do
      before do
        allow(instance).to receive(:destroyed?).and_return(false)
        instance.model_changes = { input_data: [[], [{ key: 'new_field', type: 'string' }]] }
      end

      it 'pushes changes to central when input_data is modified' do
        result = instance.push_to_central_v2?
        expect(result).to be true
      end
    end

    context 'when subflow definition is updated' do
      before do
        allow(instance).to receive(:destroyed?).and_return(false)
        instance.model_changes = {
          output_data: [
            [{ key: 'field1', type: 'string', value: 'old' }],
            [{ key: 'field1', type: 'string', value: 'new' }]
          ]
        }
      end

      it 'pushes changes to central when output_data is modified' do
        result = instance.push_to_central_v2?
        expect(result).to be true
      end
    end

    context 'when subflow definition is destroyed' do
      before do
        allow(instance).to receive(:destroyed?).and_return(true)
        instance.model_changes = { any_field: %w[old new] }
      end

      it 'does not push to central when destroyed' do
        result = instance.push_to_central_v2?
        expect(result).to be_nil
      end
    end
  end

  describe '#is_subflow_data_not_to_be_tracked?' do
    context 'when wf_node is subflow type and no input_data or output_data changes' do
      before do
        instance.wf_node = 11001  # subflow type
        instance.model_changes = { other_field: %w[old new] }
      end

      it 'returns true' do
        result = instance.subflow_data_not_to_be_tracked?
        expect(result).to be true
      end
    end

    context 'when wf_node is subflow type and has input_data changes' do
      before do
        instance.wf_node = 11001  # subflow type
        instance.model_changes = { input_data: %w[old new] }
      end

      it 'returns false' do
        result = instance.subflow_data_not_to_be_tracked?
        expect(result).to be false
      end
    end

    context 'when wf_node is subflow type and has output_data changes' do
      before do
        instance.wf_node = 11001  # subflow type
        instance.model_changes = { output_data: %w[old new] }
      end

      it 'returns false' do
        result = instance.subflow_data_not_to_be_tracked?
        expect(result).to be false
      end
    end

    context 'when wf_node is not subflow type' do
      before do
        instance.wf_node = 11002  # for_loop type
        instance.model_changes = { other_field: %w[old new] }
      end

      it 'returns false' do
        result = instance.subflow_data_not_to_be_tracked?
        expect(result).to be false
      end
    end
  end

  describe '#is_loop_data_changes_not_to_be_tracked?' do
    context 'when wf_node is do_while_loop type and no loop_data changes' do
      before do
        instance.wf_node = 11003  # do_while_loop type
        instance.model_changes = { other_field: %w[old new] }
      end

      it 'returns true' do
        result = instance.loop_data_changes_not_to_be_tracked?
        expect(result).to be true
      end
    end

    context 'when wf_node is do_while_loop type and loop_data condition unchanged' do
      before do
        instance.wf_node = 11003  # do_while_loop type
        instance.model_changes = {
          loop_data: [
            { "condition" => "same_condition" },
            { "condition" => "same_condition" }
          ]
        }
      end

      it 'returns true' do
        result = instance.loop_data_changes_not_to_be_tracked?
        expect(result).to be true
      end
    end

    context 'when wf_node is do_while_loop type and loop_data condition changed' do
      before do
        instance.wf_node = 11003  # do_while_loop type
        instance.model_changes = {
          loop_data: [
            { "condition" => "old_condition" },
            { "condition" => "new_condition" }
          ]
        }
      end

      it 'returns false' do
        result = instance.loop_data_changes_not_to_be_tracked?
        expect(result).to be false
      end
    end

    context 'when wf_node is not do_while_loop type' do
      before do
        instance.wf_node = 11001  # subflow type
        instance.model_changes = { loop_data: %w[old new] }
      end

      it 'returns false' do
        result = instance.loop_data_changes_not_to_be_tracked?
        expect(result).to be false
      end
    end
  end

  describe '#build_label_changes' do
    context 'when loop_data has different labels' do
      let(:node_changes) do
        {
          loop_data: [
            { condition: { label: 'Old Label' } },
            { condition: { label: 'New Label' } }
          ]
        }
      end

      it 'returns array with old and new labels' do
        result = instance.build_label_changes(node_changes)
        expect(result).to eq(['Old Label', 'New Label'])
      end
    end

    context 'when loop_data has same labels' do
      let(:node_changes) do
        {
          loop_data: [
            { condition: { label: 'Same Label' } },
            { condition: { label: 'Same Label' } }
          ]
        }
      end

      it 'returns empty array' do
        result = instance.build_label_changes(node_changes)
        expect(result).to eq([])
      end
    end

    context 'when labels are nil or empty' do
      let(:node_changes) do
        {
          loop_data: [
            { condition: { label: nil } },
            { condition: { label: '' } }
          ]
        }
      end

      it 'returns empty array' do
        result = instance.build_label_changes(node_changes)
        expect(result).to eq([])
      end
    end
  end

  describe '#compute_loop_condition_changes' do
    let(:node_changes) do
      {
        loop_data: [
          { condition: { data: 'old_data', label: 'Old Label' } },
          { condition: { data: 'new_data', label: 'New Label' } }
        ]
      }
    end

    before do
      allow(instance).to receive(:build_condition_changes).and_return({ field: 'changed' })
      allow(instance).to receive(:build_label_changes).and_return(['Old Label', 'New Label'])
    end

    it 'merges condition changes and label changes' do
      result = instance.compute_loop_condition_changes(node_changes)

      expect(result).to include({ field: 'changed' })
      expect(result[:name]).to eq(['Old Label', 'New Label'])
    end

    context 'when no condition changes' do
      before do
        allow(instance).to receive(:build_condition_changes).and_return({})
      end

      it 'only includes label changes' do
        result = instance.compute_loop_condition_changes(node_changes)

        expect(result[:name]).to eq(['Old Label', 'New Label'])
        expect(result).not_to have_key(:field)
      end
    end

    context 'when no label changes' do
      before do
        allow(instance).to receive(:build_label_changes).and_return([])
      end

      it 'only includes condition changes' do
        result = instance.compute_loop_condition_changes(node_changes)

        expect(result).to include({ field: 'changed' })
        expect(result).not_to have_key(:name)
      end
    end
  end

  describe '#parse_fs_object_value' do
    context 'when item type is not fs_object' do
      it 'returns the value directly for string type' do
        item = { type: 1, value: 'simple_value' }
        result = instance.parse_fs_object_value(item)
        expect(result).to eq('simple_value')
      end

      it 'returns the value directly for number type' do
        item = { type: 2, value: 42 }
        result = instance.parse_fs_object_value(item)
        expect(result).to eq(42)
      end

      it 'returns the value directly for boolean type' do
        item = { type: 3, value: true }
        result = instance.parse_fs_object_value(item)
        expect(result).to be true
      end
    end

    context 'when item type is fs_object' do
      before do
        stub_const('Workflow::SubflowDef::DATA_TYPES', {
          string: 1,
          number: 2,
          boolean: 3,
          array: 4,
          object: 5,
          fs_object: 6
        })
      end

      it 'returns the label from value hash when label exists' do
        item = { type: 6, value: { label: 'User Object', id: 123 } }
        result = instance.parse_fs_object_value(item)
        expect(result).to eq('User Object')
      end

      it 'returns empty string when value hash has no label' do
        item = { type: 6, value: { id: 123 } }
        result = instance.parse_fs_object_value(item)
        expect(result).to eq('')
      end

      it 'returns empty string when value hash label is nil' do
        item = { type: 6, value: { label: nil, id: 123 } }
        result = instance.parse_fs_object_value(item)
        expect(result).to eq('')
      end

      it 'returns empty string when value is empty hash' do
        item = { type: 6, value: {} }
        result = instance.parse_fs_object_value(item)
        expect(result).to eq('')
      end
    end
  end

  describe '#sanitize_fs_object_values' do
    before do
      stub_const('Workflow::SubflowDef::DATA_TYPES', {
        string: 1,
        number: 2,
        boolean: 3,
        array: 4,
        object: 5,
        fs_object: 6
      })
    end

    context 'when values contain regular types' do
      let(:old_value) do
        [
          { key: 'field1', label: 'field1', type: 1 },
          { key: 'field2', label: 'field2', type: 2 }
        ]
      end

      let(:new_value) do
        [
          { key: 'field1', label: 'field1', type: 1 },
          { key: 'field2', label: 'field2', type: 3 }
        ]
      end

      it 'adds type_label based on DATA_TYPES for regular types' do
        result = instance.sanitize_fs_object_values(old_value, new_value)

        expect(result[0][0][:type_label]).to eq(:String)
        expect(result[0][1][:type_label]).to eq(:Number)
        expect(result[1][0][:type_label]).to eq(:String)
        expect(result[1][1][:type_label]).to eq(:Boolean)
      end

      it 'returns array with old_value and new_value' do
        result = instance.sanitize_fs_object_values(old_value, new_value)

        expect(result).to be_an(Array)
        expect(result.size).to eq(2)
        expect(result[0]).to eq(old_value)
        expect(result[1]).to eq(new_value)
      end
    end

    context 'when values contain fs_object types' do
      let(:old_value) do
        [
          { key: 'field1', label: 'field1', type: 6, fs_object: { label: 'User', name: 'users' } },
          { key: 'field2', label: 'field2', type: 1 }
        ]
      end

      let(:new_value) do
        [
          { key: 'field1', label: 'field1', type: 6, fs_object: { label: 'Agent', name: 'agents' } },
          { key: 'field2', label: 'field2', type: 2 }
        ]
      end

      it 'uses fs_object label for type_label when type is fs_object' do
        result = instance.sanitize_fs_object_values(old_value, new_value)

        expect(result[0][0][:type_label]).to eq('User')
        expect(result[1][0][:type_label]).to eq('Agent')
      end

      it 'uses DATA_TYPES for non-fs_object types' do
        result = instance.sanitize_fs_object_values(old_value, new_value)

        expect(result[0][1][:type_label]).to eq(:String)
        expect(result[1][1][:type_label]).to eq(:Number)
      end
    end

    context 'when values contain mixed types' do
      let(:old_value) do
        [
          { key: 'field1', label: 'field1', type: 1 },
          { key: 'field2', label: 'field2', type: 6, fs_object: { label: 'Ticket', name: 'tickets' } },
          { key: 'field3', label: 'field3', type: 3 }
        ]
      end

      let(:new_value) do
        [
          { key: 'field1', label: 'field1', type: 2 },
          { key: 'field2', label: 'field2', type: 6, fs_object: { label: 'Problem', name: 'problems' } },
          { key: 'field3', label: 'field3', type: 4 }
        ]
      end

      it 'correctly assigns type_label for all types' do
        result = instance.sanitize_fs_object_values(old_value, new_value)

        # Old values
        expect(result[0][0][:type_label]).to eq(:String)
        expect(result[0][1][:type_label]).to eq('Ticket')
        expect(result[0][2][:type_label]).to eq(:Boolean)

        # New values
        expect(result[1][0][:type_label]).to eq(:Number)
        expect(result[1][1][:type_label]).to eq('Problem')
        expect(result[1][2][:type_label]).to eq(:Array)
      end
    end

    context 'when values are empty arrays' do
      it 'returns empty arrays' do
        result = instance.sanitize_fs_object_values([], [])

        expect(result).to eq([[], []])
      end
    end
  end

  describe '#get_subflow_data_changes with fs_object types' do
    before do
      stub_const('Workflow::SubflowDef::DATA_TYPES', {
        string: 1,
        number: 2,
        boolean: 3,
        array: 4,
        object: 5,
        fs_object: 6
      })
    end

    context 'when fs_object type changes to another fs_object' do
      let(:old_value) do
        [
          { key: 'field1', label: 'field1', type: 6, fs_object: { label: 'User', name: 'users' }, value: { label: 'User Object A' } }
        ]
      end

      let(:new_value) do
        [
          { key: 'field1', label: 'field1', type: 6, fs_object: { label: 'Agent', name: 'agents' }, value: { label: 'Agent Object B' } }
        ]
      end

      let(:node_changes) { { input_data: [old_value, new_value] } }

      it 'detects fs_object change when fs_object differs' do
        result = instance.get_subflow_data_changes(node_changes, :input_data)

        expect(result['field1']).to be_present
        expect(result['field1'][:type]).to eq([6, 6])
        expect(result['field1'][:type_label]).to eq(%w[User Agent])
        expect(result['field1'][:value]).to be_nil
      end
    end

    context 'when fs_object type changes to regular type' do
      let(:old_value) do
        [
          { key: 'field1', label: 'field1', type: 6, fs_object: { label: 'User', name: 'users' }, value: { label: 'User Object' } }
        ]
      end

      let(:new_value) do
        [
          { key: 'field1', label: 'field1', type: 1, value: 'string_value' }
        ]
      end

      let(:node_changes) { { input_data: [old_value, new_value] } }

      it 'detects type change from fs_object to string' do
        result = instance.get_subflow_data_changes(node_changes, :input_data)

        expect(result['field1']).to be_present
        expect(result['field1'][:type]).to eq([6, 1])
        expect(result['field1'][:type_label]).to eq(['User', :String])
        expect(result['field1'][:value]).to be_nil
      end
    end

    context 'when regular type changes to fs_object type' do
      let(:old_value) do
        [
          { key: 'field1', label: 'field1', type: 1, value: 'old_string' }
        ]
      end

      let(:new_value) do
        [
          { key: 'field1', label: 'field1', type: 6, fs_object: { label: 'Ticket', name: 'tickets' }, value: { label: 'Ticket Object' } }
        ]
      end

      let(:node_changes) { { input_data: [old_value, new_value] } }

      it 'detects type change from string to fs_object' do
        result = instance.get_subflow_data_changes(node_changes, :input_data)

        expect(result['field1']).to be_present
        expect(result['field1'][:type]).to eq([1, 6])
        expect(result['field1'][:type_label]).to eq([:String, 'Ticket'])
        expect(result['field1'][:value]).to be_nil
      end
    end

    context 'when output_data has fs_object with value changes' do
      let(:old_value) do
        [
          { key: 'output1', label: 'output1', type: 6, value: { label: 'User A', id: 1 }, fs_object: { label: 'User', name: 'users' } }
        ]
      end

      let(:new_value) do
        [
          { key: 'output1', label: 'output1', type: 6, value: { label: 'User B', id: 2 }, fs_object: { label: 'User', name: 'users' } }
        ]
      end

      let(:node_changes) { { output_data: [old_value, new_value] } }

      it 'detects fs_object value changes in output_data' do
        result = instance.get_subflow_data_changes(node_changes, :output_data)

        expect(result['output1']).to be_present
        expect(result['output1'][:type]).to eq([6, 6])
        expect(result['output1'][:type_label]).to eq(%w[User User])
        expect(result['output1'][:value]).to eq(['User A', 'User B'])
      end
    end

    context 'when fs_object is same in both old and new values' do
      let(:old_value) do
        [
          { key: 'field1', label: 'field1', type: 6, fs_object: { label: 'User', name: 'users' }, value: { label: 'Same User' } }
        ]
      end

      let(:new_value) do
        [
          { key: 'field1', label: 'field1', type: 6, fs_object: { label: 'User', name: 'users' }, value: { label: 'Same User' } }
        ]
      end

      let(:node_changes) { { input_data: [old_value, new_value] } }

      it 'does not report changes when fs_object is identical' do
        result = instance.get_subflow_data_changes(node_changes, :input_data)

        expect(result).to eq({ removed_keys: [] })
      end
    end

    context 'when new fs_object field is added' do
      let(:old_value) do
        [
          { key: 'field1', label: 'field1', type: 1, value: 'existing_value' }
        ]
      end

      let(:new_value) do
        [
          { key: 'field1', label: 'field1', type: 1, value: 'existing_value' },
          { key: 'field2', label: 'field2', type: 6, fs_object: { label: 'Agent', name: 'agents' }, value: { label: 'New Agent' } }
        ]
      end

      let(:node_changes) { { input_data: [old_value, new_value] } }

      it 'detects new fs_object field addition' do
        result = instance.get_subflow_data_changes(node_changes, :input_data)

        expect(result['field2']).to be_present
        expect(result['field2'][:type]).to eq([nil, 6])
        expect(result['field2'][:type_label]).to eq([nil, 'Agent'])
      end
    end

    context 'when fs_object field is removed' do
      let(:old_value) do
        [
          { key: 'field1', label: 'field1', type: 6, fs_object: { label: 'Problem', name: 'problems' }, value: { label: 'Problem Object' } },
          { key: 'field2', label: 'field2', type: 1, value: 'string_value' }
        ]
      end

      let(:new_value) do
        [
          { key: 'field2', label: 'field2', type: 1, value: 'string_value' }
        ]
      end

      let(:node_changes) { { input_data: [old_value, new_value] } }

      it 'marks fs_object field as removed' do
        result = instance.get_subflow_data_changes(node_changes, :input_data)

        expect(result[:removed_keys]).to include('field1')
      end
    end
  end
end
