# frozen_string_literal: true

require 'spec_helper'

describe Itil::WorkflowSubflowCentralMethods, type: :unit do
  setup :activate_authlogic
  include TicketHelper
  include WorkflowsHelper
  include WorkspaceHelper
  include Itil::WorkflowSubflowCentralMethods

  before_all do
    ActsAsTenant.current_tenant = @account
  end

  before(:each) do
    @account.reload
    @account.make_current
    login_admin
    @agent.make_current

    # Setup workspace context
    Workspace.primary_workspace.make_current if Workspace.primary_workspace
  end

  def account
    Account.current
  end

  describe '#build_subflow_changes' do
    context 'when old_value is nil (new subflow scenario)' do
      it 'creates changes for all new mappings with nil as old values' do
        node_changes = [
          nil,
          {
            mappings: [
              { key: 'input1', value: 'value1' },
              { key: 'input2', value: 'value2' },
              { key: 'input3', value: 'value3' }
            ]
          }
        ]

        result = build_subflow_changes(node_changes)

        expect(result).to eq({
          mappings: {
            'input1' => { value: [nil, 'value1'] },
            'input2' => { value: [nil, 'value2'] },
            'input3' => { value: [nil, 'value3'] }
          }
        })
      end

      it 'handles empty new mappings when old_value is nil' do
        node_changes = [nil, { mappings: [] }]

        result = build_subflow_changes(node_changes)

        expect(result).to eq({ mappings: {} })
      end

      it 'handles missing mappings key when old_value is nil' do
        node_changes = [nil, {}]

        result = build_subflow_changes(node_changes)

        expect(result).to eq({ mappings: {} })
      end
    end

    context 'when old_value exists (updating existing subflow)' do
      it 'detects changes in mapping values for matching keys' do
        node_changes = [
          {
            mappings: [
              { key: 'input1', value: 'old_value1' },
              { key: 'input2', value: 'old_value2' },
              { key: 'input3', value: 'unchanged_value' }
            ]
          },
          {
            mappings: [
              { key: 'input1', value: 'new_value1' },
              { key: 'input2', value: 'new_value2' },
              { key: 'input3', value: 'unchanged_value' }
            ]
          }
        ]

        result = build_subflow_changes(node_changes)

        expect(result).to eq({
          mappings: {
            'input1' => { value: %w[old_value1 new_value1] },
            'input2' => { value: %w[old_value2 new_value2] }
          }
        })
      end

      it 'handles mismatched keys by skipping old items with non-matching keys' do
        node_changes = [
          {
            mappings: [
              { key: 'old_input1', value: 'old_value1' },
              { key: 'input2', value: 'old_value2' },
              { key: 'old_input3', value: 'old_value3' }
            ]
          },
          {
            mappings: [
              { key: 'input2', value: 'new_value2' },
              { key: 'new_input4', value: 'new_value4' }
            ]
          }
        ]

        result = build_subflow_changes(node_changes)

        expect(result).to eq({
          mappings: {
            'input2' => { value: %w[old_value2 new_value2] },
            'new_input4' => { value: [nil, 'new_value4'] }
          }
        })
      end

      it 'adds new mappings that were not in the old value' do
        node_changes = [
          {
            mappings: [
              { key: 'input1', value: 'value1' }
            ]
          },
          {
            mappings: [
              { key: 'input1', value: 'value1' },
              { key: 'input2', value: 'new_value2' },
              { key: 'input3', value: 'new_value3' }
            ]
          }
        ]

        result = build_subflow_changes(node_changes)

        expect(result).to eq({
          mappings: {
            'input2' => { value: [nil, 'new_value2'] },
            'input3' => { value: [nil, 'new_value3'] }
          }
        })
      end

      it 'handles when new mappings are fewer than old mappings' do
        node_changes = [
          {
            mappings: [
              { key: 'input1', value: 'value1' },
              { key: 'input2', value: 'value2' },
              { key: 'input3', value: 'value3' }
            ]
          },
          {
            mappings: [
              { key: 'input1', value: 'updated_value1' }
            ]
          }
        ]

        result = build_subflow_changes(node_changes)

        expect(result).to eq({
          mappings: {
            'input1' => { value: %w[value1 updated_value1] }
          }
        })
      end

      it 'handles completely different key sets' do
        node_changes = [
          {
            mappings: [
              { key: 'old_key1', value: 'old_value1' },
              { key: 'old_key2', value: 'old_value2' }
            ]
          },
          {
            mappings: [
              { key: 'new_key1', value: 'new_value1' },
              { key: 'new_key2', value: 'new_value2' }
            ]
          }
        ]

        result = build_subflow_changes(node_changes)

        expect(result).to eq({
          mappings: {
            'new_key1' => { value: [nil, 'new_value1'] },
            'new_key2' => { value: [nil, 'new_value2'] }
          }
        })
      end
    end

    context 'edge cases' do
      it 'handles empty old and new mappings' do
        node_changes = [
          { mappings: [] },
          { mappings: [] }
        ]

        result = build_subflow_changes(node_changes)

        expect(result).to eq({ mappings: {} })
      end

      it 'handles nil values in mappings' do
        node_changes = [
          {
            mappings: [
              { key: 'input1', value: nil }
            ]
          },
          {
            mappings: [
              { key: 'input1', value: 'new_value' }
            ]
          }
        ]

        result = build_subflow_changes(node_changes)

        expect(result).to eq({
          mappings: {
            'input1' => { value: [nil, 'new_value'] }
          }
        })
      end

      it 'handles complex value types (Arrays are preserved, Hashes without :label become nil)' do
        node_changes = [
          {
            mappings: [
              { key: 'input1', value: { nested: 'object' } },
              { key: 'input2', value: [1, 2, 3] }
            ]
          },
          {
            mappings: [
              { key: 'input1', value: { nested: 'updated_object' } },
              { key: 'input2', value: [4, 5, 6] }
            ]
          }
        ]

        result = build_subflow_changes(node_changes)

        # Note: Hashes without :label key become nil after label extraction
        expect(result).to eq({
          mappings: {
            'input2' => { value: [[1, 2, 3], [4, 5, 6]] }
          }
        })
      end

      it 'handles string and symbol keys consistently' do
        node_changes = [
          {
            mappings: [
              { key: :input1, value: 'value1' }
            ]
          },
          {
            mappings: [
              { key: :input1, value: 'new_value1' }
            ]
          }
        ]

        result = build_subflow_changes(node_changes)

        expect(result).to eq({
          mappings: {
            input1: { value: %w[value1 new_value1] }
          }
        })
      end
    end

    context 'Hash value with :label key extraction' do
      it 'extracts label from old_value Hash when present' do
        node_changes = [
          {
            mappings: [
              { key: 'input1', value: { label: 'Old Label', id: 123 } }
            ]
          },
          {
            mappings: [
              { key: 'input1', value: 'new_value' }
            ]
          }
        ]

        result = build_subflow_changes(node_changes)

        expect(result).to eq({
          mappings: {
            'input1' => { value: ['Old Label', 'new_value'] }
          }
        })
      end

      it 'extracts label from new_value Hash when present' do
        node_changes = [
          {
            mappings: [
              { key: 'input1', value: 'old_value' }
            ]
          },
          {
            mappings: [
              { key: 'input1', value: { label: 'New Label', id: 456 } }
            ]
          }
        ]

        result = build_subflow_changes(node_changes)

        expect(result).to eq({
          mappings: {
            'input1' => { value: ['old_value', 'New Label'] }
          }
        })
      end

      it 'extracts labels from both old and new Hash values' do
        node_changes = [
          {
            mappings: [
              { key: 'input1', value: { label: 'Old Label', id: 123 } },
              { key: 'input2', value: { label: 'Old Label 2', data: 'extra' } }
            ]
          },
          {
            mappings: [
              { key: 'input1', value: { label: 'New Label', id: 456 } },
              { key: 'input2', value: { label: 'New Label 2', data: 'updated' } }
            ]
          }
        ]

        result = build_subflow_changes(node_changes)

        expect(result).to eq({
          mappings: {
            'input1' => { value: ['Old Label', 'New Label'] },
            'input2' => { value: ['Old Label 2', 'New Label 2'] }
          }
        })
      end

      it 'handles mixed Hash with label and non-Hash values in same mappings' do
        node_changes = [
          {
            mappings: [
              { key: 'input1', value: { label: 'Extracted Label' } },
              { key: 'input2', value: 'simple_string' },
              { key: 'input3', value: 123 }
            ]
          },
          {
            mappings: [
              { key: 'input1', value: { label: 'New Extracted Label' } },
              { key: 'input2', value: 'updated_string' },
              { key: 'input3', value: 456 }
            ]
          }
        ]

        result = build_subflow_changes(node_changes)

        expect(result).to eq({
          mappings: {
            'input1' => { value: ['Extracted Label', 'New Extracted Label'] },
            'input2' => { value: %w[simple_string updated_string] },
            'input3' => { value: [123, 456] }
          }
        })
      end

      it 'extracts label when old_value is nil and new_value has Hash with label' do
        node_changes = [
          nil,
          {
            mappings: [
              { key: 'input1', value: { label: 'New Label', metadata: 'extra' } },
              { key: 'input2', value: 'regular_value' }
            ]
          }
        ]

        result = build_subflow_changes(node_changes)

        expect(result).to eq({
          mappings: {
            'input1' => { value: [nil, 'New Label'] },
            'input2' => { value: [nil, 'regular_value'] }
          }
        })
      end

      it 'handles Hash without label key (extracts nil, so no change detected)' do
        node_changes = [
          {
            mappings: [
              { key: 'input1', value: { name: 'Object', id: 789 } }
            ]
          },
          {
            mappings: [
              { key: 'input1', value: { name: 'Updated Object', id: 999 } }
            ]
          }
        ]

        result = build_subflow_changes(node_changes)

        # When Hash doesn't have :label key, extraction returns nil
        # Both old and new become nil, so no change is detected (nil -> nil)
        expect(result).to eq({
          mappings: {}
        })
      end

      it 'handles when label value is nil in Hash' do
        node_changes = [
          {
            mappings: [
              { key: 'input1', value: { label: nil } }
            ]
          },
          {
            mappings: [
              { key: 'input1', value: { label: 'New Label' } }
            ]
          }
        ]

        result = build_subflow_changes(node_changes)

        expect(result).to eq({
          mappings: {
            'input1' => { value: [nil, 'New Label'] }
          }
        })
      end

      it 'handles label extraction with mismatched keys scenario' do
        node_changes = [
          {
            mappings: [
              { key: 'old_key1', value: { label: 'Old Label 1' } },
              { key: 'input2', value: { label: 'Old Label 2' } }
            ]
          },
          {
            mappings: [
              { key: 'input2', value: { label: 'New Label 2' } },
              { key: 'new_key3', value: { label: 'New Label 3' } }
            ]
          }
        ]

        result = build_subflow_changes(node_changes)

        expect(result).to eq({
          mappings: {
            'input2' => { value: ['Old Label 2', 'New Label 2'] },
            'new_key3' => { value: [nil, 'New Label 3'] }
          }
        })
      end
    end

    context 'performance considerations' do
      it 'handles large arrays efficiently' do
        old_mappings = (1..1000).map { |i| { key: "input#{i}", value: "old_value#{i}" } }
        new_mappings = (1..1000).map { |i| { key: "input#{i}", value: "new_value#{i}" } }

        node_changes = [
          { mappings: old_mappings },
          { mappings: new_mappings }
        ]

        start_time = Time.current
        result = build_subflow_changes(node_changes)
        end_time = Time.current

        expect(end_time - start_time).to be < 1.0 # Should complete within 1 second
        expect(result[:mappings].size).to eq(1000)
        expect(result[:mappings]['input1']).to eq({ value: %w[old_value1 new_value1] })
        expect(result[:mappings]['input1000']).to eq({ value: %w[old_value1000 new_value1000] })
      end
    end
  end

  describe 'module inclusion' do
    it 'includes Itil::WorkflowNodeCentralMethods' do
      expect(Itil::WorkflowSubflowCentralMethods.included_modules).to include(Itil::WorkflowNodeCentralMethods)
    end

    it 'responds to methods from WorkflowNodeCentralMethods' do
      test_object = Object.new.extend(Itil::WorkflowSubflowCentralMethods)

      # These methods come from WorkflowNodeCentralMethods
      expect(test_object).to respond_to(:node_type)
      expect(test_object).to respond_to(:collect_properties_v2)
    end
  end

  describe 'integration with WorkflowNodeCentralMethods' do
    before do
      # Mock the WORKFLOW_CONSTANTS for node_type method
      stub_const('Workflow::WORKFLOW_CONSTANTS', {
        subflow: 90000..94999
      })
    end

    it 'can determine node type correctly for subflow' do
      test_object = Object.new.extend(Itil::WorkflowSubflowCentralMethods)

      expect(test_object.node_type(90000)).to eq(:subflow)
      expect(test_object.node_type(94999)).to eq(:subflow)
    end
  end
end
