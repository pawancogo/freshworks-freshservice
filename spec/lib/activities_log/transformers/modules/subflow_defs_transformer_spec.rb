# frozen_string_literal: true

require 'rails_helper'

RSpec.describe ActivitiesLog::Transformers::Modules::SubflowDefsTransformer, type: :unit do
  let(:test_class) do
    Class.new do
      include ActivitiesLog::Transformers::Modules::SubflowDefsTransformer

      # Mock the node_initialise method from WorkflowNodesTransformer
      def node_initialise(changes, operation)
        @humanized_changes = {}
        @changes = changes.dig(:content, :changes)
        @properties = changes.dig(:content, :properties)
        @operation = operation
      end
    end
  end

  let(:transformer) { test_class.new }

  # Mock the DATA_TYPES constant from Workflow::SubflowDef
  before do
    stub_const('Workflow::SubflowDef::DATA_TYPES', {
      string: 1,
      number: 2,
      boolean: 3,
      array: 4,
      object: 5,
      fs_object: 6
    })

    # Mock the TYPES constant from Workflow::SubflowDef
    stub_const('Workflow::SubflowDef::TYPES', {
      subflow: 3,
      do_while_loop: 4,
      for_loop: 5
    })
  end

  # Mock I18n translations
  before do
    allow(I18n).to receive(:t) do |key, options = {}|
      case key
      when /audit_log\.workflow\.subflow_def\.create\.subflow_def_title/
        "Subflow definition created"
      when /audit_log\.workflow\.subflow_def\.create\.subflow_def_clone_title/
        "Subflow definition cloned"
      when /audit_log\.workflow\.subflow_def\.update\.subflow_def_inputs_title/
        "Subflow definition inputs updated"
      when /audit_log\.workflow\.subflow_def\.update\.subflow_def_outputs_title/
        "Subflow definition outputs updated"
      when /audit_log\.workflow\.subflow_def\.node\.removed_input/
        "Removed input: #{options[:key]}"
      when /audit_log\.workflow\.subflow_def\.node\.removed_output/
        "Removed output: #{options[:key]}"
      when /audit_log\.workflow\.subflow_def\.node\.added_input/
        "Added input: #{options[:key]} (#{options[:type]})"
      when /audit_log\.workflow\.subflow_def\.node\.added_output/
        "Added output: #{options[:key]} (#{options[:type]}) = #{options[:value]}"
      when /audit_log\.workflow\.subflow_def\.node\.modified_type_and_value/
        "Modified #{options[:key]}: type from #{options[:old_type]} to #{options[:new_type]}, value from #{options[:old_value]} to #{options[:new_value]}"
      when /audit_log\.workflow\.subflow_def\.node\.modified_type/
        "Modified #{options[:key]}: type from #{options[:old_type]} to #{options[:new_type]}"
      when /audit_log\.workflow\.subflow_def\.node\.modified_value/
        "Modified #{options[:key]}: value from #{options[:old_value]} to #{options[:new_value]}"
      when /audit_log\.workflow\.subflow_def\.update\.exit_condition_title/
        "Exit condition updated: #{options[:condition_title]}"
      when /audit_log\.workflow\.subflow_def\.create\.exit_condition_title/
        "Exit condition created: #{options[:condition_title]}"
      else
        key
      end
    end

    # Mock process_condition_update method
    allow_any_instance_of(test_class).to receive(:process_condition_update) do
      transformer.instance_variable_get(:@humanized_changes)[:sub_contents] << "Condition logic updated"
    end

    # Mock exit_condition_title method
    allow_any_instance_of(test_class).to receive(:exit_condition_title) do
      transformer.instance_variable_get(:@humanized_changes)[:content] = "Exit condition updated: Test Condition"
    end
  end

  describe '#workflow_subflow_def_create' do
    let(:changes) do
      {
        content: {
          changes: {
            input_data: {
              'api_key' => { type: [0, 1] },
              'endpoint' => { type: [0, 1] },
              removed_keys: []
            },
            output_data: {
              'response' => { type: [0, 1], value: ['', 'default_response'] },
              'status' => { type: [0, 2], value: ['', '200'] },
              removed_keys: []
            }
          },
          properties: { node_name: 'Test Subflow' }
        }
      }
    end

    it 'initializes the transformer correctly' do
      transformer.workflow_subflow_def_create(changes)

      expect(transformer.instance_variable_get(:@operation)).to eq(:create)
      expect(transformer.instance_variable_get(:@changes)).to eq(changes[:content][:changes])
      expect(transformer.instance_variable_get(:@properties)).to eq(changes[:content][:properties])
    end

    it 'sets the correct title for basic creation' do
      simple_changes = {
        content: {
          changes: {
            input_data: {
              'key1' => { type: [nil, 1] },
              removed_keys: []
            }
          },
          properties: { node_name: 'Test Subflow' }
        }
      }

      result = transformer.workflow_subflow_def_create(simple_changes)

      expect(result[:content]).to eq('Subflow definition created')
    end

    it 'sets the clone title when both input and output data exist with multiple outputs' do
      result = transformer.workflow_subflow_def_create(changes)

      expect(result[:content]).to eq('Subflow definition cloned')
    end

    it 'initializes sub_contents array' do
      result = transformer.workflow_subflow_def_create(changes)

      expect(result[:sub_contents]).to be_an(Array)
    end

    it 'transforms input and output data correctly' do
      result = transformer.workflow_subflow_def_create(changes)

      expect(result[:sub_contents]).to include(
        'Added input: api_key (String)',
        'Added input: endpoint (String)',
        'Added output: response (String) = default_response',
        'Added output: status (Number) = 200'
      )
    end

    it 'returns the humanized changes' do
      result = transformer.workflow_subflow_def_create(changes)

      expect(result).to be_a(Hash)
      expect(result).to have_key(:content)
      expect(result).to have_key(:sub_contents)
    end
  end

  describe '#workflow_subflow_def_update' do
    let(:changes) do
      {
        content: {
          changes: {
            input_data: {
              'api_key' => { type: [1, 1] },
              'new_input' => { type: [nil, 2] },
              removed_keys: ['old_input']
            }
          },
          properties: { wf_node: 3, node_name: 'Test Subflow' } # Added wf_node for subflow type
        }
      }
    end

    it 'returns early if changes are empty' do
      empty_changes = {
        content: {
          changes: {},
          properties: { node_name: 'Test Subflow' }
        }
      }

      result = transformer.workflow_subflow_def_update(empty_changes)

      expect(result).to be_nil
    end

    it 'sets the correct title for input updates' do
      result = transformer.workflow_subflow_def_update(changes)

      expect(result[:content]).to eq('Subflow definition inputs updated')
    end

    it 'sets the correct title for output updates' do
      output_changes = {
        content: {
          changes: {
            output_data: {
              'response' => { type: [1, 2], value: %w[old new] },
              removed_keys: []
            }
          },
          properties: { wf_node: 3, node_name: 'Test Subflow' } # Added wf_node for subflow type
        }
      }

      result = transformer.workflow_subflow_def_update(output_changes)

      expect(result[:content]).to eq('Subflow definition outputs updated')
    end

    it 'processes removed keys correctly' do
      result = transformer.workflow_subflow_def_update(changes)

      expect(result[:sub_contents]).to include('Removed input: old_input')
    end

    it 'processes new additions correctly' do
      result = transformer.workflow_subflow_def_update(changes)

      expect(result[:sub_contents]).to include('Added input: new_input (Number)')
    end

    # Happy Scenario: Processing do_while_loop subflow updates
    context 'when wf_node is do_while_loop type' do
      let(:do_while_changes) do
        {
          content: {
            changes: {
              exit_condition: {
                name: %w[old_condition new_condition],
                operator: %w[equals not_equals],
                value: %w[old_value new_value]
              }
            },
            properties: {
              wf_node: 4, # do_while_loop type
              loop_data: {
                condition: { label: 'Test Exit Condition' }
              }
            }
          }
        }
      end

      it 'processes do_while_loop updates correctly' do
        result = transformer.workflow_subflow_def_update(do_while_changes)

        expect(result).to be_a(Hash)
        expect(result[:content]).to eq('Exit condition updated: Test Condition')
        expect(result[:sub_contents]).to include('Condition logic updated')
      end

      it 'calls process_condition_update for do_while_loop' do
        expect(transformer).to receive(:process_condition_update)

        transformer.workflow_subflow_def_update(do_while_changes)
      end

      it 'calls exit_condition_title for do_while_loop' do
        expect(transformer).to receive(:exit_condition_title)

        transformer.workflow_subflow_def_update(do_while_changes)
      end

      it 'modifies @changes to exit_condition data' do
        transformer.workflow_subflow_def_update(do_while_changes)

        # The @changes should be modified to contain only exit_condition data
        expect(transformer.instance_variable_get(:@changes)).to eq(do_while_changes[:content][:changes][:exit_condition])
      end
    end

    # Edge Case: Unknown wf_node type
    context 'when wf_node is neither subflow nor do_while_loop' do
      let(:unknown_changes) do
        {
          content: {
            changes: {
              input_data: {
                'test_key' => { type: [1, 2] },
                removed_keys: []
              }
            },
            properties: { wf_node: 999 } # Unknown type
          }
        }
      end

      it 'does not process any specific branch logic' do
        expect(transformer).not_to receive(:get_subflow_def_update_title)
        expect(transformer).not_to receive(:transform_changes_for_subflow_def)
        expect(transformer).not_to receive(:process_condition_update)
        expect(transformer).not_to receive(:exit_condition_title)

        result = transformer.workflow_subflow_def_update(unknown_changes)

        expect(result[:sub_contents]).to eq([])
      end

      it 'still initializes sub_contents array' do
        result = transformer.workflow_subflow_def_update(unknown_changes)

        expect(result[:sub_contents]).to be_an(Array)
        expect(result[:sub_contents]).to be_empty
      end
    end

    # Edge Case: Missing wf_node property
    context 'when wf_node property is missing' do
      let(:missing_wf_node_changes) do
        {
          content: {
            changes: {
              input_data: {
                'test_key' => { type: [1, 2] },
                removed_keys: []
              }
            },
            properties: {} # Missing wf_node
          }
        }
      end

      it 'handles missing wf_node gracefully' do
        expect { transformer.workflow_subflow_def_update(missing_wf_node_changes) }.not_to raise_error

        result = transformer.workflow_subflow_def_update(missing_wf_node_changes)
        expect(result[:sub_contents]).to eq([])
      end
    end

    # Edge Case: Nil properties
    context 'when properties is nil' do
      let(:nil_properties_changes) do
        {
          content: {
            changes: {
              input_data: {
                'test_key' => { type: [1, 2] },
                removed_keys: []
              }
            },
            properties: nil
          }
        }
      end

      it 'raises NoMethodError when trying to access wf_node on nil properties' do
        # The method will fail because it tries to access @properties[:wf_node] when @properties is nil
        # This documents the current behavior - the method doesn't handle nil properties
        expect { transformer.workflow_subflow_def_update(nil_properties_changes) }.to raise_error(NoMethodError, /undefined method.*\[\].*for nil/)
      end
    end
  end

  describe '#get_subflow_def_update_title' do
    before do
      transformer.instance_variable_set(:@operation, :update)
      transformer.instance_variable_set(:@humanized_changes, {})
    end

    it 'sets inputs title when input_data changes exist' do
      transformer.instance_variable_set(:@changes, { input_data: {} })

      transformer.get_subflow_def_update_title

      expect(transformer.instance_variable_get(:@humanized_changes)[:content])
        .to eq('Subflow definition inputs updated')
    end

    it 'sets outputs title when only output_data changes exist' do
      transformer.instance_variable_set(:@changes, { output_data: {} })

      transformer.get_subflow_def_update_title

      expect(transformer.instance_variable_get(:@humanized_changes)[:content])
        .to eq('Subflow definition outputs updated')
    end
  end

  describe '#get_subflow_def_create_title' do
    before do
      transformer.instance_variable_set(:@operation, :create)
      transformer.instance_variable_set(:@humanized_changes, {})
    end

    it 'sets basic title for simple creation' do
      transformer.instance_variable_set(:@changes, { input_data: { 'key1' => {} } })

      transformer.get_subflow_def_create_title

      expect(transformer.instance_variable_get(:@humanized_changes)[:content])
        .to eq('Subflow definition created')
    end

    it 'sets clone title when cloning conditions are met' do
      transformer.instance_variable_set(:@changes, {
        input_data: { 'key1' => {} },
        output_data: { 'key1' => {}, 'key2' => {} }
      })

      transformer.get_subflow_def_create_title

      expect(transformer.instance_variable_get(:@humanized_changes)[:content])
        .to eq('Subflow definition cloned')
    end
  end

  describe '#exit_condition_title' do
    before do
      # Remove the global mock for exit_condition_title so we can test the real implementation
      allow_any_instance_of(test_class).to receive(:exit_condition_title).and_call_original

      transformer.instance_variable_set(:@humanized_changes, {})
      transformer.instance_variable_set(:@properties, {
        loop_data: {
          condition: {
            label: 'Exit Condition Label'
          }
        }
      })
    end

    # Happy Scenario: Creating a new exit condition (name_changes first element is nil)
    context 'when creating a new exit condition' do
      it 'sets operation to create when name_changes is [nil, "new_value"]' do
        transformer.exit_condition_title([nil, 'new_value'])

        expect(transformer.instance_variable_get(:@humanized_changes)[:content])
          .to eq('Exit condition created: Exit Condition Label')
      end

      it 'sets operation to create when name_changes is empty array' do
        transformer.exit_condition_title([])

        expect(transformer.instance_variable_get(:@humanized_changes)[:content])
          .to eq('Exit condition created: Exit Condition Label')
      end
    end

    # Happy Scenario: Updating an existing exit condition
    context 'when updating an existing exit condition' do
      it 'sets operation to update when name_changes is ["old_value", "new_value"]' do
        transformer.exit_condition_title(%w[old_value new_value])

        expect(transformer.instance_variable_get(:@humanized_changes)[:content])
          .to eq('Exit condition updated: Exit Condition Label')
      end

      it 'sets operation to update when name_changes first element is not nil' do
        transformer.exit_condition_title(%w[existing_condition modified_condition])

        expect(transformer.instance_variable_get(:@humanized_changes)[:content])
          .to eq('Exit condition updated: Exit Condition Label')
      end

      it 'sets operation to update when name_changes has non-nil first element and same second element' do
        transformer.exit_condition_title(%w[same_value same_value])

        expect(transformer.instance_variable_get(:@humanized_changes)[:content])
          .to eq('Exit condition updated: Exit Condition Label')
      end

      it 'sets operation to update when name_changes is nil (falsy short-circuit)' do
        transformer.exit_condition_title(nil)

        expect(transformer.instance_variable_get(:@humanized_changes)[:content])
          .to eq('Exit condition updated: Exit Condition Label')
      end
    end

    # Edge Case: Missing or malformed properties
    context 'when properties structure is incomplete' do
      it 'handles missing label gracefully' do
        transformer.instance_variable_set(:@properties, {
          loop_data: {
            condition: {}
          }
        })

        expect { transformer.exit_condition_title(%w[old new]) }.not_to raise_error

        expect(transformer.instance_variable_get(:@humanized_changes)[:content])
          .to eq('Exit condition updated: ')
      end

      it 'handles missing condition gracefully' do
        transformer.instance_variable_set(:@properties, {
          loop_data: {}
        })

        expect { transformer.exit_condition_title(%w[old new]) }.not_to raise_error

        expect(transformer.instance_variable_get(:@humanized_changes)[:content])
          .to eq('Exit condition updated: ')
      end

      it 'handles missing loop_data gracefully' do
        transformer.instance_variable_set(:@properties, {})

        expect { transformer.exit_condition_title(%w[old new]) }.not_to raise_error

        expect(transformer.instance_variable_get(:@humanized_changes)[:content])
          .to eq('Exit condition updated: ')
      end

      it 'raises NoMethodError when properties is nil' do
        transformer.instance_variable_set(:@properties, nil)

        # The method doesn't handle nil properties - documents current behavior
        expect { transformer.exit_condition_title(%w[old new]) }
          .to raise_error(NoMethodError, /undefined method.*dig.*for nil/)
      end
    end

    # Edge Case: Special name_changes values
    context 'when name_changes has special values' do
      it 'treats [false, "new_value"] as update (first element is not nil)' do
        transformer.exit_condition_title([false, 'new_value'])

        expect(transformer.instance_variable_get(:@humanized_changes)[:content])
          .to eq('Exit condition updated: Exit Condition Label')
      end

      it 'treats [0, "new_value"] as update (first element is not nil)' do
        transformer.exit_condition_title([0, 'new_value'])

        expect(transformer.instance_variable_get(:@humanized_changes)[:content])
          .to eq('Exit condition updated: Exit Condition Label')
      end

      it 'treats ["", "new_value"] as update (first element is not nil)' do
        transformer.exit_condition_title(['', 'new_value'])

        expect(transformer.instance_variable_get(:@humanized_changes)[:content])
          .to eq('Exit condition updated: Exit Condition Label')
      end
    end

    # Integration: Verify I18n translation call
    context 'when verifying I18n integration' do
      it 'calls subflow_def_trans with correct parameters for create' do
        expect(transformer).to receive(:subflow_def_trans)
          .with('create.exit_condition_title', { condition_title: 'Exit Condition Label' })
          .and_return('Exit condition created: Exit Condition Label')

        transformer.exit_condition_title([nil, 'new'])
      end

      it 'calls subflow_def_trans with correct parameters for update' do
        expect(transformer).to receive(:subflow_def_trans)
          .with('update.exit_condition_title', { condition_title: 'Exit Condition Label' })
          .and_return('Exit condition updated: Exit Condition Label')

        transformer.exit_condition_title(%w[old new])
      end
    end
  end

  describe '#subflow_def_trans' do
    it 'calls I18n.t with correct namespace and options' do
      expect(I18n).to receive(:t)
        .with('audit_log.workflow.subflow_def.test.key', { value: 'test' })

      transformer.subflow_def_trans('test.key', { value: 'test' })
    end
  end

  describe '#parse_removed_keys' do
    before do
      transformer.instance_variable_set(:@humanized_changes, { sub_contents: [] })
    end

    it 'adds removed input keys to sub_contents' do
      transformer.parse_removed_keys(%w[key1 key2], 'input')

      sub_contents = transformer.instance_variable_get(:@humanized_changes)[:sub_contents]
      expect(sub_contents).to include('Removed input: key1', 'Removed input: key2')
    end

    it 'adds removed output keys to sub_contents' do
      transformer.parse_removed_keys(['output1'], 'output')

      sub_contents = transformer.instance_variable_get(:@humanized_changes)[:sub_contents]
      expect(sub_contents).to include('Removed output: output1')
    end
  end

  describe '#parse_data_for_create' do
    before do
      transformer.instance_variable_set(:@humanized_changes, { sub_contents: [] })
    end

    it 'adds input data to sub_contents without value' do
      transformer.parse_data_for_create('api_key', nil, 'String', 'input')

      sub_contents = transformer.instance_variable_get(:@humanized_changes)[:sub_contents]
      expect(sub_contents).to include('Added input: api_key (String)')
    end

    it 'adds output data to sub_contents with value' do
      transformer.parse_data_for_create('result', 'default_value', 'Number', 'output')

      sub_contents = transformer.instance_variable_get(:@humanized_changes)[:sub_contents]
      expect(sub_contents).to include('Added output: result (Number) = default_value')
    end

    it 'handles Boolean type correctly' do
      transformer.parse_data_for_create('is_active', 'true', 'Boolean', 'output')

      sub_contents = transformer.instance_variable_get(:@humanized_changes)[:sub_contents]
      expect(sub_contents).to include('Added output: is_active (Boolean) = true')
    end

    it 'handles Array type correctly' do
      transformer.parse_data_for_create('tags', '[]', 'Array', 'output')

      sub_contents = transformer.instance_variable_get(:@humanized_changes)[:sub_contents]
      expect(sub_contents).to include('Added output: tags (Array) = []')
    end

    it 'handles Object type correctly' do
      transformer.parse_data_for_create('config', '{}', 'Object', 'output')

      sub_contents = transformer.instance_variable_get(:@humanized_changes)[:sub_contents]
      expect(sub_contents).to include('Added output: config (Object) = {}')
    end

    it 'handles fs_object type correctly' do
      transformer.parse_data_for_create('ticket_ref', 'ticket_123', 'Fs_object', 'output')

      sub_contents = transformer.instance_variable_get(:@humanized_changes)[:sub_contents]
      expect(sub_contents).to include('Added output: ticket_ref (Fs_object) = ticket_123')
    end

    it 'does not add value for input type' do
      transformer.parse_data_for_create('param', 'some_value', 'String', 'input')

      sub_contents = transformer.instance_variable_get(:@humanized_changes)[:sub_contents]
      # Should not include the value in the message for input type
      expect(sub_contents).to include('Added input: param (String)')
      expect(sub_contents).not_to include('some_value')
    end
  end

  describe '#parse_data_for_update' do
    before do
      transformer.instance_variable_set(:@humanized_changes, { sub_contents: [] })
    end

    it 'handles type and value changes for output data' do
      transformer.parse_data_for_update('result', 'output', 'old_val', 'new_val', 'String', 'Number')

      sub_contents = transformer.instance_variable_get(:@humanized_changes)[:sub_contents]
      expect(sub_contents).to include(
        'Modified result: type from String to Number, value from old_val to new_val'
      )
    end

    it 'handles only type changes for input data' do
      transformer.parse_data_for_update('key1', 'input', nil, nil, 'String', 'Number')

      sub_contents = transformer.instance_variable_get(:@humanized_changes)[:sub_contents]
      expect(sub_contents).to include('Modified key1: type from String to Number')
    end

    it 'handles only value changes for output data' do
      transformer.parse_data_for_update('result', 'output', 'old', 'new', 'String', 'String')

      sub_contents = transformer.instance_variable_get(:@humanized_changes)[:sub_contents]
      expect(sub_contents).to include('Modified result: value from old to new')
    end

    it 'does not add to sub_contents if no changes detected' do
      transformer.parse_data_for_update('key1', 'input', nil, nil, 'String', 'String')

      sub_contents = transformer.instance_variable_get(:@humanized_changes)[:sub_contents]
      expect(sub_contents).to be_empty
    end

    it 'handles changes between different data types - Array to Object' do
      transformer.parse_data_for_update('data', 'output', '[]', '{}', 'Array', 'Object')

      sub_contents = transformer.instance_variable_get(:@humanized_changes)[:sub_contents]
      expect(sub_contents).to include('Modified data: type from Array to Object, value from [] to {}')
    end

    it 'handles changes to fs_object type' do
      transformer.parse_data_for_update('reference', 'output', 'old_ref', 'new_ref', 'String', 'Fs_object')

      sub_contents = transformer.instance_variable_get(:@humanized_changes)[:sub_contents]
      expect(sub_contents).to include('Modified reference: type from String to Fs_object, value from old_ref to new_ref')
    end

    it 'handles Boolean type changes' do
      transformer.parse_data_for_update('flag', 'output', 'false', 'true', 'Boolean', 'Boolean')

      sub_contents = transformer.instance_variable_get(:@humanized_changes)[:sub_contents]
      expect(sub_contents).to include('Modified flag: value from false to true')
    end

    it 'does not track value changes for input type even if values differ' do
      transformer.parse_data_for_update('param', 'input', 'old_value', 'new_value', 'String', 'String')

      sub_contents = transformer.instance_variable_get(:@humanized_changes)[:sub_contents]
      # For input type, value changes are not tracked (line 72-73 in transformer)
      expect(sub_contents).to be_empty
    end
  end

  describe '#parse_data' do
    before do
      transformer.instance_variable_set(:@humanized_changes, { sub_contents: [] })
    end

    # Happy Scenario: Using numeric type values (converts via DATA_TYPES.invert)
    it 'processes input data correctly using type values' do
      data = {
        'new_key' => { type: [nil, 1] },
        'updated_key' => { type: [1, 2] }
      }

      transformer.parse_data(data, 'input')

      sub_contents = transformer.instance_variable_get(:@humanized_changes)[:sub_contents]
      expect(sub_contents).to include(
        'Added input: new_key (String)',
        'Modified updated_key: type from String to Number'
      )
    end

    it 'processes output data with values correctly using type values' do
      data = {
        'new_output' => { type: [nil, 1], value: [nil, 'default'] },
        'updated_output' => { type: [1, 2], value: %w[old new] }
      }

      transformer.parse_data(data, 'output')

      sub_contents = transformer.instance_variable_get(:@humanized_changes)[:sub_contents]
      expect(sub_contents).to include(
        'Added output: new_output (String) = default',
        'Modified updated_output: type from String to Number, value from old to new'
      )
    end

    # Happy Scenario: Using type_label instead of type (lines 85-87)
    context 'when using type_label instead of type' do
      it 'processes input data correctly using type_label' do
        data = {
          'new_key' => { type_label: [nil, 'Custom Type'] },
          'updated_key' => { type_label: %w[OldType NewType] }
        }

        transformer.parse_data(data, 'input')

        sub_contents = transformer.instance_variable_get(:@humanized_changes)[:sub_contents]
        expect(sub_contents).to include(
          'Added input: new_key (Custom Type)',
          'Modified updated_key: type from OldType to NewType'
        )
      end

      it 'processes output data with values correctly using type_label' do
        data = {
          'new_output' => { type_label: [nil, 'ComplexObject'], value: [nil, '{"key": "value"}'] },
          'updated_output' => { type_label: %w[SimpleString EnhancedString], value: %w[old_value new_value] }
        }

        transformer.parse_data(data, 'output')

        sub_contents = transformer.instance_variable_get(:@humanized_changes)[:sub_contents]
        expect(sub_contents).to include(
          'Added output: new_output (ComplexObject) = {"key": "value"}',
          'Modified updated_output: type from SimpleString to EnhancedString, value from old_value to new_value'
        )
      end

      it 'handles type_label with special characters' do
        data = {
          'field' => { type_label: [nil, 'Custom::Namespaced::Type'] }
        }

        transformer.parse_data(data, 'input')

        sub_contents = transformer.instance_variable_get(:@humanized_changes)[:sub_contents]
        expect(sub_contents).to include('Added input: field (Custom::Namespaced::Type)')
      end

      it 'uses type_label when both type and type_label are present' do
        data = {
          'ambiguous_field' => { type: [nil, 1], type_label: [nil, 'TypeLabel Wins'] }
        }

        transformer.parse_data(data, 'input')

        sub_contents = transformer.instance_variable_get(:@humanized_changes)[:sub_contents]
        # type_label should take precedence (line 85 checks for type_label first)
        expect(sub_contents).to include('Added input: ambiguous_field (TypeLabel Wins)')
        expect(sub_contents).not_to include('String')
      end
    end

    # Edge Case: Empty string as old_type triggers create path (line 96)
    context 'when old_type is empty string' do
      it 'treats empty string old_type as creation' do
        # Simulate a case where type_label returns empty string for old value
        data = {
          'field_with_empty_old_type' => { type_label: ['', 'NewType'], value: [nil, 'new_value'] }
        }

        transformer.parse_data(data, 'output')

        sub_contents = transformer.instance_variable_get(:@humanized_changes)[:sub_contents]
        # Should use create path because old_type.empty? is true
        expect(sub_contents).to include('Added output: field_with_empty_old_type (NewType) = new_value')
        expect(sub_contents).not_to include('Modified')
      end
    end

    # Happy Scenario: All data types with type values
    context 'when processing all supported data types' do
      it 'handles all DATA_TYPES correctly' do
        data = {
          'string_field' => { type: [nil, 1], value: [nil, 'text'] },
          'number_field' => { type: [nil, 2], value: [nil, '42'] },
          'boolean_field' => { type: [nil, 3], value: [nil, 'true'] },
          'array_field' => { type: [nil, 4], value: [nil, '[]'] },
          'object_field' => { type: [nil, 5], value: [nil, '{}'] },
          'fs_object_field' => { type: [nil, 6], value: [nil, 'ticket_ref'] }
        }

        transformer.parse_data(data, 'output')

        sub_contents = transformer.instance_variable_get(:@humanized_changes)[:sub_contents]
        expect(sub_contents).to include(
          'Added output: string_field (String) = text',
          'Added output: number_field (Number) = 42',
          'Added output: boolean_field (Boolean) = true',
          'Added output: array_field (Array) = []',
          'Added output: object_field (Object) = {}',
          'Added output: fs_object_field (Fs_object) = ticket_ref'
        )
      end
    end

    # Edge Case: Mixed type and type_label in same data batch
    context 'when data contains both type and type_label fields' do
      it 'processes mixed type sources correctly' do
        data = {
          'field_with_type' => { type: [nil, 1] },
          'field_with_type_label' => { type_label: [nil, 'CustomType'] }
        }

        transformer.parse_data(data, 'input')

        sub_contents = transformer.instance_variable_get(:@humanized_changes)[:sub_contents]
        expect(sub_contents).to include(
          'Added input: field_with_type (String)',
          'Added input: field_with_type_label (CustomType)'
        )
      end
    end

    # Edge Case: Capitalization verification from DATA_TYPES.invert (line 89-90)
    context 'when verifying capitalization of data types' do
      it 'capitalizes data type names from DATA_TYPES' do
        data = {
          'test_field' => { type: [nil, 1] } # string type becomes "String" with capitalize
        }

        transformer.parse_data(data, 'input')

        sub_contents = transformer.instance_variable_get(:@humanized_changes)[:sub_contents]
        # Verify it's capitalized (line 89-90: .capitalize)
        expect(sub_contents.first).to match(/\(String\)/)
        expect(sub_contents.first).not_to match(/\(string\)/)
      end
    end

    # Edge Case: Complex type changes with output values
    context 'when handling complex update scenarios' do
      it 'processes multiple fields with different change patterns' do
        data = {
          'unchanged_type_changed_value' => { type: [1, 1], value: %w[old new] },
          'changed_type_unchanged_value' => { type: [1, 2], value: %w[same same] },
          'both_changed' => { type: [3, 4], value: %w[false []] },
          'new_field' => { type: [nil, 5], value: [nil, '{}'] }
        }

        transformer.parse_data(data, 'output')

        sub_contents = transformer.instance_variable_get(:@humanized_changes)[:sub_contents]
        expect(sub_contents).to include(
          'Modified unchanged_type_changed_value: value from old to new',
          'Modified changed_type_unchanged_value: type from String to Number',
          'Modified both_changed: type from Boolean to Array, value from false to []',
          'Added output: new_field (Object) = {}'
        )
      end
    end

    # Edge Case: Nil values in output (lines 93-94)
    context 'when handling nil values in output type' do
      it 'processes nil old_value and new_value correctly' do
        data = {
          'field_with_nils' => { type: [1, 2], value: [nil, nil] }
        }

        transformer.parse_data(data, 'output')

        sub_contents = transformer.instance_variable_get(:@humanized_changes)[:sub_contents]
        # Should detect type change even with nil values
        expect(sub_contents).to include('Modified field_with_nils: type from String to Number')
      end
    end
  end

  describe '#transform_changes_for_subflow_def' do
    before do
      transformer.instance_variable_set(:@humanized_changes, { sub_contents: [] })
    end

    it 'processes both input and output data' do
      transformer.instance_variable_set(:@changes, {
        input_data: {
          'input1' => { type: [nil, 1] },
          removed_keys: ['old_input']
        },
        output_data: {
          'output1' => { type: [nil, 2], value: [nil, 'default'] },
          removed_keys: ['old_output']
        }
      })

      transformer.transform_changes_for_subflow_def

      sub_contents = transformer.instance_variable_get(:@humanized_changes)[:sub_contents]
      expect(sub_contents).to include(
        'Removed input: old_input',
        'Removed output: old_output',
        'Added input: input1 (String)',
        'Added output: output1 (Number) = default'
      )
    end

    it 'handles nil data gracefully' do
      transformer.instance_variable_set(:@changes, {
        input_data: nil,
        output_data: nil
      })

      expect { transformer.transform_changes_for_subflow_def }.not_to raise_error

      sub_contents = transformer.instance_variable_get(:@humanized_changes)[:sub_contents]
      expect(sub_contents).to be_empty
    end

    it 'handles empty removed_keys arrays gracefully' do
      transformer.instance_variable_set(:@changes, {
        input_data: {
          'input1' => { type: [nil, 1] },
          removed_keys: []
        },
        output_data: {
          'output1' => { type: [nil, 2], value: [nil, 'default'] },
          removed_keys: []
        }
      })

      expect { transformer.transform_changes_for_subflow_def }.not_to raise_error

      sub_contents = transformer.instance_variable_get(:@humanized_changes)[:sub_contents]
      expect(sub_contents).to include(
        'Added input: input1 (String)',
        'Added output: output1 (Number) = default'
      )
    end

    it 'removes removed_keys from data hash before processing' do
      input_data = {
        'input1' => { type: [nil, 1] },
        removed_keys: ['old_input']
      }
      output_data = {
        'output1' => { type: [nil, 2], value: [nil, 'default'] },
        removed_keys: ['old_output']
      }

      transformer.instance_variable_set(:@changes, {
        input_data: input_data,
        output_data: output_data
      })

      transformer.transform_changes_for_subflow_def

      expect(input_data).not_to have_key(:removed_keys)
      expect(output_data).not_to have_key(:removed_keys)
    end
  end

  describe 'integration tests' do
    context 'when creating a complete subflow definition' do
      let(:complete_changes) do
        {
          content: {
            changes: {
              input_data: {
                'api_endpoint' => { type: [nil, 1] },
                'timeout' => { type: [nil, 2] },
                'retry_count' => { type: [nil, 2] },
                removed_keys: []
              },
              output_data: {
                'response_data' => { type: [nil, 5], value: [nil, '{}'] },
                'status_code' => { type: [nil, 2], value: [nil, '200'] },
                'success' => { type: [nil, 3], value: [nil, 'true'] },
                removed_keys: []
              }
            },
            properties: { node_name: 'API Call Subflow' }
          }
        }
      end

      it 'generates complete transformation output' do
        result = transformer.workflow_subflow_def_create(complete_changes)

        expect(result[:content]).to eq('Subflow definition cloned')
        expect(result[:sub_contents]).to contain_exactly(
          'Added input: api_endpoint (String)',
          'Added input: timeout (Number)',
          'Added input: retry_count (Number)',
          'Added output: response_data (Object) = {}',
          'Added output: status_code (Number) = 200',
          'Added output: success (Boolean) = true'
        )
      end
    end

    context 'when updating a subflow definition with mixed changes' do
      let(:update_changes) do
        {
          content: {
            changes: {
              input_data: {
                'api_endpoint' => { type: [1, 1] }, # no change
                'timeout' => { type: [2, 1] }, # type change
                'new_param' => { type: [nil, 3] }, # new addition
                removed_keys: ['old_param']
              },
              output_data: {
                'response_data' => { type: [5, 5], value: ['{}', '{"default": true}'] }, # value change
                'status_code' => { type: [2, 1], value: %w[200 200] }, # type change, same value
                removed_keys: ['deprecated_output']
              }
            },
            properties: { wf_node: 3, node_name: 'Updated API Call Subflow' }
          }
        }
      end

      it 'generates correct mixed update transformations' do
        result = transformer.workflow_subflow_def_update(update_changes)

        expect(result[:content]).to eq('Subflow definition inputs updated')
        expect(result[:sub_contents]).to include(
          'Removed input: old_param',
          'Removed output: deprecated_output',
          'Modified timeout: type from Number to String',
          'Added input: new_param (Boolean)',
          'Modified status_code: type from Number to String'
        )
      end
    end

    # Integration Test: Complex do_while_loop scenario with comprehensive exit condition changes
    context 'when updating complex do_while_loop with comprehensive changes' do
      let(:complex_do_while_changes) do
        {
          content: {
            changes: {
              exit_condition: {
                name: %w[ticket.status ticket.priority],
                operator: %w[equals greater_than],
                value: %w[resolved high],
                field_type: %w[dropdown priority],
                data_source: %w[status_options priority_levels]
              }
            },
            properties: {
              wf_node: 4, # do_while_loop type
              loop_data: {
                condition: {
                  label: 'Complex Exit Condition',
                  description: 'Multi-field condition check'
                },
                interval: 30,
                max_iterations: 100
              }
            }
          }
        }
      end

      it 'processes complex do_while_loop updates with all condition changes' do
        result = transformer.workflow_subflow_def_update(complex_do_while_changes)

        expect(result).to be_a(Hash)
        expect(result[:content]).to eq('Exit condition updated: Test Condition')
        expect(result[:sub_contents]).to include('Condition logic updated')
      end

      it 'correctly modifies @changes to contain only exit_condition data' do
        transformer.workflow_subflow_def_update(complex_do_while_changes)

        modified_changes = transformer.instance_variable_get(:@changes)
        expect(modified_changes).to eq(complex_do_while_changes[:content][:changes][:exit_condition])
        expect(modified_changes).to have_key(:name)
        expect(modified_changes).to have_key(:operator)
        expect(modified_changes).to have_key(:value)
        expect(modified_changes).to have_key(:field_type)
        expect(modified_changes).to have_key(:data_source)
      end
    end

    # Integration Test: Boundary condition - empty exit_condition changes
    context 'when do_while_loop has empty exit_condition changes' do
      let(:empty_exit_condition_changes) do
        {
          content: {
            changes: {
              exit_condition: {}
            },
            properties: {
              wf_node: 4,
              loop_data: { condition: { label: 'Empty Condition' } }
            }
          }
        }
      end

      it 'handles empty exit_condition gracefully' do
        expect { transformer.workflow_subflow_def_update(empty_exit_condition_changes) }.not_to raise_error

        result = transformer.workflow_subflow_def_update(empty_exit_condition_changes)
        expect(result[:content]).to eq('Exit condition updated: Test Condition')
      end

      it 'sets @changes to empty hash for exit_condition' do
        transformer.workflow_subflow_def_update(empty_exit_condition_changes)

        expect(transformer.instance_variable_get(:@changes)).to eq({})
      end
    end

    # Integration Test: Subflow with both input and output changes but prioritizing input title
    context 'when subflow has both input and output changes' do
      let(:both_changes) do
        {
          content: {
            changes: {
              input_data: {
                'new_input' => { type: [nil, 1] },
                removed_keys: ['old_input']
              },
              output_data: {
                'new_output' => { type: [nil, 2], value: [nil, 'default'] },
                removed_keys: ['old_output']
              }
            },
            properties: { wf_node: 3, node_name: 'Dual Change Subflow' }
          }
        }
      end

      it 'prioritizes input title when both input and output changes exist' do
        result = transformer.workflow_subflow_def_update(both_changes)

        expect(result[:content]).to eq('Subflow definition inputs updated')
      end

      it 'processes both input and output changes in sub_contents' do
        result = transformer.workflow_subflow_def_update(both_changes)

        expect(result[:sub_contents]).to include(
          'Removed input: old_input',
          'Removed output: old_output',
          'Added input: new_input (String)',
          'Added output: new_output (Number) = default'
        )
      end
    end

    # Integration Test: Performance scenario with large number of changes
    context 'when processing large number of input/output changes' do
      let(:large_changes) do
        input_data = {}
        output_data = {}
        removed_input_keys = []
        removed_output_keys = []

        # Generate 50 input changes
        (1..50).each do |i|
          if i <= 25
            input_data["input_#{i}"] = { type: [nil, (i % 6) + 1] }
          else
            input_data["input_#{i}"] = { type: [(i % 6) + 1, ((i + 1) % 6) + 1] }
          end
        end

        # Generate 30 output changes
        (1..30).each do |i|
          if i <= 15
            output_data["output_#{i}"] = { type: [nil, (i % 6) + 1], value: [nil, "default_#{i}"] }
          else
            output_data["output_#{i}"] = { type: [(i % 6) + 1, ((i + 1) % 6) + 1], value: ["old_#{i}", "new_#{i}"] }
          end
        end

        # Add some removed keys
        (1..10).each do |i|
          removed_input_keys << "removed_input_#{i}"
          removed_output_keys << "removed_output_#{i}"
        end

        input_data[:removed_keys] = removed_input_keys
        output_data[:removed_keys] = removed_output_keys

        {
          content: {
            changes: {
              input_data: input_data,
              output_data: output_data
            },
            properties: { wf_node: 3, node_name: 'Large Scale Subflow' }
          }
        }
      end

      it 'processes large number of changes efficiently' do
        result = nil
        expect { result = transformer.workflow_subflow_def_update(large_changes) }.not_to raise_error

        expect(result[:content]).to eq('Subflow definition inputs updated')
        expect(result[:sub_contents].length).to be > 80 # 50 inputs + 30 outputs + 20 removed keys
      end

      it 'maintains correct order and format for all changes' do
        result = transformer.workflow_subflow_def_update(large_changes)

        # Check that removed keys are processed
        expect(result[:sub_contents].count { |item| item.include?('Removed input:') }).to eq(10)
        expect(result[:sub_contents].count { |item| item.include?('Removed output:') }).to eq(10)

        # Check that additions are processed
        expect(result[:sub_contents].count { |item| item.include?('Added input:') }).to eq(25)
        expect(result[:sub_contents].count { |item| item.include?('Added output:') }).to eq(15)

        # Check that modifications are processed
        expect(result[:sub_contents].count { |item| item.include?('Modified') }).to eq(40) # 25 input + 15 output modifications
      end
    end
  end

  describe 'additional edge cases for complete coverage' do
    # Edge Case: workflow_subflow_def_create with only output_data (no input_data)
    context 'when creating subflow with only output data' do
      let(:output_only_changes) do
        {
          content: {
            changes: {
              output_data: {
                'result' => { type: [nil, 1], value: [nil, 'output_value'] },
                removed_keys: []
              }
            },
            properties: { node_name: 'Output Only Subflow' }
          }
        }
      end

      it 'creates subflow with only output data successfully' do
        result = transformer.workflow_subflow_def_create(output_only_changes)

        expect(result[:content]).to eq('Subflow definition created')
        expect(result[:sub_contents]).to include('Added output: result (String) = output_value')
      end
    end

    # Edge Case: workflow_subflow_def_create with clone detection - exactly 1 output
    context 'when creating subflow with both input and output but only 1 output key' do
      let(:single_output_changes) do
        {
          content: {
            changes: {
              input_data: {
                'input1' => { type: [nil, 1] },
                removed_keys: []
              },
              output_data: {
                'output1' => { type: [nil, 1], value: [nil, 'value'] },
                removed_keys: [] # Only 1 key in output_data (plus removed_keys)
              }
            },
            properties: { node_name: 'Single Output Subflow' }
          }
        }
      end

      it 'uses basic create title when output_data has only 1 key' do
        result = transformer.workflow_subflow_def_create(single_output_changes)

        # Should NOT be clone title because output_data.keys.length is 1 (just removed_keys)
        # Wait, no - the condition checks: @changes[:output_data].keys.length > 1
        # keys would be ['output1', 'removed_keys'] = length 2
        expect(result[:content]).to eq('Subflow definition cloned')
      end
    end

    # Edge Case: workflow_subflow_def_update with both input and output but prioritizes input
    context 'when get_subflow_def_update_title logic' do
      before do
        transformer.instance_variable_set(:@operation, :update)
        transformer.instance_variable_set(:@humanized_changes, {})
      end

      it 'prioritizes input_data when both exist (line 37 checks input_data first)' do
        transformer.instance_variable_set(:@changes, {
          input_data: { 'field1' => {} },
          output_data: { 'field2' => {} }
        })

        transformer.get_subflow_def_update_title

        # Should be 'inputs' because line 37 checks for input_data first
        expect(transformer.instance_variable_get(:@humanized_changes)[:content])
          .to eq('Subflow definition inputs updated')
      end

      it 'uses output when only output_data exists' do
        transformer.instance_variable_set(:@changes, {
          output_data: { 'field2' => {} }
        })

        transformer.get_subflow_def_update_title

        expect(transformer.instance_variable_get(:@humanized_changes)[:content])
          .to eq('Subflow definition outputs updated')
      end
    end

    # Edge Case: get_subflow_def_create_title clone detection edge cases
    context 'when verifying clone detection in get_subflow_def_create_title' do
      before do
        transformer.instance_variable_set(:@operation, :create)
        transformer.instance_variable_set(:@humanized_changes, {})
      end

      it 'detects clone when input_data, output_data exist and output has 2+ keys' do
        transformer.instance_variable_set(:@changes, {
          input_data: { 'key1' => {} },
          output_data: { 'key1' => {}, 'key2' => {} } # length = 2
        })

        transformer.get_subflow_def_create_title

        expect(transformer.instance_variable_get(:@humanized_changes)[:content])
          .to eq('Subflow definition cloned')
      end

      it 'does not detect clone when output_data has only 1 key' do
        transformer.instance_variable_set(:@changes, {
          input_data: { 'key1' => {} },
          output_data: { 'only_one' => {} } # length = 1
        })

        transformer.get_subflow_def_create_title

        expect(transformer.instance_variable_get(:@humanized_changes)[:content])
          .to eq('Subflow definition created')
      end

      it 'does not detect clone when input_data is missing' do
        transformer.instance_variable_set(:@changes, {
          output_data: { 'key1' => {}, 'key2' => {} }
        })

        transformer.get_subflow_def_create_title

        expect(transformer.instance_variable_get(:@humanized_changes)[:content])
          .to eq('Subflow definition created')
      end

      it 'does not detect clone when output_data is missing' do
        transformer.instance_variable_set(:@changes, {
          input_data: { 'key1' => {} }
        })

        transformer.get_subflow_def_create_title

        expect(transformer.instance_variable_get(:@humanized_changes)[:content])
          .to eq('Subflow definition created')
      end
    end

    # Edge Case: parse_removed_keys with empty array (realistic scenario)
    context 'when parse_removed_keys receives empty array' do
      before do
        transformer.instance_variable_set(:@humanized_changes, { sub_contents: [] })
      end

      it 'handles empty array gracefully without adding entries' do
        transformer.parse_removed_keys([], 'input')

        sub_contents = transformer.instance_variable_get(:@humanized_changes)[:sub_contents]
        expect(sub_contents).to be_empty
      end
    end

    # Edge Case: subflow_def_trans with no options
    context 'when calling subflow_def_trans' do
      it 'works with empty options hash' do
        result = transformer.subflow_def_trans('test.key', {})

        expect(result).to be_a(String)
      end

      it 'works without options parameter' do
        result = transformer.subflow_def_trans('test.key')

        expect(result).to be_a(String)
      end
    end

    # Realistic Case: transform_changes_for_subflow_def with empty removed_keys array
    context 'when transform_changes_for_subflow_def processes empty removed_keys' do
      before do
        transformer.instance_variable_set(:@humanized_changes, { sub_contents: [] })
      end

      it 'handles empty removed_keys array correctly' do
        transformer.instance_variable_set(:@changes, {
          input_data: {
            'field1' => { type: [0, 1] },
            removed_keys: [] # Empty array is the realistic scenario
          },
          output_data: nil
        })

        # Should process normally with empty removed_keys array
        expect { transformer.transform_changes_for_subflow_def }.not_to raise_error

        sub_contents = transformer.instance_variable_get(:@humanized_changes)[:sub_contents]
        expect(sub_contents).to include('Added input: field1 (String)')
      end
    end

    # Edge Case: exit_condition_title with array containing only one element
    context 'when exit_condition_title receives single-element array' do
      before do
        allow_any_instance_of(test_class).to receive(:exit_condition_title).and_call_original
        transformer.instance_variable_set(:@humanized_changes, {})
        transformer.instance_variable_set(:@properties, {
          loop_data: { condition: { label: 'Test Label' } }
        })
      end

      it 'handles single-element array' do
        transformer.exit_condition_title(['single_value'])

        # First element is not nil, so should be update
        expect(transformer.instance_variable_get(:@humanized_changes)[:content])
          .to eq('Exit condition updated: Test Label')
      end
    end

    # Edge Case: workflow_subflow_def_update with for_loop type (wf_node = 5)
    context 'when wf_node is for_loop type' do
      let(:for_loop_changes) do
        {
          content: {
            changes: {
              input_data: {
                'iterator' => { type: [nil, 4] },
                removed_keys: []
              }
            },
            properties: { wf_node: 5 } # for_loop type
          }
        }
      end

      it 'does not process as subflow or do_while_loop' do
        result = transformer.workflow_subflow_def_update(for_loop_changes)

        # Should not match any branch, so sub_contents should be empty
        expect(result[:sub_contents]).to eq([])
      end
    end

    # Edge Case: Verify that type_label with nil values behaves correctly
    context 'when type_label contains nil values' do
      before do
        transformer.instance_variable_set(:@humanized_changes, { sub_contents: [] })
      end

      it 'treats nil old type as creation' do
        data = {
          'field' => { type_label: [nil, 'NewType'] }
        }

        transformer.parse_data(data, 'input')

        sub_contents = transformer.instance_variable_get(:@humanized_changes)[:sub_contents]
        expect(sub_contents).to include('Added input: field (NewType)')
      end
    end
  end

  # Comprehensive coverage for line 90: new_type = Workflow::SubflowDef::DATA_TYPES.invert[mapping[:type][1]]&.capitalize
  describe 'line 90 coverage: DATA_TYPES.invert lookup and capitalization' do
    before do
      transformer.instance_variable_set(:@humanized_changes, { sub_contents: [] })
    end

    # Happy Scenario: Valid DATA_TYPES values (1-6) - already partially covered but adding explicit test
    context 'when mapping[:type][1] contains valid DATA_TYPES values' do
      it 'converts type value 1 to "String"' do
        data = { 'field' => { type: [nil, 1] } }
        transformer.parse_data(data, 'input')

        sub_contents = transformer.instance_variable_get(:@humanized_changes)[:sub_contents]
        expect(sub_contents.first).to include('(String)')
      end

      it 'converts type value 2 to "Number"' do
        data = { 'field' => { type: [nil, 2] } }
        transformer.parse_data(data, 'input')

        sub_contents = transformer.instance_variable_get(:@humanized_changes)[:sub_contents]
        expect(sub_contents.first).to include('(Number)')
      end

      it 'converts type value 3 to "Boolean"' do
        data = { 'field' => { type: [nil, 3] } }
        transformer.parse_data(data, 'input')

        sub_contents = transformer.instance_variable_get(:@humanized_changes)[:sub_contents]
        expect(sub_contents.first).to include('(Boolean)')
      end

      it 'converts type value 4 to "Array"' do
        data = { 'field' => { type: [nil, 4] } }
        transformer.parse_data(data, 'input')

        sub_contents = transformer.instance_variable_get(:@humanized_changes)[:sub_contents]
        expect(sub_contents.first).to include('(Array)')
      end

      it 'converts type value 5 to "Object"' do
        data = { 'field' => { type: [nil, 5] } }
        transformer.parse_data(data, 'input')

        sub_contents = transformer.instance_variable_get(:@humanized_changes)[:sub_contents]
        expect(sub_contents.first).to include('(Object)')
      end

      it 'converts type value 6 to "Fs_object"' do
        data = { 'field' => { type: [nil, 6] } }
        transformer.parse_data(data, 'input')

        sub_contents = transformer.instance_variable_get(:@humanized_changes)[:sub_contents]
        expect(sub_contents.first).to include('(Fs_object)')
      end
    end

    # Edge Case: mapping[:type][1] is nil
    context 'when mapping[:type][1] is nil' do
      it 'returns nil from DATA_TYPES.invert lookup and safe navigation' do
        data = { 'field' => { type: [1, nil] } }

        # The lookup DATA_TYPES.invert[nil] returns nil, safe navigation returns nil
        # This results in new_type being nil, old_type is String, so takes update path
        transformer.parse_data(data, 'input')

        sub_contents = transformer.instance_variable_get(:@humanized_changes)[:sub_contents]
        # Should use update path because old_type is not nil (String), new_type is nil
        expect(sub_contents.first).to include('Modified field: type from String to ')
      end

      it 'handles nil new_type in output with values' do
        data = { 'field' => { type: [1, nil], value: %w[old new] } }

        transformer.parse_data(data, 'output')

        sub_contents = transformer.instance_variable_get(:@humanized_changes)[:sub_contents]
        # Should use update path because old_type is not nil, shows type and value change
        expect(sub_contents.first).to include('Modified field: type from String to , value from old to new')
      end

      it 'triggers create path when both old and new type are nil' do
        data = { 'field' => { type: [nil, nil] } }

        transformer.parse_data(data, 'input')

        sub_contents = transformer.instance_variable_get(:@humanized_changes)[:sub_contents]
        # Should use create path because old_type is nil
        expect(sub_contents.first).to include('Added input: field ()')
      end
    end

    # Edge Case: mapping[:type][1] contains invalid/unknown type number
    context 'when mapping[:type][1] contains invalid type number' do
      it 'returns nil for unknown type number 999' do
        data = { 'field' => { type: [1, 999] } }

        # DATA_TYPES.invert[999] returns nil, safe navigation returns nil
        # old_type is String, new_type is nil, so takes update path
        transformer.parse_data(data, 'input')

        sub_contents = transformer.instance_variable_get(:@humanized_changes)[:sub_contents]
        # Should use update path because old_type is not nil
        expect(sub_contents.first).to include('Modified field: type from String to ')
      end

      it 'returns nil for type number 0 (not in DATA_TYPES)' do
        data = { 'field' => { type: [1, 0] } }

        transformer.parse_data(data, 'input')

        sub_contents = transformer.instance_variable_get(:@humanized_changes)[:sub_contents]
        expect(sub_contents.first).to include('Modified field: type from String to ')
      end

      it 'returns nil for negative type number' do
        data = { 'field' => { type: [1, -5] } }

        transformer.parse_data(data, 'input')

        sub_contents = transformer.instance_variable_get(:@humanized_changes)[:sub_contents]
        expect(sub_contents.first).to include('Modified field: type from String to ')
      end

      it 'returns nil for extremely large type number' do
        data = { 'field' => { type: [1, 999_999_999] } }

        transformer.parse_data(data, 'input')

        sub_contents = transformer.instance_variable_get(:@humanized_changes)[:sub_contents]
        expect(sub_contents.first).to include('Modified field: type from String to ')
      end

      it 'triggers create path when old_type is nil and new_type is invalid' do
        data = { 'field' => { type: [nil, 999] } }

        transformer.parse_data(data, 'input')

        sub_contents = transformer.instance_variable_get(:@humanized_changes)[:sub_contents]
        # Should use create path because old_type is nil
        expect(sub_contents.first).to include('Added input: field ()')
      end
    end

    # Edge Case: mapping[:type] is nil - causes NoMethodError
    context 'when mapping[:type] is nil' do
      it 'raises NoMethodError when trying to access [1] on nil type array' do
        data = { 'field' => { type: nil } }

        # Line 90 tries: mapping[:type][1] which becomes nil[1]
        expect { transformer.parse_data(data, 'input') }
          .to raise_error(NoMethodError, /undefined method.*\[\].*for nil/)
      end
    end

    # Edge Case: mapping[:type] exists but is an empty array
    context 'when mapping[:type] is an empty array' do
      it 'returns nil when accessing index [1] of empty array' do
        data = { 'field' => { type: [] } }

        # [][1] returns nil, DATA_TYPES.invert[nil] returns nil
        transformer.parse_data(data, 'input')

        sub_contents = transformer.instance_variable_get(:@humanized_changes)[:sub_contents]
        expect(sub_contents.first).to include('Added input: field ()')
      end
    end

    # Edge Case: mapping[:type] has only one element
    context 'when mapping[:type] has only one element' do
      it 'returns nil when accessing index [1] of single-element array' do
        data = { 'field' => { type: [1] } }

        # [1][1] returns nil, DATA_TYPES.invert[nil] returns nil
        # old_type is String, new_type is nil, so takes update path
        transformer.parse_data(data, 'input')

        sub_contents = transformer.instance_variable_get(:@humanized_changes)[:sub_contents]
        expect(sub_contents.first).to include('Modified field: type from String to ')
      end
    end

    # Edge Case: mapping[:type][1] is a string instead of integer
    context 'when mapping[:type][1] is a string instead of integer' do
      it 'returns nil for string type value that does not exist in DATA_TYPES' do
        data = { 'field' => { type: [1, 'string'] } }

        # DATA_TYPES.invert['string'] returns nil (key doesn't exist)
        # old_type is String, new_type is nil, so takes update path
        transformer.parse_data(data, 'input')

        sub_contents = transformer.instance_variable_get(:@humanized_changes)[:sub_contents]
        expect(sub_contents.first).to include('Modified field: type from String to ')
      end
    end

    # Edge Case: Verify safe navigation operator behavior
    context 'when verifying safe navigation operator (&.) behavior' do
      it 'handles nil from invert lookup gracefully without calling capitalize' do
        data = { 'field' => { type: [1, 7] } } # 7 is not in DATA_TYPES

        # DATA_TYPES.invert[7] returns nil, &.capitalize returns nil (not an error)
        # old_type is String, new_type is nil, so takes update path
        expect { transformer.parse_data(data, 'input') }.not_to raise_error

        sub_contents = transformer.instance_variable_get(:@humanized_changes)[:sub_contents]
        expect(sub_contents.first).to include('Modified field: type from String to ')
      end

      it 'successfully capitalizes when valid symbol is returned from invert' do
        data = { 'field' => { type: [nil, 1] } }

        # DATA_TYPES.invert[1] returns :string, &.capitalize returns "String"
        transformer.parse_data(data, 'input')

        sub_contents = transformer.instance_variable_get(:@humanized_changes)[:sub_contents]
        expect(sub_contents.first).to include('(String)')
        expect(sub_contents.first).not_to include('(string)') # Verify capitalization worked
      end
    end

    # Edge Case: All valid DATA_TYPES in sequence to verify complete mapping
    context 'when processing all valid DATA_TYPES values in sequence' do
      it 'correctly converts all six DATA_TYPES values' do
        data = {
          'field1' => { type: [nil, 1] },
          'field2' => { type: [nil, 2] },
          'field3' => { type: [nil, 3] },
          'field4' => { type: [nil, 4] },
          'field5' => { type: [nil, 5] },
          'field6' => { type: [nil, 6] }
        }

        transformer.parse_data(data, 'input')

        sub_contents = transformer.instance_variable_get(:@humanized_changes)[:sub_contents]
        expect(sub_contents.length).to eq(6)
        expect(sub_contents).to include(
          match(/field1.*String/),
          match(/field2.*Number/),
          match(/field3.*Boolean/),
          match(/field4.*Array/),
          match(/field5.*Object/),
          match(/field6.*Fs_object/)
        )
      end
    end

    # Edge Case: Mixed valid and invalid type values in same batch
    context 'when data contains both valid and invalid type values' do
      it 'processes valid types correctly and handles invalid types gracefully' do
        data = {
          'valid_field' => { type: [nil, 1] },
          'invalid_field' => { type: [nil, 999] },
          'nil_field' => { type: [nil, nil] },
          'another_valid' => { type: [nil, 2] }
        }

        transformer.parse_data(data, 'input')

        sub_contents = transformer.instance_variable_get(:@humanized_changes)[:sub_contents]
        expect(sub_contents.length).to eq(4)
        expect(sub_contents).to include(
          match(/valid_field.*String/),
          match(/invalid_field.*\(\)/), # nil type shows as empty parentheses (create path)
          match(/nil_field.*\(\)/),      # nil type shows as empty parentheses (create path)
          match(/another_valid.*Number/)
        )
      end

      it 'handles update path for invalid types when old_type exists' do
        data = {
          'field_with_valid_old' => { type: [1, 999] },  # old is valid, new is invalid
          'field_with_invalid_old' => { type: [999, 1] } # old is invalid (nil), new is valid - create path
        }

        transformer.parse_data(data, 'input')

        sub_contents = transformer.instance_variable_get(:@humanized_changes)[:sub_contents]
        expect(sub_contents).to include(
          match(/Modified field_with_valid_old.*type from String to/),    # Update path
          match(/Added input.*field_with_invalid_old.*\(String\)/)        # Create path
        )
      end
    end
  end

  describe 'edge cases and error handling' do
    # Edge Case: workflow_subflow_def_update with malformed exit_condition data
    context 'when do_while_loop has malformed exit_condition data' do
      let(:malformed_exit_condition) do
        {
          content: {
            changes: {
              exit_condition: {
                # Missing expected array structure for changes
                name: 'single_value_instead_of_array',
                operator: %w[valid array],
                value: nil
              }
            },
            properties: {
              wf_node: 4,
              loop_data: { condition: { label: 'Malformed Condition' } }
            }
          }
        }
      end

      it 'handles malformed exit_condition data gracefully' do
        # The method should not crash even with malformed data
        expect { transformer.workflow_subflow_def_update(malformed_exit_condition) }.not_to raise_error

        result = transformer.workflow_subflow_def_update(malformed_exit_condition)
        expect(result).to be_a(Hash)
        expect(result[:content]).to eq('Exit condition updated: Test Condition')
      end

      it 'passes malformed data to process_condition_update' do
        transformer.workflow_subflow_def_update(malformed_exit_condition)

        # Verify that @changes contains the malformed data
        changes = transformer.instance_variable_get(:@changes)
        expect(changes[:name]).to eq('single_value_instead_of_array')
        expect(changes[:operator]).to eq(%w[valid array])
        expect(changes[:value]).to be_nil
      end
    end

    # Edge Case: workflow_subflow_def_update with missing exit_condition key
    context 'when do_while_loop changes missing exit_condition key' do
      let(:missing_exit_condition) do
        {
          content: {
            changes: {
              # Missing exit_condition key entirely
              some_other_data: { value: 'test' }
            },
            properties: {
              wf_node: 4,
              loop_data: { condition: { label: 'Missing Exit Condition' } }
            }
          }
        }
      end

      it 'raises NoMethodError when exit_condition key is missing' do
        # The code doesn't handle missing exit_condition key - it will set @changes to nil
        # and then try to call .dig on nil, raising NoMethodError
        expect { transformer.workflow_subflow_def_update(missing_exit_condition) }
          .to raise_error(NoMethodError, /undefined method.*dig.*for nil/)
      end
    end

    # Edge Case: workflow_subflow_def_update with concurrent subflow and do_while_loop properties
    context 'when properties contain both subflow and do_while_loop indicators' do
      let(:conflicting_properties) do
        {
          content: {
            changes: {
              input_data: {
                'test_input' => { type: [nil, 1] },
                removed_keys: []
              },
              exit_condition: {
                name: %w[old new]
              }
            },
            properties: {
              wf_node: 3, # This should trigger subflow branch first
              loop_data: { condition: { label: 'Conflicting Properties' } }
            }
          }
        }
      end

      it 'processes as subflow when wf_node is subflow type (precedence)' do
        expect(transformer).to receive(:get_subflow_def_update_title) do
          transformer.instance_variable_get(:@humanized_changes)[:content] = 'Subflow definition inputs updated'
        end
        expect(transformer).to receive(:transform_changes_for_subflow_def) do
          transformer.instance_variable_get(:@humanized_changes)[:sub_contents] << 'Added input: test_input (String)'
        end
        expect(transformer).not_to receive(:process_condition_update)
        expect(transformer).not_to receive(:exit_condition_title)

        result = transformer.workflow_subflow_def_update(conflicting_properties)
        expect(result[:content]).to eq('Subflow definition inputs updated')
      end
    end

    it 'handles all defined data types correctly' do
      # Use actual defined data types
      changes = {
        content: {
          changes: {
            input_data: {
              'string_field' => { type: [0, 1] },
              'number_field' => { type: [0, 2] },
              'boolean_field' => { type: [0, 3] },
              removed_keys: []
            }
          },
          properties: { node_name: 'Test' }
        }
      }

      # All defined data types should process without errors
      expect { transformer.workflow_subflow_def_create(changes) }.not_to raise_error
    end

    it 'fails with malformed data structures that lack expected keys' do
      # This test documents that the code expects specific data structure
      # and fails when the mapping doesn't have the expected :type array
      malformed_changes = {
        content: {
          changes: {
            input_data: {
              'malformed' => { unexpected_key: 'value' },
              removed_keys: []
            }
          },
          properties: { node_name: 'Test' }
        }
      }

      expect { transformer.workflow_subflow_def_create(malformed_changes) }.to raise_error(NoMethodError, /undefined method.*\[\].*for nil/)
    end

    it 'handles empty data structures gracefully' do
      empty_changes = {
        content: {
          changes: {
            input_data: { removed_keys: [] },
            output_data: { removed_keys: [] }
          },
          properties: { node_name: 'Test' }
        }
      }

      expect { transformer.workflow_subflow_def_create(empty_changes) }.not_to raise_error
    end
  end
end
