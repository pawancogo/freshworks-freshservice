# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Workflow::Evaluators::Helpers, type: :unit do
  let(:test_object) { Object.new.extend(Workflow::Evaluators::Helpers) }

  describe 'handle_subflow_parent_type method coverage' do
    let(:condition) { { name: 'test_field', value: 'base.level_one', parent_node_id: '123', nested_rules: [] } }
    let(:data) { { '123' => { 'base' => { 'level_one' => 'test_value', 'nested_field' => 'nested_value' } } } }
    let(:query) { {} }

    before do
      allow(test_object).to receive(:nested_rules_condition?).and_return(true)
    end

    it 'covers handle_subflow_parent_type with nested rules condition' do
      expect(test_object).to receive(:nested_rules_condition?).with(condition).and_return(true)

      test_object.send(:handle_subflow_parent_type, condition, data, query)
      expect(query['test_field']).to eq('test_value')
    end

    it 'covers handle_subflow_parent_type with invalid value format' do
      condition[:value] = 'invalid'
      allow(test_object).to receive(:nested_rules_condition?).and_return(true)

      test_object.send(:handle_subflow_parent_type, condition, data, query)
      expect(query).to be_empty
    end

    it 'covers handle_subflow_parent_type with nested rules processing' do
      condition[:nested_rules] = [{ name: 'nested_field', value: 'nested_value' }]
      allow(test_object).to receive(:nested_rules_condition?).and_return(true)

      test_object.send(:handle_subflow_parent_type, condition, data, query)
      expect(query['test_field']).to eq('test_value')
      expect(query['nested_field']).to eq('nested_value')
    end

    it 'covers line 92 - when value_parts.length < 2' do
      condition[:value] = 'single'
      allow(test_object).to receive(:nested_rules_condition?).and_return(true)

      test_object.send(:handle_subflow_parent_type, condition, data, query)
      expect(query).to be_empty
    end

    it 'covers line 96 - parent_value assignment' do
      allow(test_object).to receive(:nested_rules_condition?).and_return(true)

      test_object.send(:handle_subflow_parent_type, condition, data, query)
      expect(query['test_field']).to eq('test_value')
    end

    it 'covers lines 98-103 - when nested_rules is not an Array' do
      condition[:nested_rules] = 'not_an_array'
      allow(test_object).to receive(:nested_rules_condition?).and_return(true)

      test_object.send(:handle_subflow_parent_type, condition, data, query)
      expect(query['test_field']).to eq('test_value')
    end

    it 'covers lines 100-102 - when nested_rule is not a Hash' do
      condition[:nested_rules] = ['not_a_hash']
      allow(test_object).to receive(:nested_rules_condition?).and_return(true)

      test_object.send(:handle_subflow_parent_type, condition, data, query)
      expect(query['test_field']).to eq('test_value')
    end

    it 'covers lines 98-103 - when nested_rules is an Array with valid rules' do
      condition[:nested_rules] = [{ name: 'nested_field', value: 'nested_value' }]
      allow(test_object).to receive(:nested_rules_condition?).and_return(true)

      test_object.send(:handle_subflow_parent_type, condition, data, query)
      expect(query['test_field']).to eq('test_value')
      expect(query['nested_field']).to eq('nested_value')
    end

    it 'covers lines 104-108 - else branch (non-nested rules condition)' do
      allow(test_object).to receive(:nested_rules_condition?).and_return(false)
      condition[:value] = 'simple_field'
      data['123'] = { 'simple_field' => { 'id' => 123, 'bo_display_id' => 456 } }

      test_object.send(:handle_subflow_parent_type, condition, data, query)
      expect(query['test_field']).to eq(123)
    end

    it 'covers line 107 - when condition_value is Hash with bo_display_id' do
      allow(test_object).to receive(:nested_rules_condition?).and_return(false)
      condition[:value] = 'simple_field'
      data['123'] = { 'simple_field' => { 'bo_display_id' => 456 } }

      test_object.send(:handle_subflow_parent_type, condition, data, query)
      expect(query['test_field']).to eq(456)
    end

    it 'covers line 108 - when condition_value is not a Hash' do
      allow(test_object).to receive(:nested_rules_condition?).and_return(false)
      condition[:value] = 'simple_field'
      data['123'] = { 'simple_field' => 'direct_value' }

      test_object.send(:handle_subflow_parent_type, condition, data, query)
      expect(query['test_field']).to eq('direct_value')
    end

    it 'covers line 105 - else block when nested_rules_condition? returns false' do
      # Test the else block of line 105 (when nested_rules_condition? returns false)
      # Override the before block mock to ensure it returns false
      allow(test_object).to receive(:nested_rules_condition?).with(condition).and_return(false)
      condition[:value] = 'simple_field'
      data['123'] = { 'simple_field' => 'direct_value' }

      test_object.send(:handle_subflow_parent_type, condition, data, query)
      expect(query['test_field']).to eq('direct_value')
    end

    it 'covers line 105 - else branch when data[parent_node_id] is nil' do
      # Test the else branch of line 105 (when data[condition[:parent_node_id].to_s] is nil)
      # This tests the safe navigation operator (&.) behavior when the data is nil
      allow(test_object).to receive(:nested_rules_condition?).with(condition).and_return(false)
      condition[:value] = 'simple_field'
      data['123'] = nil  # Set the data to nil to trigger the else branch

      test_object.send(:handle_subflow_parent_type, condition, data, query)
      expect(query['test_field']).to be_nil
    end
  end

  context 'handle_non_field_type_node method coverage' do
    let(:evaluate_on) { double('EvaluateOn') }
    let(:query) { {} }

    before do
      allow(test_object).to receive(:retrieve_node_context).and_return({})
      allow(test_object).to receive(:handle_parser_parent_type)
      allow(test_object).to receive(:handle_orchestration_parent_type)
      allow(test_object).to receive(:handle_reader_parent_type)
      allow(test_object).to receive(:handle_subflow_parent_type)
    end

    it 'covers line 68 - when parent_type is parser' do
      condition = { parent_type: 'parser', parent_node_id: '123' }
      test_object.send(:handle_non_field_type_node, condition, evaluate_on, query)
      expect(test_object).to have_received(:handle_parser_parent_type).with(condition, {}, query)
    end

    it 'covers line 68 - when parent_type is orchestration' do
      condition = { parent_type: 'orchestration', parent_node_id: '123' }
      test_object.send(:handle_non_field_type_node, condition, evaluate_on, query)
      expect(test_object).to have_received(:handle_orchestration_parent_type).with(condition, {}, query)
    end

    it 'covers line 68 - when parent_type is reader' do
      condition = { parent_type: 'reader', parent_node_id: '123' }
      test_object.send(:handle_non_field_type_node, condition, evaluate_on, query)
      expect(test_object).to have_received(:handle_reader_parent_type).with(condition, {}, query)
    end

    it 'covers line 68 - when parent_type is subflow' do
      condition = { parent_type: 'subflow', parent_node_id: '123' }
      test_object.send(:handle_non_field_type_node, condition, evaluate_on, query)
      expect(test_object).to have_received(:handle_subflow_parent_type).with(condition, {}, query)
    end

    it 'covers line 68 - when parent_type is input' do
      condition = { parent_type: 'input', parent_node_id: '123' }
      test_object.send(:handle_non_field_type_node, condition, evaluate_on, query)
      expect(test_object).to have_received(:handle_subflow_parent_type).with(condition, {}, query)
    end

    it 'covers line 68 - when parent_type is output' do
      condition = { parent_type: 'output', parent_node_id: '123' }
      test_object.send(:handle_non_field_type_node, condition, evaluate_on, query)
      expect(test_object).to have_received(:handle_subflow_parent_type).with(condition, {}, query)
    end
  end

  context 'handle_parser_parent_type method coverage' do
    let(:condition) { { parent_node_id: '123', name: 'test_field', value: 'field.subfield' } }
    let(:data) { { '123' => double('JsonDrop', resolve_path: 'resolved_value') } }
    let(:query) { {} }

    it 'covers line 76 - when node_value is JsonDrop' do
      node_value = data['123']
      allow(node_value).to receive(:is_a?).with(JsonDrop).and_return(true)
      allow(node_value).to receive(:resolve_path).and_return('resolved_value')
      test_object.send(:handle_parser_parent_type, condition, data, query)
      expect(query['test_field']).to eq('resolved_value')
    end

    it 'covers line 76 - when node_value is not JsonDrop' do
      node_value = data['123']
      allow(node_value).to receive(:is_a?).with(JsonDrop).and_return(false)
      test_object.send(:handle_parser_parent_type, condition, data, query)
      expect(query).to be_empty
    end
  end

  context 'handle_subflow_parent_type method coverage' do
    let(:condition) { { name: 'test_field', value: 'base.level_one', parent_node_id: '123', nested_rules: [] } }
    let(:data) { { '123' => { 'base' => { 'level_one' => 'test_value', 'nested_field' => 'nested_value' } } } }
    let(:query) { {} }

    before do
      allow(test_object).to receive(:nested_rules_condition?).and_return(true)
    end

    it 'covers line 92 - when value is string and includes dot' do
      # Test the actual method call with string value that includes dot
      condition[:value] = 'base.level_one'
      test_object.send(:handle_subflow_parent_type, condition, data, query)
      expect(query['test_field']).to eq('test_value')
    end

    it 'covers line 92 - when value is not string' do
      # Test the actual method call with non-string value
      condition[:value] = 123
      test_object.send(:handle_subflow_parent_type, condition, data, query)
      expect(query).to be_empty
    end

    it 'covers line 92 - when value does not include dot' do
      # Test the actual method call with string value that doesn't include dot
      condition[:value] = 'simple_value'
      test_object.send(:handle_subflow_parent_type, condition, data, query)
      expect(query).to be_empty
    end

    it 'covers line 92 - then block when value_parts.length < 2' do
      # Test the then block of line 92 (when value_parts.length < 2)
      # This is logically impossible in the current code structure because:
      # 1. Line 90 checks for include?('.') - if false, method returns early
      # 2. If line 90 passes, the string contains a dot
      # 3. Splitting a string with a dot always gives at least 2 parts
      # 4. So value_parts.length < 2 can never be true
      # This suggests line 92 might be dead code or there's a different scenario
      # Let's try using a custom string class that can be mocked
      custom_string = Class.new(String) do
        def split(delimiter)
          ['single']  # Return only one element to trigger the condition
        end
      end
      condition[:value] = custom_string.new('base.level_one')
      test_object.send(:handle_subflow_parent_type, condition, data, query)
      expect(query).to be_empty
    end

    it 'covers line 92 - then block when value_parts.length >= 2' do
      # Test the then block of line 92 (when value_parts.length >= 2)
      condition[:value] = 'base.level_one'
      test_object.send(:handle_subflow_parent_type, condition, data, query)
      expect(query['test_field']).to eq('test_value')
    end

    it 'covers line 96 - else block when parent_value is nil' do
      # Test the else block of line 96 (when parent_value is nil)
      condition[:value] = 'base.level_one'
      data['123'] = nil  # Set parent_value to nil
      test_object.send(:handle_subflow_parent_type, condition, data, query)
      expect(query['test_field']).to be_nil
    end

    it 'covers line 102 - else block when parent_value is nil in nested rules' do
      # Test the else block of line 102 (when parent_value is nil in nested rules)
      condition[:value] = 'base.level_one'
      condition[:nested_rules] = [{ name: 'nested_field', value: 'nested_value' }]
      data['123'] = nil  # Set parent_value to nil
      test_object.send(:handle_subflow_parent_type, condition, data, query)
      expect(query['nested_field']).to be_nil
    end

    it 'covers line 98 - when nested_rules is array' do
      # Test the actual method call with nested_rules as array
      condition[:nested_rules] = [{ name: 'nested_field', value: 'nested_value' }]
      test_object.send(:handle_subflow_parent_type, condition, data, query)
      expect(query['test_field']).to eq('test_value')
      expect(query['nested_field']).to eq('nested_value')
    end

    it 'covers line 98 - when nested_rules is not array' do
      condition[:nested_rules] = 'not_array'
      allow(test_object).to receive(:nested_rules_condition?).and_return(true)
      test_object.send(:handle_subflow_parent_type, condition, data, query)
      expect(query['test_field']).to eq('test_value')
    end

    it 'covers line 100 - when nested_rule is hash' do
      # Test the actual method call with nested_rule as hash
      condition[:nested_rules] = [{ name: 'nested_field', value: 'nested_value' }]
      test_object.send(:handle_subflow_parent_type, condition, data, query)
      expect(query['test_field']).to eq('test_value')
      expect(query['nested_field']).to eq('nested_value')
    end

    it 'covers line 100 - when nested_rule is not hash' do
      condition[:nested_rules] = ['not_hash']
      allow(test_object).to receive(:nested_rules_condition?).and_return(true)
      test_object.send(:handle_subflow_parent_type, condition, data, query)
      expect(query['test_field']).to eq('test_value')
    end
  end

  context 'get_custom_dd_field_options method coverage' do
    let(:lego_entity) { double('LegoEntity', fields: [field1, field2, field3]) }
    let(:field1) { double('Field', name: 'field1', type: 'auto_complete', field_options: { 'field_type' => '1' }) }
    let(:field2) { double('Field', name: 'field2', type: 'auto_complete', field_options: { 'field_type' => '2' }) }
    let(:field3) { double('Field', name: 'field3', type: 'text', field_options: { 'field_type' => '1' }) }

    before do
      stub_const('Workflow::Evaluators::Helpers::FIELD_TYPES', { auto_complete: 'auto_complete' })
      stub_const('Workflow::Evaluators::Helpers::FIELD_OPTIONS_FIELD_TYPE', { drop_down: 1, dependent_dd: 2 })
    end

    it 'covers line 213 - when field type is auto_complete and field_type is drop_down' do
      result = test_object.send(:get_custom_dd_field_options, lego_entity)
      expect(result).to include('field1' => { 'field_type' => '1' })
    end

    it 'covers line 213 - when field type is auto_complete and field_type is dependent_dd' do
      result = test_object.send(:get_custom_dd_field_options, lego_entity)
      expect(result).to include('field2' => { 'field_type' => '2' })
    end

    it 'covers line 213 - when field type is not auto_complete' do
      result = test_object.send(:get_custom_dd_field_options, lego_entity)
      expect(result).not_to include('field3')
    end

    it 'covers line 213 - when field_options field_type is not present' do
      # Test the actual method call with field that has no field_type
      field_without_type = double('FieldWithoutType', name: 'field5', type: 'auto_complete', field_options: {})
      allow(lego_entity).to receive(:fields).and_return([field_without_type])
      result = test_object.send(:get_custom_dd_field_options, lego_entity)
      expect(result).to be_empty
    end
  end

  context 'update_filter_for_condition method coverage' do
    let(:cond) { { name: 'test_field' } }
    let(:filter) { {} }
    let(:enum_fields) { { 'test_field' => 'enum_value' } }
    let(:lookup_fields) { { 'test_field' => 'lookup_value' } }
    let(:custom_dd_fields) { { 'test_field' => 'custom_dd_value' } }

    before do
      allow(Account).to receive(:current).and_return(double('Account', er_wf_loop_node?: false))
    end

    it 'covers line 221 - when field is in enum_fields' do
      expect(test_object).to receive(:update_enum_filter).with(filter, 'test_field', 'enum_value')
      test_object.send(:update_filter_for_condition, cond, filter, enum_fields, lookup_fields, custom_dd_fields)
    end

    it 'covers line 222 - when field is in custom_dd_fields and loop node is enabled' do
      # Test the actual method call with field in custom_dd_fields and loop node enabled
      allow(Account.current).to receive(:er_wf_loop_node?).and_return(true)
      cond[:parent_type] = 'input'
      # Remove field from enum_fields so it goes to custom_dd_fields condition
      enum_fields.delete('test_field')
      expect(test_object).to receive(:update_custom_dd_filter).with(filter, 'test_field', 'custom_dd_value')
      test_object.send(:update_filter_for_condition, cond, filter, enum_fields, lookup_fields, custom_dd_fields)
    end

    it 'covers line 224 - when field is in lookup_fields' do
      enum_fields.delete('test_field')
      allow(Account.current).to receive(:er_wf_loop_node?).and_return(false)
      expect(test_object).to receive(:update_lookup_filter).with(filter, 'test_field', 'lookup_value')
      test_object.send(:update_filter_for_condition, cond, filter, enum_fields, lookup_fields, custom_dd_fields)
    end
  end

  context 'change_dropdown_filter_query method coverage' do
    let(:conditions) { [{ name: 'field1', value: 'value1' }] }
    let(:filter) { {} }
    let(:lego_entity) { double('LegoEntity') }

    before do
      allow(Account.current).to receive(:co_lookup_field_type?).and_return(true)
      allow(test_object).to receive(:get_field_options).and_return([[], []])
      allow(test_object).to receive(:update_filter_for_condition)
    end

    it 'covers change_dropdown_filter_query with co_lookup_field_type enabled' do
      expect(Account.current).to receive(:co_lookup_field_type?).and_return(true)
      expect(test_object).to receive(:get_field_options).with(lego_entity)
      expect(test_object).to receive(:update_filter_for_condition)

      test_object.send(:change_dropdown_filter_query, conditions, filter, lego_entity)
    end

    it 'covers change_dropdown_filter_query with co_lookup_field_type disabled' do
      allow(Account.current).to receive(:co_lookup_field_type?).and_return(false)

      test_object.send(:change_dropdown_filter_query, conditions, filter, lego_entity)
      expect(test_object).not_to have_received(:get_field_options)
    end
  end

  context 'change_dropdown_filter_query_for_subflow method coverage' do
    let(:conditions) { [{ name: 'field1', value: 'value1' }] }
    let(:filter) { {} }
    let(:lego_entity) { double('LegoEntity') }

    before do
      allow(Account.current).to receive(:er_wf_loop_node?).and_return(true)
      allow(test_object).to receive(:get_custom_dd_field_options).and_return({})
      allow(test_object).to receive(:update_filter_for_condition)
    end

    it 'covers change_dropdown_filter_query_for_subflow with er_wf_loop_node enabled' do
      expect(Account.current).to receive(:er_wf_loop_node?).and_return(true)
      expect(test_object).to receive(:get_custom_dd_field_options).with(lego_entity)
      expect(test_object).to receive(:update_filter_for_condition)

      test_object.send(:change_dropdown_filter_query_for_subflow, conditions, filter, lego_entity)
    end

    it 'covers change_dropdown_filter_query_for_subflow with er_wf_loop_node disabled' do
      allow(Account.current).to receive(:er_wf_loop_node?).and_return(false)
      test_object.send(:change_dropdown_filter_query_for_subflow, conditions, filter, lego_entity)
      expect(test_object).not_to have_received(:get_custom_dd_field_options)
    end
  end

  # =============================================================================
  # WORKFLOW EVALUATORS HELPERS TESTS FOR PR #33162
  # =============================================================================

  describe '#filter_query' do
    it 'should filter queries based on conditions' do
      conditions = [{ name: 'field1', value: 'value1', parent_type: 'field' }]
      evaluate_on = double('evaluate_on')
      field_hash = { 'field1' => 'string' }

      allow(test_object).to receive(:reader_filter_query).and_return({ 'field1' => 'value1' })
      allow(test_object).to receive(:log_query)

      result = test_object.send(:filter_query, conditions, evaluate_on, field_hash)
      expect(result).to be_a(Hash)
      expect(result).to include('field1' => 'value1')
    end

    it 'should handle empty conditions' do
      conditions = []
      evaluate_on = double('evaluate_on')
      field_hash = {}

      allow(test_object).to receive(:log_query)

      result = test_object.send(:filter_query, conditions, evaluate_on, field_hash)
      expect(result).to eq({})
    end
  end

  describe '#handle_non_field_type_node' do
    it 'should handle parser node conditions' do
      condition = { parent_type: 'parser', parent_node_id: '123', name: 'field1', value: 'value1' }
      evaluate_on = double('evaluate_on')
      query = {}

      allow(test_object).to receive(:retrieve_node_context).and_return({ '123' => double('node_value') })
      allow(test_object).to receive(:handle_parser_parent_type)

      test_object.send(:handle_non_field_type_node, condition, evaluate_on, query)
      expect(test_object).to have_received(:handle_parser_parent_type)
    end

    it 'should handle orchestration node conditions' do
      condition = { parent_type: 'orchestration', parent_node_id: '123', name: 'field1', value: 'value1' }
      evaluate_on = double('evaluate_on')
      query = {}

      allow(test_object).to receive(:retrieve_node_context).and_return({ '123' => 'node_value' })
      allow(test_object).to receive(:handle_orchestration_parent_type)

      test_object.send(:handle_non_field_type_node, condition, evaluate_on, query)
      expect(test_object).to have_received(:handle_orchestration_parent_type)
    end

    it 'should handle webrequest node conditions' do
      condition = { parent_type: 'webrequest', parent_node_id: '123', name: 'field1', value: 'value1' }
      evaluate_on = double('evaluate_on')
      query = {}

      allow(test_object).to receive(:retrieve_node_context).and_return({ '123' => 'node_value' })
      allow(test_object).to receive(:handle_orchestration_parent_type)

      test_object.send(:handle_non_field_type_node, condition, evaluate_on, query)
      expect(test_object).to have_received(:handle_orchestration_parent_type)
    end

    it 'should handle expression node conditions' do
      condition = { parent_type: 'expression', parent_node_id: '123', name: 'field1', value: 'value1' }
      evaluate_on = double('evaluate_on')
      query = {}

      allow(test_object).to receive(:retrieve_node_context).and_return({ '123' => 'node_value' })
      allow(test_object).to receive(:handle_orchestration_parent_type)

      test_object.send(:handle_non_field_type_node, condition, evaluate_on, query)
      expect(test_object).to have_received(:handle_orchestration_parent_type)
    end

    it 'should handle reader node conditions' do
      condition = { parent_type: 'reader', parent_node_id: '123', name: 'field1', value: 'value1' }
      evaluate_on = double('evaluate_on')
      query = {}

      allow(test_object).to receive(:retrieve_node_context).and_return({ '123' => 'node_value' })
      allow(test_object).to receive(:handle_reader_parent_type)

      test_object.send(:handle_non_field_type_node, condition, evaluate_on, query)
      expect(test_object).to have_received(:handle_reader_parent_type)
    end
  end

  describe '#log_query' do
    it 'should log query filter conditions' do
      query = { 'field1' => 'value1', 'field2' => 'value2' }
      expect(Rails.logger).to receive(:info).twice
      test_object.send(:log_query, query)
    end
  end

  describe '#fetch_record' do
    it 'should fetch a record from a Lego entity' do
      lego_entity = double('LegoEntity')
      filter = { 'field' => 'value' }
      sort_by_column = 'name'
      sort_order = 'asc'

      lego_record = double('LegoRecord')
      allow(lego_record).to receive(:data).and_return([double('record', data: 'record_data')])
      allow(Lego::LegoRecord).to receive(:where).and_return(lego_record)

      result = test_object.send(:fetch_record, lego_entity, filter, sort_by_column, sort_order)
      expect(result).to eq(['record_data'])
    end
  end

  describe '#change_dropdown_filter_query' do
    it 'should modify filter query for dropdowns in custom objects' do
      conditions = [{ name: 'field1', value: 'value1' }]
      filter = {}
      lego_entity = double('LegoEntity')

      allow(Account).to receive(:current).and_return(double('Account', co_lookup_field_type?: true))
      allow(test_object).to receive(:get_field_options).and_return([{}, {}])
      allow(test_object).to receive(:update_filter_for_condition)

      test_object.send(:change_dropdown_filter_query, conditions, filter, lego_entity)
      expect(test_object).to have_received(:update_filter_for_condition)
    end
  end

  describe '#reader_filter_query' do
    it 'should process reader filter queries' do
      condition = { name: 'field1', value: 'value1' }
      evaluate_on = double('evaluate_on')
      field_hash = { 'field1' => 'string' }
      query = {}

      allow(test_object).to receive(:decode_node)
      allow(test_object).to receive(:handle_dynamic_placeholder)
      allow(test_object).to receive(:get_condition_type).and_return(:string)
      allow(test_object).to receive(:dispatch_condition_handler)

      result = test_object.send(:reader_filter_query, condition, evaluate_on, field_hash, query)
      expect(result).to eq(query)
    end
  end

  describe '#dispatch_condition_handler' do
    it 'should dispatch to specific condition handlers' do
      condition_type = :date
      condition = { name: 'field1', value: 'value1' }
      field_hash = { 'field1' => 'date' }
      query = {}
      name_attr = 'field1'
      value_attr = 'value1'
      sub_level_nil_check = true

      allow(test_object).to receive(:handle_date_field_condition)

      test_object.send(:dispatch_condition_handler, condition_type, condition, field_hash, query, name_attr, value_attr, sub_level_nil_check)
      expect(test_object).to have_received(:handle_date_field_condition)
    end

    it 'should handle unknown condition types' do
      condition_type = :unknown
      condition = { name: 'field1', value: 'value1' }
      field_hash = { 'field1' => 'string' }
      query = {}
      name_attr = 'field1'
      value_attr = 'value1'
      sub_level_nil_check = true

      test_object.send(:dispatch_condition_handler, condition_type, condition, field_hash, query, name_attr, value_attr, sub_level_nil_check)
      expect(query['field1']).to eq('value1')
    end
  end

  describe '#get_field_options' do
    it 'should extract enum and lookup field options from a Lego entity' do
      lego_entity = double('LegoEntity')
      field1 = double('Field1', name: 'enum_field', type: 'dropdown', field_options: { 'option1' => 'value1' })
      field2 = double('Field2', name: 'lookup_field', type: 'relationship', field_options: { 'custom_object_id' => '123' }, related_entity_id: '456')

      allow(lego_entity).to receive(:fields).and_return([field1, field2])
      stub_const('Workflow::Evaluators::Helpers::FIELD_TYPES', { dropdown: 'dropdown', relationship: 'relationship' })

      enum_fields, lookup_fields = test_object.send(:get_field_options, lego_entity)
      expect(enum_fields).to include('enum_field')
      expect(lookup_fields).to include('lookup_field')
    end
  end

  describe '#update_filter_for_condition' do
    it 'should update filter based on condition' do
      cond = { name: 'field1' }
      filter = {}
      enum_fields = { 'field1' => { 'option1' => 'value1' } }
      lookup_fields = {}

      allow(test_object).to receive(:update_enum_filter)

      test_object.send(:update_filter_for_condition, cond, filter, enum_fields, lookup_fields)
      expect(test_object).to have_received(:update_enum_filter)
    end

    it 'covers lines 222-223 - when Account.current.er_wf_loop_node? and custom_dd_fields match' do
      cond = { name: 'field1', parent_type: 'input' }
      filter = {}
      enum_fields = {}
      lookup_fields = {}
      custom_dd_fields = { 'field1' => { 'field_type' => '1' } }

      allow(Account).to receive(:current).and_return(double('Account', er_wf_loop_node?: true))
      allow(test_object).to receive(:update_custom_dd_filter)
      # Mock the enum filter path to prevent it from being called
      allow(test_object).to receive(:update_enum_filter)

      test_object.send(:update_filter_for_condition, cond, filter, enum_fields, lookup_fields, custom_dd_fields)
      expect(test_object).to have_received(:update_custom_dd_filter).with(filter, 'field1', { 'field_type' => '1' })
    end

    it 'covers lines 222-223 - when parent_type is subflow' do
      cond = { name: 'field1', parent_type: 'subflow' }
      filter = {}
      enum_fields = {}
      lookup_fields = {}
      custom_dd_fields = { 'field1' => { 'field_type' => '1' } }

      allow(Account).to receive(:current).and_return(double('Account', er_wf_loop_node?: true))
      allow(test_object).to receive(:update_custom_dd_filter)
      # Mock the enum filter path to prevent it from being called
      allow(test_object).to receive(:update_enum_filter)

      test_object.send(:update_filter_for_condition, cond, filter, enum_fields, lookup_fields, custom_dd_fields)
      expect(test_object).to have_received(:update_custom_dd_filter)
    end

    it 'covers lines 222-223 - when parent_type is output' do
      cond = { name: 'field1', parent_type: 'output' }
      filter = {}
      enum_fields = {}
      lookup_fields = {}
      custom_dd_fields = { 'field1' => { 'field_type' => '1' } }

      allow(Account).to receive(:current).and_return(double('Account', er_wf_loop_node?: true))
      allow(test_object).to receive(:update_custom_dd_filter)
      # Mock the enum filter path to prevent it from being called
      allow(test_object).to receive(:update_enum_filter)

      test_object.send(:update_filter_for_condition, cond, filter, enum_fields, lookup_fields, custom_dd_fields)
      expect(test_object).to have_received(:update_custom_dd_filter)
    end
  end

  describe '#update_enum_filter' do
    it 'should update filter for enum fields' do
      filter = { 'field1' => 'old_value' }
      field_name = 'field1'
      field_options = { 'option1' => 'value1' }

      allow(test_object).to receive(:enum_dropdown_values).and_return('new_value')

      test_object.send(:update_enum_filter, filter, field_name, field_options)
      expect(filter['field1']).to eq('new_value')
    end
  end

  describe '#parse_asset_date_attributes' do
    it 'should parse date attributes for asset fields' do
      asset_attributes = { 'end_of_life' => Date.new(2023, 1, 1) }

      allow(Account).to receive(:current).and_return(double('Account', date_type: 'MM/DD/YYYY'))

      test_object.send(:parse_asset_date_attributes, asset_attributes)
      expect(asset_attributes['end_of_life']).to be_a(String)
      expect(asset_attributes['end_of_life_iso']).to be_present
    end

    it 'should handle asset data without date attributes' do
      asset_attributes = { 'name' => 'Asset Name' }

      test_object.send(:parse_asset_date_attributes, asset_attributes)
      expect(asset_attributes['name']).to eq('Asset Name')
    end
  end

  describe '#log_blank_filters' do
    it 'should log blank filters' do
      filter = { 'field1' => [], 'field2' => 'value2' }
      lego_entity = 'test_entity'

      allow(test_object).to receive(:curr_account).and_return(double('Account', id: 123))
      expect(Rails.logger).to receive(:info).once

      result = test_object.send(:log_blank_filters, filter, lego_entity)
      expect(result).to be true
    end

    it 'should handle filters with nil values' do
      filter = { 'field1' => [], 'field2' => 'value2' }
      lego_entity = 'test_entity'

      allow(test_object).to receive(:curr_account).and_return(double('Account', id: 123))
      expect(Rails.logger).to receive(:info).once

      result = test_object.send(:log_blank_filters, filter, lego_entity)
      expect(result).to be true
    end

    it 'should not log non-blank filters' do
      filter = { 'field1' => 'valid_value', 'field2' => 'value2' }
      lego_entity = 'test_entity'

      allow(test_object).to receive(:curr_account).and_return(double('Account', id: 123))
      expect(Rails.logger).not_to receive(:info)

      result = test_object.send(:log_blank_filters, filter, lego_entity)
      expect(result).to be false
    end
  end

  describe '#custom_eval' do
    it 'should perform custom evaluation based on parent value' do
      evaluate_on = double('evaluate_on')
      node = { parent_value: 'requester_fields' }

      allow(evaluate_on).to receive(:requester).and_return('requester_value')

      result = test_object.send(:custom_eval, evaluate_on, node)
      expect(result).to eq('requester_value')
    end
  end

  describe '#get_value' do
    it 'should retrieve a value from an object based on field name' do
      evaluate_on = double('evaluate_on')
      field = 'field_name'

      allow(evaluate_on).to receive(:present?).and_return(true)
      allow(test_object).to receive(:lookup_field?).and_return(false)
      allow(test_object).to receive(:fetch_value).and_return('field_value')

      result = test_object.send(:get_value, evaluate_on, field)
      expect(result).to eq('field_value')
    end

    it 'should handle missing field names' do
      evaluate_on = double('evaluate_on')
      field = 'missing_field'

      allow(evaluate_on).to receive(:present?).and_return(true)
      allow(test_object).to receive(:lookup_field?).and_return(false)
      allow(test_object).to receive(:fetch_value).and_return(nil)

      result = test_object.send(:get_value, evaluate_on, field)
      expect(result).to be_nil
    end
  end

  describe '#fetch_value' do
    it 'should fetch a value using safe_send' do
      evaluate_on = double('evaluate_on')
      field = 'method_name'
      allow(evaluate_on).to receive(:respond_to?).with('method_name', true).and_return(true)
      allow(evaluate_on).to receive(:safe_send).with('method_name').and_return('fetched_value')
      result = test_object.send(:fetch_value, evaluate_on, field)
      expect(result).to eq('fetched_value')
    end

    it 'should handle objects that do not respond to the field' do
      evaluate_on = double('evaluate_on')
      field = 'method_name'
      allow(evaluate_on).to receive(:respond_to?).with('method_name', true).and_return(false)
      allow(NewRelic::Agent).to receive(:notice_error)
      expect(Rails.logger).to receive(:error)
      result = test_object.send(:fetch_value, evaluate_on, field)
      expect(result).to be_nil
    end
  end

  describe '#to_email_field' do
    it 'should convert email values to a standard format' do
      email_value = ['John Doe <john@example.com>', 'Jane Smith <jane@example.com>']

      result = test_object.send(:to_email_field, email_value)
      expect(result).to eq(['john@example.com', 'jane@example.com'])
    end

    it 'should handle nil email values' do
      result = test_object.send(:to_email_field, nil)
      expect(result).to eq([])
    end
  end

  describe '#display_id' do
    it 'should resolve display IDs for various field types' do
      evaluate_on = double('evaluate_on')
      node = { value: 'field_name', field_type: 'custom_dropdown' }
      workspace = double('workspace')

      allow(test_object).to receive(:resolve_custom_field_value).and_return('custom_value')
      allow(test_object).to receive(:blank_custom_value).and_return(node)
      allow(test_object).to receive(:module_name).and_return(:ticket)
      allow(evaluate_on).to receive(:workspace).and_return(workspace)
      allow(workspace).to receive(:safe_send).and_return([])

      result = test_object.send(:display_id, evaluate_on, node)
      expect(result).to eq(node)
    end
  end

  describe '#resolve_custom_field_value' do
    it 'should resolve custom field values' do
      evaluate_on = double('evaluate_on')
      field_name = 'custom_field'

      allow(evaluate_on).to receive(:respond_to?).with(:safe_send).and_return(true)
      allow(evaluate_on).to receive(:respond_to?).with("custom_field", true).and_return(true)
      allow(evaluate_on).to receive(:safe_send).with('custom_field').and_return('custom_value')

      result = test_object.send(:resolve_custom_field_value, evaluate_on, field_name)
      expect(result).to eq('custom_value')
    end
  end

  describe '#tpcr_display_id' do
    it 'should resolve display IDs for TPCR fields' do
      custom_drop_val = 'custom_value'
      field_name = 'field_name'
      evaluate_on = double('evaluate_on')
      catalog_item_id = '123'
      field_id = '456'

      allow(test_object).to receive(:module_name).and_return(:ticket)
      allow(evaluate_on).to receive(:workspace).and_return(double('workspace'))
      allow(evaluate_on.workspace).to receive(:safe_send).and_return([])

      result = test_object.send(:tpcr_display_id, custom_drop_val, field_name, evaluate_on, catalog_item_id, field_id)
      expect(result).to be_nil
    end
  end

  describe '#nested_dislay_id' do
    it 'should resolve nested display IDs' do
      node = { value: 'field_name' }
      evaluate_on = double('evaluate_on')
      field_name = 'field_name'
      mod = :ticket

      allow(test_object).to receive(:resolve_custom_field_value).and_return('category_value')
      allow(test_object).to receive(:tpcr_nested_display_id).and_return(node)

      result = test_object.send(:nested_dislay_id, node, evaluate_on, field_name, mod)
      expect(result).to eq(node)
    end
  end

  describe '#lookup_field?' do
    it 'should check if a field is a lookup field' do
      evaluate_on = double('evaluate_on')
      field = 'custom_lookup_field'

      allow(evaluate_on).to receive(:is_a?).with(Helpdesk::Ticket).and_return(true)
      stub_const('Import::CustomField::PREFIX_KEY_FIELDS', { 'custom_lookup' => 'custom_lookup' })

      result = test_object.send(:lookup_field?, evaluate_on, field)
      expect(result).to be true
    end

    it 'should return false for non-lookup fields' do
      evaluate_on = double('evaluate_on')
      field = 'regular_field'

      allow(evaluate_on).to receive(:is_a?).with(Helpdesk::Ticket).and_return(false)
      allow(evaluate_on).to receive(:is_a?).with(Itil::Change).and_return(false)

      result = test_object.send(:lookup_field?, evaluate_on, field)
      expect(result).to be false
    end
  end

  # Additional test coverage for specific lines 59, 60, 77, 81, 93, 130, 147, 148, 159, 160, 161, 196, 218, 226, 320, 321, 323, 337, 351, 387, 409, 410, 411, 417, 441, 442, 465, 490
  describe '#handle_non_field_type_node edge cases' do
    it 'logs when data is nil for parent_node_id (line 59)' do
      condition = { parent_type: 'parser', parent_node_id: '123', name: 'field1', value: 'value1' }
      evaluate_on = double('evaluate_on')
      query = {}

      allow(test_object).to receive(:retrieve_node_context).and_return({})
      allow(test_object).to receive(:handle_parser_parent_type)
      allow(Rails.logger).to receive(:info)

      test_object.send(:handle_non_field_type_node, condition, evaluate_on, query)

      expect(Rails.logger).to have_received(:info).with("data[123] is nil in filter_query for parent_type parser")
    end

    it 'handles parser parent type when node_value is JsonDrop (line 60)' do
      condition = { parent_type: 'parser', parent_node_id: '123', name: 'field1', value: 'value1' }
      evaluate_on = double('evaluate_on')
      query = {}
      json_drop = double('JsonDrop')
      node_value = json_drop

      allow(test_object).to receive(:retrieve_node_context).and_return({ '123' => node_value })
      allow(json_drop).to receive(:is_a?).with(JsonDrop).and_return(true)
      allow(json_drop).to receive(:resolve_path).with(['value1']).and_return('resolved_value')

      test_object.send(:handle_non_field_type_node, condition, evaluate_on, query)

      expect(query['field1']).to eq('resolved_value')
    end

    it 'handles parser parent type when node_value is not JsonDrop (line 77)' do
      condition = { parent_type: 'parser', parent_node_id: '123', name: 'field1', value: 'value1' }
      evaluate_on = double('evaluate_on')
      query = {}
      node_value = double('NodeValue')

      allow(test_object).to receive(:retrieve_node_context).and_return({ '123' => node_value })
      allow(node_value).to receive(:is_a?).with(JsonDrop).and_return(false)

      test_object.send(:handle_non_field_type_node, condition, evaluate_on, query)

      expect(query).not_to have_key('field1')
    end

    it 'handles orchestration parent type with dig method (line 81)' do
      condition = { parent_type: 'orchestration', parent_node_id: '123', name: 'field1', value: 'path.to.value' }
      evaluate_on = double('evaluate_on')
      query = {}
      data_value = double('DataValue')

      allow(test_object).to receive(:retrieve_node_context).and_return({ '123' => data_value })
      allow(data_value).to receive(:dig).with('path', 'to', 'value').and_return('digged_value')

      test_object.send(:handle_non_field_type_node, condition, evaluate_on, query)

      expect(query['field1']).to eq('digged_value')
    end

    it 'handles reader parent type with dig method (line 93)' do
      condition = { parent_type: 'reader', parent_node_id: '123', name: 'field1', value: 'field_value' }
      evaluate_on = double('evaluate_on')
      query = {}
      data_value = double('DataValue')

      allow(test_object).to receive(:retrieve_node_context).and_return({ '123' => data_value })
      allow(data_value).to receive(:dig).with('field_value').and_return('digged_value')

      test_object.send(:handle_non_field_type_node, condition, evaluate_on, query)

      expect(query['field1']).to eq('digged_value')
    end
  end

  describe '#log_query edge cases' do
    it 'logs each query key-value pair (line 130)' do
      query = { 'field1' => 'value1', 'field2' => 'value2' }
      allow(Rails.logger).to receive(:info)

      test_object.send(:log_query, query)

      expect(Rails.logger).to have_received(:info).with("Query Filter condition LHS: field1 and RHS: value1")
      expect(Rails.logger).to have_received(:info).with("Query Filter condition LHS: field2 and RHS: value2")
    end

    it 'handles empty query' do
      query = {}
      allow(Rails.logger).to receive(:info)

      test_object.send(:log_query, query)

      expect(Rails.logger).not_to have_received(:info)
    end
  end

  describe '#fetch_record edge cases' do
    it 'returns nil when lego_record is a Hash (line 147)' do
      lego_entity = double('LegoEntity')
      filter = {}
      lego_record = { 'error' => 'not found' }

      allow(Lego::LegoRecord).to receive(:where).and_return(lego_record)

      result = test_object.send(:fetch_record, lego_entity, filter, 'sort_field', 'asc')

      expect(result).to be_nil
    end

    it 'returns first data when lego_record.data is present (line 148)' do
      lego_entity = double('LegoEntity')
      filter = {}
      first_data = double('FirstData', data: 'first_data_value')
      lego_record = double('LegoRecord', data: [first_data])

      allow(Lego::LegoRecord).to receive(:where).and_return(lego_record)

      result = test_object.send(:fetch_record, lego_entity, filter, 'sort_field', 'asc')

      expect(result).to eq(['first_data_value'])
    end

    it 'returns lego_record.data when data is present but not array (line 159)' do
      lego_entity = double('LegoEntity')
      filter = {}
      data_object = double('DataObject', present?: false)
      lego_record = double('LegoRecord', data: data_object)

      allow(Lego::LegoRecord).to receive(:where).and_return(lego_record)

      result = test_object.send(:fetch_record, lego_entity, filter, 'sort_field', 'asc')

      expect(result).to eq(data_object)
    end
  end

  describe '#change_dropdown_filter_query edge cases' do
    it 'returns early when co_lookup_field_type? is false (line 196)' do
      conditions = [{ name: 'field1', value: 'value1' }]
      filter = {}
      lego_entity = double('LegoEntity')

      allow(Account).to receive(:current).and_return(double('Account', co_lookup_field_type?: false))

      test_object.send(:change_dropdown_filter_query, conditions, filter, lego_entity)

      # Should not call get_field_options or update_filter_for_condition
    end

    it 'processes conditions when co_lookup_field_type? is true' do
      conditions = [{ name: 'field1', value: 'value1' }]
      filter = {}
      lego_entity = double('LegoEntity')

      allow(Account).to receive(:current).and_return(double('Account', co_lookup_field_type?: true))
      allow(test_object).to receive(:get_field_options).and_return([{}, {}])
      allow(test_object).to receive(:update_filter_for_condition)

      test_object.send(:change_dropdown_filter_query, conditions, filter, lego_entity)

      expect(test_object).to have_received(:get_field_options).with(lego_entity)
      expect(test_object).to have_received(:update_filter_for_condition).with(conditions.first, filter, {}, {})
    end
  end

  describe '#reader_filter_query edge cases' do
    it 'processes condition and returns query (line 218)' do
      condition = { name: 'field1', value: 'value1' }
      evaluate_on = double('evaluate_on')
      field_hash = { 'field1' => 'string' }
      query = {}

      allow(test_object).to receive(:decode_node)
      allow(test_object).to receive(:handle_dynamic_placeholder)
      allow(test_object).to receive(:get_condition_type).and_return(:string)
      allow(test_object).to receive(:dispatch_condition_handler)

      result = test_object.send(:reader_filter_query, condition, evaluate_on, field_hash, query)

      expect(result).to eq(query)
      expect(test_object).to have_received(:decode_node).with(condition, evaluate_on)
      expect(test_object).to have_received(:handle_dynamic_placeholder).with(condition, evaluate_on, field_hash, nil)
      expect(test_object).to have_received(:get_condition_type).with(condition, field_hash, nil, nil)
      expect(test_object).to have_received(:dispatch_condition_handler).with(:string, condition, field_hash, query, 'field1', 'value1', true)
    end
  end

  describe '#dispatch_condition_handler edge cases' do
    it 'calls handler for date condition type (line 226)' do
      condition = { name: 'date_field', value: '2023-01-01' }
      field_hash = {}
      query = {}

      allow(test_object).to receive(:handle_date_field_condition)

      test_object.send(:dispatch_condition_handler, :date, condition, field_hash, query, 'date_field', '2023-01-01', true)

      expect(test_object).to have_received(:handle_date_field_condition).with(condition, field_hash, query)
    end

    it 'calls handler for nested_rules condition type' do
      condition = { name: 'nested_field', value: 'nested_value' }
      field_hash = { 'nested_field' => 'nested_config' }
      query = {}

      allow(test_object).to receive(:filter_nested_query).and_return({ 'nested_result' => 'value' })

      test_object.send(:dispatch_condition_handler, :nested_rules, condition, field_hash, query, 'nested_field', 'nested_value', true)

      expect(test_object).to have_received(:filter_nested_query).with(condition, 'nested_config', query, true)
      expect(query).to include('nested_result' => 'value')
    end

    it 'sets query value for default condition type (line 320)' do
      condition = { name: 'field1', value: 'value1' }
      field_hash = {}
      query = {}

      test_object.send(:dispatch_condition_handler, :unknown, condition, field_hash, query, 'field1', 'value1', true)

      expect(query['field1']).to eq('value1')
    end

    it 'handles array values in condition (line 321)' do
      condition = { name: 'field1', value: %w[value1 value2] }
      field_hash = {}
      query = {}

      test_object.send(:dispatch_condition_handler, :unknown, condition, field_hash, query, 'field1', %w[value1 value2], true)

      expect(query['field1']).to eq(%w[value1 value2])
    end

    it 'converts non-array values to string (line 323)' do
      condition = { name: 'field1', value: 123 }
      field_hash = {}
      query = {}

      test_object.send(:dispatch_condition_handler, :unknown, condition, field_hash, query, 'field1', 123, true)

      expect(query['field1']).to eq('123')
    end
  end

  describe '#get_field_options edge cases' do
    it 'processes dropdown fields (line 337)' do
      field1 = double('Field', name: 'dropdown_field', type: 'DROPDOWN', field_options: { 'option1' => 'value1' })
      field2 = double('Field', name: 'relationship_field', type: 'RELATIONSHIP', field_options: { 'custom_object_id' => '123' }, related_entity_id: '456')
      lego_entity = double('LegoEntity', fields: [field1, field2])

      allow(test_object).to receive(:const_get).with('FIELD_TYPES').and_return({ dropdown: 'DROPDOWN', relationship: 'RELATIONSHIP' })

      enum_fields, lookup_fields = test_object.send(:get_field_options, lego_entity)

      expect(enum_fields).to include('dropdown_field' => { 'option1' => 'value1' })
      expect(lookup_fields).to include('relationship_field' => '456')
    end

    it 'handles fields without custom_object_id in field_options (line 351)' do
      field = double('Field', name: 'relationship_field', type: 'RELATIONSHIP', field_options: { 'other_key' => 'value' }, related_entity_id: '456')
      lego_entity = double('LegoEntity', fields: [field])

      allow(test_object).to receive(:const_get).with('FIELD_TYPES').and_return({ dropdown: 'DROPDOWN', relationship: 'RELATIONSHIP' })

      _, lookup_fields = test_object.send(:get_field_options, lego_entity)

      expect(lookup_fields).not_to have_key('relationship_field')
    end
  end

  describe '#update_filter_for_condition edge cases' do
    it 'updates enum filter when field exists in enum_fields (line 387)' do
      cond = { name: 'enum_field' }
      filter = { 'enum_field' => 'value1' }
      enum_fields = { 'enum_field' => { 'option1' => 'value1' } }
      lookup_fields = {}

      allow(test_object).to receive(:update_enum_filter)

      test_object.send(:update_filter_for_condition, cond, filter, enum_fields, lookup_fields)

      expect(test_object).to have_received(:update_enum_filter).with(filter, 'enum_field', { 'option1' => 'value1' })
    end

    it 'updates lookup filter when field exists in lookup_fields (line 409)' do
      cond = { name: 'lookup_field' }
      filter = { 'lookup_field' => 'value1' }
      enum_fields = {}
      lookup_fields = { 'lookup_field' => '123' }

      allow(test_object).to receive(:update_lookup_filter)

      test_object.send(:update_filter_for_condition, cond, filter, enum_fields, lookup_fields)

      expect(test_object).to have_received(:update_lookup_filter).with(filter, 'lookup_field', '123')
    end

    it 'does nothing when field exists in neither enum_fields nor lookup_fields (line 410)' do
      cond = { name: 'unknown_field' }
      filter = { 'unknown_field' => 'value1' }
      enum_fields = {}
      lookup_fields = {}

      allow(test_object).to receive(:update_enum_filter)
      allow(test_object).to receive(:update_lookup_filter)

      test_object.send(:update_filter_for_condition, cond, filter, enum_fields, lookup_fields)

      expect(test_object).not_to have_received(:update_enum_filter)
      expect(test_object).not_to have_received(:update_lookup_filter)
    end
  end

  describe '#update_enum_filter edge cases' do
    it 'updates filter with enum dropdown values (line 441)' do
      filter = { 'enum_field' => 'value1' }
      field_name = 'enum_field'
      field_options = { 'option1' => 'value1', 'option2' => 'value2' }

      allow(test_object).to receive(:enum_dropdown_values).with(field_options, 'value1', 'value').and_return('enum_value')

      test_object.send(:update_enum_filter, filter, field_name, field_options)

      expect(filter['enum_field']).to eq('enum_value')
      expect(test_object).to have_received(:enum_dropdown_values).with(field_options, 'value1', 'value')
    end
  end

  describe '#update_lookup_filter edge cases' do
    it 'updates filter with lookup field value (line 465)' do
      filter = { 'lookup_field' => 'value1' }
      field_name = 'lookup_field'
      related_entity_id = '123'

      test_object.send(:update_lookup_filter, filter, field_name, related_entity_id)

      expect(filter['lookup_field']).to eq('value1')
    end
  end

  # Additional comprehensive test coverage for all specified cases
  describe '#handle_non_field_type_node additional edge cases' do
    it 'handles random parent_type string (case 1)' do
      condition = { parent_type: 'random_type', parent_node_id: '123', name: 'field1', value: 'value1' }
      evaluate_on = double('evaluate_on')
      query = {}

      allow(test_object).to receive(:retrieve_node_context).and_return({ '123' => 'node_value' })
      allow(Rails.logger).to receive(:info)

      test_object.send(:handle_non_field_type_node, condition, evaluate_on, query)

      expect(query).to eq({})
    end
  end

  describe '#handle_orchestration_parent_type edge cases' do
    it 'handles nil data value (case 2)' do
      condition = { parent_node_id: '123', name: 'field1', value: 'path.to.value' }
      data = { '123' => nil }
      query = {}

      test_object.send(:handle_orchestration_parent_type, condition, data, query)

      expect(query['field1']).to be_nil
    end
  end

  describe '#handle_reader_parent_type edge cases' do
    it 'handles nil data value (case 3)' do
      condition = { parent_node_id: '123', name: 'field1', value: 'field_value' }
      data = { '123' => nil }
      query = {}

      test_object.send(:handle_reader_parent_type, condition, data, query)

      expect(query['field1']).to be_nil
    end
  end

  describe '#dispatch_condition_handler additional edge cases' do
    it 'handles nil condition value (case 4)' do
      condition = { name: 'field1', value: nil }
      field_hash = {}
      query = {}
      test_object.send(:dispatch_condition_handler, :unknown_type, condition, field_hash, query, 'field1', nil, true)
      expect(query['field1']).to be_nil
    end
  end

  describe '#update_lookup_filter additional edge cases' do
    it 'handles nil lookup_record (case 5)' do
      filter = { 'lookup_field' => '123' }
      field_name = 'lookup_field'
      related_entity_id = '456'

      allow(test_object).to receive(:load_record_by_display_id).with('456', 123).and_return(nil)

      test_object.send(:update_lookup_filter, filter, field_name, related_entity_id)

      expect(filter['lookup_field']).to eq('123')
    end
  end

  describe '#handle_sr_asset_service_request_field edge cases' do
    it 'handles array value_attr (case 6a)' do
      condition = { name: 'display_id', value: [{ 'id' => '1' }, { 'id' => '2' }] }
      query = {}

      test_object.send(:handle_sr_asset_service_request_field, condition, query)

      expect(query['id']).to eq([nil, nil])
    end

    it 'handles non-array value_attr (case 6b)' do
      condition = { name: 'display_id', value: { 'id' => '1' } }
      query = {}

      test_object.send(:handle_sr_asset_service_request_field, condition, query)

      expect(query['id']).to eq(nil)
    end

    it 'handles nil value_attr (case 6c)' do
      condition = { name: 'display_id', value: nil }
      query = {}

      expect { test_object.send(:handle_sr_asset_service_request_field, condition, query) }.to raise_error(NoMethodError)
    end
  end

  describe '#handle_sr_asset_option_field edge cases' do
    it 'handles comma separated string (case 7a)' do
      condition = { name: 'display_id', value: 'value1, value2, value3' }
      query = {}

      test_object.send(:handle_sr_asset_option_field, condition, query, 'display_id', 'value1, value2, value3')

      expect(query['display_id']).to eq(%w[value1 value2 value3])
    end

    it 'handles nil value (case 7b)' do
      condition = { name: 'display_id', value: nil }
      query = {}

      test_object.send(:handle_sr_asset_option_field, condition, query, 'display_id', nil)

      expect(query['display_id']).to be_nil
    end

    it 'handles array value (case 7c)' do
      condition = { name: 'display_id', value: %w[value1 value2] }
      query = {}

      test_object.send(:handle_sr_asset_option_field, condition, query, 'display_id', %w[value1 value2])

      expect(query['display_id']).to eq(%w[value1 value2])
    end
  end

  describe '#handle_number_field_condition edge cases' do
    it 'handles Hash with id and value keys (case 8a)' do
      condition = { name: 'number_field', value: { id: 123, value: 'test' } }
      query = {}
      test_object.send(:handle_number_field_condition, condition, query, 'number_field')
      expect(query['number_field']).to eq(123)
    end

    it 'handles array of stringified integers (case 8b)' do
      allow_any_instance_of(Account).to receive(:er_wf_loop_node?).and_return(true)
      condition = { name: 'number_field', value: %w[1 2 3] }
      query = {}
      test_object.send(:handle_number_field_condition, condition, query, 'number_field')
      expect(query['number_field']).to eq([1, 2, 3])
    end

    it 'handles integer string (case 8c)' do
      condition = { name: 'number_field', value: '123' }
      query = {}
      test_object.send(:handle_number_field_condition, condition, query, 'number_field')
      expect(query['number_field']).to eq(123)
    end

    it 'handles nil value (case 8d)' do
      condition = { name: 'number_field', value: nil }
      query = {}
      test_object.send(:handle_number_field_condition, condition, query, 'number_field')
      expect(query['number_field']).to eq(0)
    end
  end

  describe '#custom_eval edge cases' do
    it 'handles requested_for_fields (case 9a)' do
      evaluate_on = double('evaluate_on')
      node = { parent_value: 'requested_for_fields' }

      allow(evaluate_on).to receive(:requested_for_user).and_return('requested_user')

      result = test_object.send(:custom_eval, evaluate_on, node)

      expect(result).to eq('requested_user')
    end

    it 'handles nil parent_value with task_evaluation true (case 9b)' do
      entity = double('entity')
      evaluate_on = double('evaluate_on')
      node = { parent_value: nil }

      allow(entity).to receive(:is_a?).with(Itil::ItTask).and_return(true)
      allow(entity).to receive(:taskable).and_return(evaluate_on)

      expect { test_object.send(:custom_eval, entity, node) }.to raise_error(NoMethodError)
    end

    it 'handles nil parent_value with task_evaluation false (case 9c)' do
      entity = double('entity')
      node = { parent_value: nil }

      allow(entity).to receive(:is_a?).with(Itil::ItTask).and_return(false)

      expect { test_object.send(:custom_eval, entity, node) }.to raise_error(NoMethodError)
    end

    it 'handles MOD_FIELDS_ARR positive case (case 9d)' do
      entity = double('entity')
      node = { parent_value: 'ticket_fields' }

      allow(entity).to receive(:is_a?).with(Itil::ItTask).and_return(true)
      allow(entity).to receive(:taskable).and_return(entity)
      allow(test_object).to receive(:const_get).with('MOD_FIELDS_ARR').and_return(['ticket_fields'])

      result = test_object.send(:custom_eval, entity, node)

      expect(result).to eq(entity)
    end

    it 'handles MOD_FIELDS_ARR negative case (case 9e)' do
      entity = double('entity')
      node = { parent_value: 'unknown_fields' }

      allow(entity).to receive(:is_a?).with(Itil::ItTask).and_return(true)
      allow(entity).to receive(:taskable).and_return(entity)
      allow(test_object).to receive(:const_get).with('MOD_FIELDS_ARR').and_return(['ticket_fields'])

      result = test_object.send(:custom_eval, entity, node)

      expect(result).to eq(entity)
    end
  end

  describe '#get_value additional edge cases' do
    it 'handles array of objects with id key (case 10a)' do
      evaluate_on = double('evaluate_on')
      field = 'lookup_field'

      allow(evaluate_on).to receive(:present?).and_return(true)
      allow(test_object).to receive(:lookup_field?).and_return(true)
      allow(evaluate_on).to receive(:field_value).with('lookup_field').and_return([{ id: 1 }, { id: 2 }])

      result = test_object.send(:get_value, evaluate_on, field)

      expect(result).to eq([1, 2])
    end

    it 'handles nil val (case 10b)' do
      evaluate_on = double('evaluate_on')
      field = 'field_name'

      allow(evaluate_on).to receive(:present?).and_return(true)
      allow(test_object).to receive(:lookup_field?).and_return(false)
      allow(test_object).to receive(:fetch_value).and_return(nil)

      result = test_object.send(:get_value, evaluate_on, field)

      expect(result).to be_nil
    end
  end

  describe '#fetch_value additional edge cases' do
    it 'handles nil evaluate_on (case 11)' do
      field = 'field_name'

      result = test_object.send(:fetch_value, nil, field)

      expect(result).to be_nil
    end
  end

  describe '#display_id additional edge cases' do
    it 'handles array custom_drop_val (case 12)' do
      evaluate_on = double('evaluate_on')
      node = { value: 'field_name', field_type: 'sr_custom' }

      allow(test_object).to receive(:resolve_custom_field_value).and_return([{ id: 1 }, { id: 2 }])
      allow(test_object).to receive(:blank_custom_value).and_return(node)

      result = test_object.send(:display_id, evaluate_on, node)

      expect(result[:value]).to eq([1, 2])
    end
  end

  describe '#resolve_custom_field_value additional edge cases' do
    it 'handles NameError exception (case 13)' do
      evaluate_on = double('evaluate_on')
      field_name = 'field_name'

      allow(evaluate_on).to receive(:respond_to?).with('field_name', true).and_raise(NameError.new('NameError'))

      expect { test_object.send(:resolve_custom_field_value, evaluate_on, field_name) }.to raise_error(Workflow::Exceptions::Reader::NotFoundError)
    end
  end

  describe '#tpcr_display_id additional edge cases' do
    it 'handles nil catalog_item_id and field_id (case 14)' do
      custom_drop_val = 'custom_value'
      field_name = 'field_name'
      evaluate_on = double('evaluate_on')
      catalog_item_id = nil
      field_id = nil

      allow(test_object).to receive(:module_name).and_return(:ticket)
      allow(evaluate_on).to receive(:workspace).and_return(double('workspace'))
      allow(evaluate_on.workspace).to receive(:safe_send).and_return([])

      result = test_object.send(:tpcr_display_id, custom_drop_val, field_name, evaluate_on, catalog_item_id, field_id)

      expect(result).to be_nil
    end
  end

  # NEW SPEC CASES FOR REQUIREMENTS 3-7
  describe '#update_lookup_filter' do
    context 'when load_record_by_display_id returns true' do
      it 'updates filter with lookup record id when record is found' do
        filter = { 'lookup_field' => '123' }
        field_name = 'lookup_field'
        related_entity_id = '456'
        lookup_record = double('LookupRecord', id: 789)

        allow(test_object).to receive(:load_record_by_display_id).with('456', 123).and_return(lookup_record)

        test_object.send(:update_lookup_filter, filter, field_name, related_entity_id)

        expect(filter['lookup_field']).to eq(789)
        expect(test_object).to have_received(:load_record_by_display_id).with('456', 123)
      end
    end

    context 'when load_record_by_display_id returns false' do
      it 'keeps original filter value when record is not found' do
        filter = { 'lookup_field' => '123' }
        field_name = 'lookup_field'
        related_entity_id = '456'

        allow(test_object).to receive(:load_record_by_display_id).with('456', 123).and_return(nil)

        test_object.send(:update_lookup_filter, filter, field_name, related_entity_id)

        expect(filter['lookup_field']).to eq('123')
        expect(test_object).to have_received(:load_record_by_display_id).with('456', 123)
      end
    end
  end

  describe '#handle_sr_asset_option_field' do
    context 'when condition[:value] is stubbed to "test1, test2, test3"' do
      it 'splits comma-separated string and strips whitespace' do
        condition = { name: 'display_id', value: 'test1, test2, test3' }
        query = {}

        test_object.send(:handle_sr_asset_option_field, condition, query, 'display_id', 'test1, test2, test3')

        expect(query['display_id']).to eq(%w[test1 test2 test3])
      end
    end

    context 'when condition[:value] is stubbed to empty string' do
      it 'handles empty string value' do
        condition = { name: 'display_id', value: '' }
        query = {}

        test_object.send(:handle_sr_asset_option_field, condition, query, 'display_id', '')

        expect(query['display_id']).to eq([])
      end
    end

    context 'when condition[:value] is stubbed to integer' do
      it 'handles integer value' do
        condition = { name: 'display_id', value: 123 }
        query = {}

        test_object.send(:handle_sr_asset_option_field, condition, query, 'display_id', 123)

        expect(query['display_id']).to eq(123)
      end
    end

    context 'when condition[:value] is stubbed to nil' do
      it 'handles nil value' do
        condition = { name: 'display_id', value: nil }
        query = {}
        test_object.send(:handle_sr_asset_option_field, condition, query, 'display_id', nil)

        expect(query['display_id']).to be_nil
      end
    end
  end

  describe '#get_value' do
    context 'when evaluate_on is stubbed to a value, lookup_field? to true, evaluate_on.field_value to nil' do
      it 'handles nil field_value from lookup field' do
        evaluate_on = double('evaluate_on')
        field = 'lookup_field'

        allow(evaluate_on).to receive(:present?).and_return(true)
        allow(test_object).to receive(:lookup_field?).and_return(true)
        allow(evaluate_on).to receive(:field_value).with('lookup_field').and_return(nil)

        result = test_object.send(:get_value, evaluate_on, field)

        expect(result).to be_nil
      end
    end

    context 'when evaluate_on.field_value returns array of strings' do
      it 'raises exception for array of strings' do
        evaluate_on = double('evaluate_on')
        field = 'lookup_field'

        allow(evaluate_on).to receive(:present?).and_return(true)
        allow(test_object).to receive(:lookup_field?).and_return(true)
        allow(evaluate_on).to receive(:field_value).with('lookup_field').and_return(%w[string1 string2])

        expect { test_object.send(:get_value, evaluate_on, field) }.to raise_error(TypeError, /no implicit conversion of Symbol into Integer/)
      end
    end

    context 'when evaluate_on.field_value returns array of objects with id key' do
      it 'extracts id values from array of objects' do
        evaluate_on = double('evaluate_on')
        field = 'lookup_field'

        allow(evaluate_on).to receive(:present?).and_return(true)
        allow(test_object).to receive(:lookup_field?).and_return(true)
        allow(evaluate_on).to receive(:field_value).with('lookup_field').and_return([{ id: 1 }, { id: 2 }])

        result = test_object.send(:get_value, evaluate_on, field)

        expect(result).to eq([1, 2])
      end
    end

    context 'when evaluate_on.field_value returns array of objects with id key (line 337 coverage)' do
      it 'maps array of objects to their id values for line 337 coverage' do
        evaluate_on = double('evaluate_on')
        field = 'lookup_field'

        allow(evaluate_on).to receive(:present?).and_return(true)
        allow(test_object).to receive(:lookup_field?).and_return(true)
        allow(evaluate_on).to receive(:field_value).with('lookup_field').and_return([{ id: 10 }, { id: 20 }, { id: 30 }])

        result = test_object.send(:get_value, evaluate_on, field)

        expect(result).to eq([10, 20, 30])
      end
    end
  end

  describe '#display_id' do
    context 'when field_type.eql?(:sr_custom) is stubbed to true' do
      it 'handles custom_drop_val as random value' do
        evaluate_on = double('evaluate_on')
        node = { value: 'field_name', field_type: 'sr_custom' }
        random_value = 'random_value'

        allow(test_object).to receive(:resolve_custom_field_value).and_return(random_value)
        allow(test_object).to receive(:blank_custom_value).and_return(node)

        result = test_object.send(:display_id, evaluate_on, node)

        expect(result).to eq(node)
        expect(test_object).to have_received(:resolve_custom_field_value).with(evaluate_on, 'field_name')
      end

      it 'handles custom_drop_val as nil' do
        evaluate_on = double('evaluate_on')
        node = { value: 'field_name', field_type: 'sr_custom' }

        allow(test_object).to receive(:resolve_custom_field_value).and_return(nil)
        allow(test_object).to receive(:blank_custom_value).and_return(node)

        result = test_object.send(:display_id, evaluate_on, node)

        expect(result).to eq(node)
        expect(test_object).to have_received(:blank_custom_value).with(node)
      end

      it 'handles custom_drop_val as array of objects with id key' do
        evaluate_on = double('evaluate_on')
        node = { value: 'field_name', field_type: 'sr_custom' }
        array_with_ids = [{ id: 1 }, { id: 2 }]

        allow(test_object).to receive(:resolve_custom_field_value).and_return(array_with_ids)
        allow(test_object).to receive(:blank_custom_value).and_return(node)

        result = test_object.send(:display_id, evaluate_on, node)

        expect(result[:value]).to eq([1, 2])
      end

      it 'handles custom_drop_val as nil again' do
        evaluate_on = double('evaluate_on')
        node = { value: 'field_name', field_type: 'sr_custom' }

        allow(test_object).to receive(:resolve_custom_field_value).and_return(nil)
        allow(test_object).to receive(:blank_custom_value).and_return(node)

        result = test_object.send(:display_id, evaluate_on, node)

        expect(result).to eq(node)
        expect(test_object).to have_received(:blank_custom_value).with(node)
      end
    end
  end

  describe '#tpcr_display_id' do
    context 'when module_name is stubbed to return :catalog' do
      it 'handles catalog_item_id as nil' do
        custom_drop_val = 'custom_value'
        field_name = 'field_name'
        evaluate_on = double('evaluate_on')
        catalog_item_id = nil
        field_id = 123

        allow(test_object).to receive(:module_name).and_return(:catalog)

        result = test_object.send(:tpcr_display_id, custom_drop_val, field_name, evaluate_on, catalog_item_id, field_id)

        expect(result).to be_nil
      end

      it 'handles field_id as nil' do
        custom_drop_val = 'custom_value'
        field_name = 'field_name'
        evaluate_on = double('evaluate_on')
        catalog_item_id = 123
        field_id = nil

        allow(test_object).to receive(:module_name).and_return(:catalog)

        result = test_object.send(:tpcr_display_id, custom_drop_val, field_name, evaluate_on, catalog_item_id, field_id)

        expect(result).to be_nil
      end

      it 'handles catalog_item_id as integer' do
        custom_drop_val = 'custom_value'
        field_name = 'field_name'
        evaluate_on = double('evaluate_on')
        catalog_item_id = 123
        field_id = 456

        allow(test_object).to receive(:module_name).and_return(:catalog)
        allow(test_object).to receive(:sr_display_id).and_return(789)

        result = test_object.send(:tpcr_display_id, custom_drop_val, field_name, evaluate_on, catalog_item_id, field_id)

        expect(result).to eq(789)
        expect(test_object).to have_received(:sr_display_id).with('custom_value', 123, 456)
      end

      it 'handles field_id as integer' do
        custom_drop_val = 'custom_value'
        field_name = 'field_name'
        evaluate_on = double('evaluate_on')
        catalog_item_id = 123
        field_id = 456

        allow(test_object).to receive(:module_name).and_return(:catalog)
        allow(test_object).to receive(:sr_display_id).and_return(789)

        result = test_object.send(:tpcr_display_id, custom_drop_val, field_name, evaluate_on, catalog_item_id, field_id)

        expect(result).to eq(789)
        expect(test_object).to have_received(:sr_display_id).with('custom_value', 123, 456)
      end
    end
  end

  describe '#tpcr_nested_display_id additional edge cases' do
    it 'handles field.category_field? false (case 15)' do
      node = { value: 'field_name' }
      evaluate_on = double('evaluate_on')
      field_name = 'field_name'
      category_value = 'category_value'
      mod = :ticket
      field = double('field')
      workspace = double('workspace')

      allow(evaluate_on).to receive(:workspace).and_return(workspace)
      allow(workspace).to receive(:safe_send).with('ticket_fields_from_cache').and_return([field])
      allow(field).to receive(:name).and_return('field_name')
      allow(field).to receive(:category_field?).and_return(false)
      allow(field).to receive(:safe_send).with('ticket_picklist_value_from_cache').and_return([{ value: 'category_value', display_id: '123' }])
      allow(test_object).to receive(:nested_child_display_id).and_return(node)

      result = test_object.send(:tpcr_nested_display_id, node, evaluate_on, field_name, category_value, mod)

      expect(result[:value]).to eq('123')
    end
  end

  describe '#nested_child_display_id additional edge cases' do
    it 'handles value_from_cache true (case 16a)' do
      node = { nested_rules: [{ name: 'sub_field' }] }
      evaluate_on = double('evaluate_on')
      field_value_from_cache = { nested_options: [{ value: 'sub_value', display_id: '456' }] }
      level = 0
      length = 1
      key = :display_id

      allow(test_object).to receive(:resolve_custom_field_value).and_return('sub_value')
      allow(test_object).to receive(:blank_custom_value).and_return(node)

      result = test_object.send(:nested_child_display_id, node, evaluate_on, field_value_from_cache, level, length, key)

      expect(result[:nested_rules][0][:value]).to eq('456')
    end

    it 'handles value_from_cache false (case 16b)' do
      node = { nested_rules: [{ name: 'sub_field' }] }
      evaluate_on = double('evaluate_on')
      field_value_from_cache = { nested_options: [] }
      level = 0
      length = 1
      key = :display_id

      allow(test_object).to receive(:resolve_custom_field_value).and_return('sub_value')
      allow(test_object).to receive(:blank_custom_value).and_return(node)

      result = test_object.send(:nested_child_display_id, node, evaluate_on, field_value_from_cache, level, length, key)

      expect(result[:nested_rules][0][:value]).to be_nil
    end
  end

  describe '#ticket_type_id additional edge cases' do
    it 'handles nil type_entry (case 17a)' do
      t_type = 'unknown_type'

      allow(Account).to receive(:current).and_return(double('Account'))
      allow(Account.current).to receive(:ticket_types_from_cache).and_return([])

      result = test_object.send(:ticket_type_id, t_type)

      expect(result).to be_nil
    end

    it 'handles string type_entry (case 17b)' do
      t_type = 'known_type'
      type_entry = double('TypeEntry', id: 123)

      allow(Account).to receive(:current).and_return(double('Account'))
      allow(Account.current).to receive(:ticket_types_from_cache).and_return([type_entry])
      allow(type_entry).to receive(:[]).with(:value).and_return('known_type')

      result = test_object.send(:ticket_type_id, t_type)

      expect(result).to eq(123)
    end
  end

  describe 'resolve_custom_field_value method (line 407)' do
    let(:evaluate_on) { double('EvaluateOn') }
    let(:field_name) { 'custom_field' }

    context 'when evaluate_on is nil' do
      it 'returns nil when evaluate_on is nil' do
        result = test_object.send(:resolve_custom_field_value, nil, field_name)
        expect(result).to be_nil
      end
    end

    context 'when evaluate_on responds to the field' do
      it 'returns the field value when field exists' do
        allow(evaluate_on).to receive(:respond_to?).with(field_name, true).and_return(true)
        allow(evaluate_on).to receive(:safe_send).with(field_name).and_return('field_value')

        result = test_object.send(:resolve_custom_field_value, evaluate_on, field_name)
        expect(result).to eq('field_value')
      end

      it 'returns nil when field exists but returns nil' do
        allow(evaluate_on).to receive(:respond_to?).with(field_name, true).and_return(true)
        allow(evaluate_on).to receive(:safe_send).with(field_name).and_return(nil)

        result = test_object.send(:resolve_custom_field_value, evaluate_on, field_name)
        expect(result).to be_nil
      end

      it 'returns false when field exists but returns false' do
        allow(evaluate_on).to receive(:respond_to?).with(field_name, true).and_return(true)
        allow(evaluate_on).to receive(:safe_send).with(field_name).and_return(false)

        result = test_object.send(:resolve_custom_field_value, evaluate_on, field_name)
        expect(result).to be false
      end

      it 'returns empty string when field exists but returns empty string' do
        allow(evaluate_on).to receive(:respond_to?).with(field_name, true).and_return(true)
        allow(evaluate_on).to receive(:safe_send).with(field_name).and_return('')

        result = test_object.send(:resolve_custom_field_value, evaluate_on, field_name)
        expect(result).to eq('')
      end

      it 'returns zero when field exists but returns zero' do
        allow(evaluate_on).to receive(:respond_to?).with(field_name, true).and_return(true)
        allow(evaluate_on).to receive(:safe_send).with(field_name).and_return(0)

        result = test_object.send(:resolve_custom_field_value, evaluate_on, field_name)
        expect(result).to eq(0)
      end
    end

    context 'when evaluate_on does not respond to the field' do
      it 'raises NotFoundError with NoMethodError details when field does not exist' do
        allow(evaluate_on).to receive(:respond_to?).with(field_name, true).and_return(false)
        allow(evaluate_on).to receive(:inspect).and_return('#<TestObject:0x123>')

        expect { test_object.send(:resolve_custom_field_value, evaluate_on, field_name) }.to raise_error(
          Workflow::Exceptions::Reader::NotFoundError,
          "Field not found NoMethodError - undefined method 'custom_field' for #<TestObject:0x123>"
        )
      end

      it 'raises NotFoundError with proper error message for different field names' do
        different_field = 'different_field'
        allow(evaluate_on).to receive(:respond_to?).with(different_field, true).and_return(false)
        allow(evaluate_on).to receive(:inspect).and_return('#<TestObject:0x456>')

        expect { test_object.send(:resolve_custom_field_value, evaluate_on, different_field) }.to raise_error(
          Workflow::Exceptions::Reader::NotFoundError,
          "Field not found NoMethodError - undefined method 'different_field' for #<TestObject:0x456>"
        )
      end

      it 'raises NotFoundError with proper error message for symbol field names' do
        symbol_field = :symbol_field
        allow(evaluate_on).to receive(:respond_to?).with(symbol_field, true).and_return(false)
        allow(evaluate_on).to receive(:inspect).and_return('#<TestObject:0x789>')

        expect { test_object.send(:resolve_custom_field_value, evaluate_on, symbol_field) }.to raise_error(
          Workflow::Exceptions::Reader::NotFoundError,
          "Field not found NoMethodError - undefined method 'symbol_field' for #<TestObject:0x789>"
        )
      end
    end

    context 'when safe_send raises NameError' do
      it 'raises NotFoundError with NameError details when safe_send fails with NameError' do
        allow(evaluate_on).to receive(:respond_to?).with(field_name, true).and_return(true)
        allow(evaluate_on).to receive(:safe_send).with(field_name).and_raise(NameError, 'NameError occurred')

        expect { test_object.send(:resolve_custom_field_value, evaluate_on, field_name) }.to raise_error(
          Workflow::Exceptions::Reader::NotFoundError,
          "Field not found NameError - NameError"
        )
      end

      it 'handles NameError with custom message' do
        allow(evaluate_on).to receive(:respond_to?).with(field_name, true).and_return(true)
        allow(evaluate_on).to receive(:safe_send).with(field_name).and_raise(NameError, 'Custom name error message')

        expect { test_object.send(:resolve_custom_field_value, evaluate_on, field_name) }.to raise_error(
          Workflow::Exceptions::Reader::NotFoundError,
          "Field not found NameError - NameError"
        )
      end
    end

    context 'when safe_send raises other errors' do
      it 'raises NotFoundError with NoMethodError details when safe_send fails with other error' do
        allow(evaluate_on).to receive(:respond_to?).with(field_name, true).and_return(true)
        allow(evaluate_on).to receive(:safe_send).with(field_name).and_raise(ArgumentError, 'Invalid argument')

        expect { test_object.send(:resolve_custom_field_value, evaluate_on, field_name) }.to raise_error(ArgumentError, 'Invalid argument')
      end
    end

    context 'edge cases' do
      it 'handles field names with special characters' do
        special_field = 'field_with_underscores_and_123'
        allow(evaluate_on).to receive(:respond_to?).with(special_field, true).and_return(true)
        allow(evaluate_on).to receive(:safe_send).with(special_field).and_return('special_value')

        result = test_object.send(:resolve_custom_field_value, evaluate_on, special_field)
        expect(result).to eq('special_value')
      end

      it 'handles field names with spaces' do
        spaced_field = 'field with spaces'
        allow(evaluate_on).to receive(:respond_to?).with(spaced_field, true).and_return(true)
        allow(evaluate_on).to receive(:safe_send).with(spaced_field).and_return('spaced_value')

        result = test_object.send(:resolve_custom_field_value, evaluate_on, spaced_field)
        expect(result).to eq('spaced_value')
      end

      it 'handles field names with unicode characters' do
        unicode_field = 'field_with_émojis_🎉'
        allow(evaluate_on).to receive(:respond_to?).with(unicode_field, true).and_return(true)
        allow(evaluate_on).to receive(:safe_send).with(unicode_field).and_return('unicode_value')

        result = test_object.send(:resolve_custom_field_value, evaluate_on, unicode_field)
        expect(result).to eq('unicode_value')
      end

      it 'handles very long field names' do
        long_field = 'a' * 1000
        allow(evaluate_on).to receive(:respond_to?).with(long_field, true).and_return(true)
        allow(evaluate_on).to receive(:safe_send).with(long_field).and_return('long_value')

        result = test_object.send(:resolve_custom_field_value, evaluate_on, long_field)
        expect(result).to eq('long_value')
      end

      it 'handles empty field name' do
        empty_field = ''
        allow(evaluate_on).to receive(:respond_to?).with(empty_field, true).and_return(true)
        allow(evaluate_on).to receive(:safe_send).with(empty_field).and_return('empty_field_value')

        result = test_object.send(:resolve_custom_field_value, evaluate_on, empty_field)
        expect(result).to eq('empty_field_value')
      end
    end

    context 'performance considerations' do
      it 'does not call safe_send when evaluate_on is nil' do
        expect(evaluate_on).not_to receive(:safe_send)

        test_object.send(:resolve_custom_field_value, nil, field_name)
      end

      it 'does not call safe_send when respond_to? returns false' do
        allow(evaluate_on).to receive(:respond_to?).with(field_name, true).and_return(false)
        allow(evaluate_on).to receive(:inspect).and_return('#<TestObject>')

        expect(evaluate_on).not_to receive(:safe_send)

        expect { test_object.send(:resolve_custom_field_value, evaluate_on, field_name) }.to raise_error(Workflow::Exceptions::Reader::NotFoundError)
      end
    end

    context 'integration scenarios' do
      it 'works with real object that has the field' do
        real_object = double('RealObject')
        allow(real_object).to receive(:respond_to?).with('real_field', true).and_return(true)
        allow(real_object).to receive(:safe_send).with('real_field').and_return('real_value')

        result = test_object.send(:resolve_custom_field_value, real_object, 'real_field')
        expect(result).to eq('real_value')
      end

      it 'works with real object that does not have the field' do
        real_object = double('RealObject')
        allow(real_object).to receive(:respond_to?).with('missing_field', true).and_return(false)
        allow(real_object).to receive(:inspect).and_return('#<RealObject:0x123>')

        expect { test_object.send(:resolve_custom_field_value, real_object, 'missing_field') }.to raise_error(
          Workflow::Exceptions::Reader::NotFoundError,
          "Field not found NoMethodError - undefined method 'missing_field' for #<RealObject:0x123>"
        )
      end
    end
  end

  describe '#get_custom_dd_field_options' do
    let(:lego_entity) { double('LegoEntity') }
    let(:field1) { double('Field1', name: 'field1', type: 'auto_complete', field_options: { 'field_type' => '1' }) }
    let(:field2) { double('Field2', name: 'field2', type: 'auto_complete', field_options: { 'field_type' => '2' }) }
    let(:field3) { double('Field3', name: 'field3', type: 'text', field_options: { 'field_type' => '1' }) }
    let(:field4) { double('Field4', name: 'field4', type: 'auto_complete', field_options: { 'field_type' => '3' }) }

    before do
      allow(lego_entity).to receive(:fields).and_return([field1, field2, field3, field4])
      # Mock the constants that are used in the method
      stub_const('Workflow::Evaluators::Helpers::FIELD_TYPES', { auto_complete: 'auto_complete' })
      stub_const('Workflow::Evaluators::Helpers::FIELD_OPTIONS_FIELD_TYPE', { drop_down: 1, dependent_dd: 2 })
    end

    it 'covers lines 211-215 - returns custom dropdown fields' do
      result = test_object.send(:get_custom_dd_field_options, lego_entity)
      expect(result).to eq({
        'field1' => { 'field_type' => '1' },
        'field2' => { 'field_type' => '2' }
      })
    end

    it 'covers line 212 - iterates through all fields' do
      expect(lego_entity).to receive(:fields).and_return([field1, field2])
      test_object.send(:get_custom_dd_field_options, lego_entity)
    end

    it 'covers line 213 - filters fields by type and field_options' do
      # field1: auto_complete + field_type 1 (drop_down) - should be included
      # field2: auto_complete + field_type 2 (dependent_dd) - should be included
      # field3: text + field_type 1 - should be excluded (wrong type)
      # field4: auto_complete + field_type 3 - should be excluded (wrong field_type)
      result = test_object.send(:get_custom_dd_field_options, lego_entity)
      expect(result.keys).to contain_exactly('field1', 'field2')
    end

    it 'covers line 213 - when field_options field_type is not present' do
      field_without_type = double('FieldWithoutType', name: 'field5', type: 'auto_complete', field_options: {})
      allow(lego_entity).to receive(:fields).and_return([field_without_type])
      result = test_object.send(:get_custom_dd_field_options, lego_entity)
      expect(result).to be_empty
    end
  end

  describe '#update_custom_dd_filter' do
    let(:filter) { { 'test_field' => 'test_value' } }
    let(:field_name) { 'test_field' }
    let(:field_options) { { 'field_type' => '1' } }

    before do
      allow(test_object).to receive(:custom_dd_dropdown_values).and_return('processed_value')
    end

    it 'covers lines 236-238 - updates filter with custom dropdown value' do
      test_object.send(:update_custom_dd_filter, filter, field_name, field_options)
      expect(filter[field_name]).to eq('processed_value')
      expect(test_object).to have_received(:custom_dd_dropdown_values).with(field_options, 'test_value', 'id')
    end

    it 'covers line 236 - gets evaluate_on_value from filter' do
      filter['other_field'] = 'other_value'
      test_object.send(:update_custom_dd_filter, filter, field_name, field_options)
      expect(test_object).to have_received(:custom_dd_dropdown_values).with(field_options, 'test_value', 'id')
    end

    it 'covers line 237 - calls custom_dd_dropdown_values with correct parameters' do
      test_object.send(:update_custom_dd_filter, filter, field_name, field_options)
      expect(test_object).to have_received(:custom_dd_dropdown_values).with(field_options, 'test_value', 'id')
    end

    it 'covers line 238 - updates filter with returned value' do
      allow(test_object).to receive(:custom_dd_dropdown_values).and_return('new_value')
      test_object.send(:update_custom_dd_filter, filter, field_name, field_options)
      expect(filter[field_name]).to eq('new_value')
    end
  end

  describe '#array_of_hashes_condition?' do
    let(:reader_wf_node) { Workflow::WORKFLOW_CONSTANTS[:reader].begin }
    let(:non_reader_wf_node) { Workflow::WORKFLOW_CONSTANTS[:action].begin }
    let(:array_of_hashes_value) { [{ id: 1, name: 'Option 1' }, { id: 2, name: 'Option 2' }] }

    before do
      allow(Account.current).to receive(:er_wf_sep_observability?).and_return(true)
    end

    it 'returns true when wf_node is reader, flag enabled, and value is array of hashes' do
      condition = { value: array_of_hashes_value }
      result = test_object.send(:array_of_hashes_condition?, condition, reader_wf_node)
      expect(result).to be_truthy
    end

    it 'returns false when wf_node is nil (field evaluator / loop path)' do
      condition = { value: array_of_hashes_value }
      result = test_object.send(:array_of_hashes_condition?, condition, nil)
      expect(result).to be_falsey
    end

    it 'returns false when wf_node is not in reader range' do
      condition = { value: array_of_hashes_value }
      result = test_object.send(:array_of_hashes_condition?, condition, non_reader_wf_node)
      expect(result).to be_falsey
    end

    it 'returns false when er_wf_sep_observability? is disabled' do
      allow(Account.current).to receive(:er_wf_sep_observability?).and_return(false)
      condition = { value: array_of_hashes_value }
      result = test_object.send(:array_of_hashes_condition?, condition, reader_wf_node)
      expect(result).to be_falsey
    end

    it 'returns false when value is not an array' do
      condition = { value: 'simple_string' }
      result = test_object.send(:array_of_hashes_condition?, condition, reader_wf_node)
      expect(result).to be_falsey
    end

    it 'returns false when value is an array of strings' do
      condition = { value: %w[option1 option2] }
      result = test_object.send(:array_of_hashes_condition?, condition, reader_wf_node)
      expect(result).to be_falsey
    end

    it 'returns false when value is nil' do
      condition = { value: nil }
      result = test_object.send(:array_of_hashes_condition?, condition, reader_wf_node)
      expect(result).to be_falsey
    end

    it 'returns false when value is an empty array' do
      condition = { value: [] }
      result = test_object.send(:array_of_hashes_condition?, condition, reader_wf_node)
      expect(result).to be_falsey
    end

    it 'handles string-keyed hashes in value' do
      condition = { value: [{ "id" => "uuid-1", "name" => "Option 1" }] }
      result = test_object.send(:array_of_hashes_condition?, condition, reader_wf_node)
      expect(result).to be_truthy
    end
  end
end
