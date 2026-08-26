# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Workflow::ReaderNodeFieldsUtil, type: :unit do
  let(:test_object) { Object.new.extend(Workflow::ReaderNodeFieldsUtil) }

  before do
    test_object.instance_variable_set(:@reader_field_context, {})
  end

  # =============================================================================
  # READER NODE FIELDS UTIL TESTS FOR PR #33162
  # =============================================================================

  describe '#reader_field_type' do
    it 'should determine the field type for a reader node' do
      test_object.instance_variable_set(:@reader_field_context, { 'type' => 'text' })
      result = test_object.send(:reader_field_type)
      expect(result).to eq('custom_text')
    end

    it 'should handle nil field data' do
      test_object.instance_variable_set(:@reader_field_context, {})
      result = test_object.send(:reader_field_type)
      expect(result).to be_nil
    end

    it 'should handle field data without field_type' do
      test_object.instance_variable_set(:@reader_field_context, { 'other_field' => 'value' })
      result = test_object.send(:reader_field_type)
      expect(result).to be_nil
    end
  end

  describe '#reader_nested_fields' do
    it 'should process nested fields for dependent dropdowns' do
      test_object.instance_variable_set(:@reader_field_context, {
        'fields' => [
          { 'name' => 'parent_field', 'label' => 'Parent', 'position' => 1 },
          { 'name' => 'child_field', 'label' => 'Child', 'position' => 2 }
        ]
      })
      allow(test_object).to receive(:reader_dependent_field?).and_return(true)

      result = test_object.send(:reader_nested_fields)
      expect(result).to be_a(Hash)
      expect(result).to have_key('subcategory')
    end

    it 'should handle field data without nested fields' do
      test_object.instance_variable_set(:@reader_field_context, { 'type' => 'text' })
      allow(test_object).to receive(:reader_dependent_field?).and_return(false)

      result = test_object.send(:reader_nested_fields)
      expect(result).to be_nil
    end
  end

  describe '#reader_field_choices' do
    it 'should determine choices for reader fields' do
      test_object.instance_variable_set(:@reader_field_context, {
        'choices' => ['Option 1', 'Option 2', 'Option 3']
      })
      allow(test_object).to receive(:reader_lookup_field?).and_return(false)
      allow(test_object).to receive(:format_reader_field_choices).and_return(['Option 1', 'Option 2'])

      result = test_object.send(:reader_field_choices)
      expect(result).to be_an(Array)
    end

    it 'should handle field data without choices' do
      test_object.instance_variable_set(:@reader_field_context, { 'type' => 'text' })
      allow(test_object).to receive(:reader_lookup_field?).and_return(false)
      allow(test_object).to receive(:format_reader_field_choices).and_return([])

      result = test_object.send(:reader_field_choices)
      expect(result).to eq([])
    end
  end

  describe '#format_reader_field_choices' do
    it 'should format reader field choices including nested options' do
      choices = ['Option 1', 'Option 2']
      allow(test_object).to receive(:reader_dependent_field?).and_return(false)

      result = test_object.send(:format_reader_field_choices, choices)
      expect(result).to be_an(Array)
    end

    it 'should handle empty choices and nested fields' do
      allow(test_object).to receive(:reader_dependent_field?).and_return(false)

      result = test_object.send(:format_reader_field_choices, [])
      expect(result).to eq([])
    end
  end

  describe '#flatten_reader_field_locations_choices' do
    it 'should flatten hierarchical location choices' do
      location_choices = [
        { metadata: { id: 1, name: 'Location 1' }, children: [{ metadata: { id: 2, name: 'Sub Location 1' } }] },
        { metadata: { id: 3, name: 'Location 2' } }
      ]

      result = test_object.send(:flatten_reader_field_locations_choices, location_choices)
      expect(result).to be_an(Array)
      expect(result.length).to be >= 2
    end

    it 'should handle flat location choices' do
      location_choices = [
        { metadata: { id: 1, name: 'Location 1' } },
        { metadata: { id: 2, name: 'Location 2' } }
      ]

      result = test_object.send(:flatten_reader_field_locations_choices, location_choices)
      expect(result).to be_an(Array)
      expect(result.length).to eq(2)
    end
  end

  describe '#reader_lookup_field?' do
    it 'should check if a reader field is a lookup field' do
      allow(test_object).to receive(:reader_field_type_as_integer).and_return(1)
      allow(test_object).to receive(:id_value_asset_field?).and_return(false)

      result = test_object.send(:reader_lookup_field?)
      expect(result).to be true
    end

    it 'should return false for non-lookup fields' do
      allow(test_object).to receive(:reader_field_type_as_integer).and_return(0)
      allow(test_object).to receive(:id_value_asset_field?).and_return(false)

      result = test_object.send(:reader_lookup_field?)
      expect(result).to be false
    end
  end

  describe '#reader_dropdown_field?' do
    it 'should check if a reader field is a dropdown field' do
      allow(test_object).to receive(:reader_field_type_as_integer).and_return(2)

      result = test_object.send(:reader_dropdown_field?)
      expect(result).to be true
    end

    it 'should return false for non-dropdown fields' do
      allow(test_object).to receive(:reader_field_type_as_integer).and_return(0)

      result = test_object.send(:reader_dropdown_field?)
      expect(result).to be false
    end
  end

  describe '#reader_dependent_field?' do
    it 'should check if a reader field is a dependent dropdown' do
      allow(test_object).to receive(:reader_field_type_as_integer).and_return(3)

      result = test_object.send(:reader_dependent_field?)
      expect(result).to be true
    end

    it 'should return false for non-dependent fields' do
      allow(test_object).to receive(:reader_field_type_as_integer).and_return(0)

      result = test_object.send(:reader_dependent_field?)
      expect(result).to be false
    end
  end

  describe '#reader_user_lookup_field?' do
    it 'should check if a reader field is a user lookup field' do
      allow(test_object).to receive(:reader_field_source_name).and_return('requester')

      result = test_object.send(:reader_user_lookup_field?)
      expect(result).to be true
    end

    it 'should return false for non-user lookup fields' do
      allow(test_object).to receive(:reader_field_source_name).and_return('other')

      result = test_object.send(:reader_user_lookup_field?)
      expect(result).to be false
    end
  end

  describe '#reader_field_source_name' do
    it 'should retrieve the source name for a reader field' do
      test_object.instance_variable_set(:@reader_field_context, {
        'field_options' => { 'source_id' => 123, 'field_type' => 'custom' }
      })
      allow(test_object).to receive(:source_name).and_return('test_source')

      result = test_object.send(:reader_field_source_name)
      expect(result).to eq('test_source')
    end

    it 'should handle field data without source name' do
      test_object.instance_variable_set(:@reader_field_context, { 'type' => 'text' })
      allow(test_object).to receive(:source_name).and_return(nil)

      result = test_object.send(:reader_field_source_name)
      expect(result).to be_nil
    end
  end

  describe '#reader_field_type_as_integer' do
    it 'should convert reader field type to an integer' do
      test_object.instance_variable_set(:@reader_field_context, {
        'field_options' => { 'field_type' => '5' }
      })

      result = test_object.send(:reader_field_type_as_integer)
      expect(result).to eq(5)
    end

    it 'should handle unknown field types' do
      test_object.instance_variable_set(:@reader_field_context, {
        'field_options' => { 'field_type' => nil }
      })

      result = test_object.send(:reader_field_type_as_integer)
      expect(result).to be_nil
    end
  end

  describe '#treat_as_dropdown?' do
    it 'should determine if a field should be treated as a dropdown' do
      allow(test_object).to receive(:reader_field_source_name).and_return('location')
      allow(test_object).to receive(:id_value_asset_field?).and_return(false)

      result = test_object.send(:treat_as_dropdown?)
      expect(result).to be true
    end

    it 'should return false for non-dropdown fields' do
      allow(test_object).to receive(:reader_field_source_name).and_return('other')
      allow(test_object).to receive(:id_value_asset_field?).and_return(false)

      result = test_object.send(:treat_as_dropdown?)
      expect(result).to be false
    end
  end

  describe '#id_value_asset_field?' do
    it 'should check if it is an asset field with an ID value' do
      test_object.instance_variable_set(:@is_asset_reader_field, true)
      test_object.instance_variable_set(:@reader_field_context, { 'id' => 'asset_id_field' })
      stub_const('Workflow::ReaderNodeFieldsUtil::ASSET_FIELDS_WITH_ID_VALUE', ['asset_id_field'])

      result = test_object.send(:id_value_asset_field?)
      expect(result).to be true
    end

    it 'should return false for non-asset fields' do
      test_object.instance_variable_set(:@is_asset_reader_field, false)

      result = test_object.send(:id_value_asset_field?)
      expect(result).to be false
    end

    it 'should return false for asset fields without ID value type' do
      test_object.instance_variable_set(:@is_asset_reader_field, true)
      test_object.instance_variable_set(:@reader_field_context, { 'id' => 'other_field' })
      stub_const('Workflow::ReaderNodeFieldsUtil::ASSET_FIELDS_WITH_ID_VALUE', ['asset_id_field'])

      result = test_object.send(:id_value_asset_field?)
      expect(result).to be false
    end
  end
end
