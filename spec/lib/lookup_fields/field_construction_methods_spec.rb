# frozen_string_literal: true
require 'spec_helper'

RSpec.describe LookupFields::FieldConstructionMethods do
  include LookupFields::FieldConstructionMethods
  include Catalog::ItemHelper

  context 'validate lookup field creation' do
    before_all do
      @category = create_service_category
      @item = create_service_item(@category.id)
    end

    let(:department_obj_1) { @account.departments.sample }
    let(:department_obj_2) { @account.departments.sample }

    it 'should validate lookup field with edit action for item' do
      lookup_field_id = appened_lookup_field(@item, department_obj_1.id)
      param_obj = { fields: [create_valid_lookup_field_with_conditions(department_condition: department_obj_2.id, action: 'edit', lookup_field_id: lookup_field_id)] }
      response = validate_lookup_field_creation(param_obj, @item)
      expect(response).to eq(true)
    end
    it 'should validate lookup field with edit action for item' do
      param_obj = { fields: [create_valid_lookup_field_with_conditions_hash(department_condition: department_obj_2.id)] }
      response = validate_lookup_field_creation(param_obj, @item)
      expect(response).to eq(true)
    end

    it 'returns true on validating lookup field when conditions are valid for ITAM asset' do
      allow_any_instance_of(Account).to receive(:itam_powered_from_device42?).and_return(true)
      param_obj = { fields: [create_itam_lookup_field_with_valid_conditions_hash(department_condition: department_obj_2.id)] }
      response = validate_lookup_field_creation(param_obj, @item)
      expect(response).to eq(true)
    end

    it 'returns false on validating lookup field when conditions are invalid for ITAM asset' do
      allow_any_instance_of(Account).to receive(:itam_powered_from_device42?).and_return(true)
      param_obj = { fields: [create_itam_lookup_field_with_invalid_conditions_hash(department_condition: department_obj_2.id)] }
      response = validate_lookup_field_creation(param_obj, @item)
      expect(response).to eq(false)
    end

    it 'returns false on validating lookup field when operator is unsupported for ITAM asset' do
      allow_any_instance_of(Account).to receive(:itam_powered_from_device42?).and_return(true)
      param_obj = { fields: [create_itam_lookup_field_with_valid_conditions_hash(department_condition: department_obj_2.id, operator: 'equal to')] }
      response = validate_lookup_field_creation(param_obj, @item)
      expect(response).to eq(false)
    end

    it 'returns false when filters is nil' do
      allow_any_instance_of(Account).to receive(:itam_powered_from_device42?).and_return(false)
      param_obj = { fields: [create_itam_lookup_field_with_valid_conditions_hash(department_condition: department_obj_2.id)] }
      response = validate_lookup_field_creation(param_obj, @item)
      expect(response).to eq(true)
    end
  end

  context 'sanitize_reference_conditions* helpers' do
    describe '#sanitize_reference_conditions_for' do
      it 'does nothing when field is not a lookup field' do
        field = { type: 'text' }.with_indifferent_access
        allow(Catalog::ItemFormField).to receive(:lookup_field_check).with('text').and_return(false)

        expect { send(:sanitize_reference_conditions_for, field) }.not_to raise_error
        expect(field[:reference]).to be_nil
      end

      it 'does nothing when reference is blank' do
        field = { type: 'custom_lookup', reference: nil }.with_indifferent_access
        allow(Catalog::ItemFormField).to receive(:lookup_field_check).with('custom_lookup').and_return(true)

        expect { send(:sanitize_reference_conditions_for, field) }.not_to raise_error
        expect(field[:reference]).to be_nil
      end

      it 'serializes non-string reference conditions' do
        field = {
          type: 'custom_lookup',
          reference: { 'field_options' => { 'conditions' => [{ 'name' => 'department_id', 'operator' => 'is', 'value' => 1 }] } }
        }.with_indifferent_access
        allow(Catalog::ItemFormField).to receive(:lookup_field_check).with('custom_lookup').and_return(true)

        send(:sanitize_reference_conditions_for, field)
        expect(field.dig(:reference, 'field_options', 'conditions')).to be_a(String)
      end
    end

    describe '#sanitize_reference_conditions' do
      it 'returns when field_options missing' do
        field = { 'reference' => {} }.with_indifferent_access
        expect { send(:sanitize_reference_conditions, field) }.not_to raise_error
        expect(field['reference']['field_options']).to be_nil
      end

      it 'returns when conditions is nil' do
        field = { 'reference' => { 'field_options' => { 'conditions' => nil } } }.with_indifferent_access
        send(:sanitize_reference_conditions, field)
        expect(field.dig('reference', 'field_options', 'conditions')).to be_nil
      end

      it 'returns when conditions is already a String' do
        field = { 'reference' => { 'field_options' => { 'conditions' => '[]' } } }.with_indifferent_access
        send(:sanitize_reference_conditions, field)
        expect(field.dig('reference', 'field_options', 'conditions')).to eq('[]')
      end

      it 'serializes Array conditions to JSON string' do
        conditions = [{ 'name' => 'department_id', 'operator' => 'is', 'value' => 1 }]
        field = { 'reference' => { 'field_options' => { 'conditions' => conditions } } }.with_indifferent_access
        send(:sanitize_reference_conditions, field)
        expect(field.dig('reference', 'field_options', 'conditions')).to eq(conditions.to_json)
      end

      it 'serializes Hash conditions to JSON string' do
        conditions = { 'filters' => [{ 'name' => 'location_id', 'operator' => 'is', 'value' => 2 }] }
        field = { 'reference' => { 'field_options' => { 'conditions' => conditions } } }.with_indifferent_access
        send(:sanitize_reference_conditions, field)
        expect(field.dig('reference', 'field_options', 'conditions')).to eq(conditions.to_json)
      end
    end
  end

  context 'section reference lookup field sanitization' do
    let(:section_field) do
      {
        field_options: { isSection: 'true' },
        fields: [nested_lookup_field]
      }.with_indifferent_access
    end

    before do
      allow(Catalog::ItemFormField).to receive(:lookup_field_check).and_return(false)
      # Only nested fields should be treated as lookup fields
      allow(Catalog::ItemFormField).to receive(:lookup_field_check).with(nested_lookup_field[:type]).and_return(true)
    end

    context 'when nested lookup has array conditions' do
      let(:nested_lookup_field) do
        {
          type: 'custom_lookup',
          reference: { 'field_options' => { 'conditions' => [{ 'name' => 'department_id', 'operator' => 'is', 'value' => 1 }] } }
        }.with_indifferent_access
      end

      it 'serializes reference conditions to JSON string' do
        param_obj = { fields: [section_field] }
        expect(validate_lookup_field_creation(param_obj)).to eq(true)
        expect(nested_lookup_field.dig(:reference, 'field_options', 'conditions')).to be_a(String)
      end
    end

    context 'when nested lookup has hash conditions' do
      let(:nested_lookup_field) do
        {
          type: 'custom_lookup',
          reference: { 'field_options' => { 'conditions' => { 'filters' => [{ 'name' => 'location_id', 'operator' => 'is', 'value' => 2 }] } } }
        }.with_indifferent_access
      end

      it 'serializes reference conditions hash to JSON string' do
        param_obj = { fields: [section_field] }
        expect(validate_lookup_field_creation(param_obj)).to eq(true)
        expect(nested_lookup_field.dig(:reference, 'field_options', 'conditions')).to be_a(String)
      end
    end

    context 'when nested lookup has string conditions' do
      let(:nested_lookup_field) do
        {
          type: 'custom_lookup',
          reference: { 'field_options' => { 'conditions' => '[{"name":"department_id","operator":"is","value":1}]' } }
        }.with_indifferent_access
      end

      it 'does not modify already serialized conditions' do
        original = nested_lookup_field.dig(:reference, 'field_options', 'conditions').dup
        param_obj = { fields: [section_field] }
        expect(validate_lookup_field_creation(param_obj)).to eq(true)
        expect(nested_lookup_field.dig(:reference, 'field_options', 'conditions')).to eq(original)
      end
    end

    context 'when nested lookup has nil conditions' do
      let(:nested_lookup_field) do
        {
          type: 'custom_lookup',
          reference: { 'field_options' => { 'conditions' => nil } }
        }.with_indifferent_access
      end

      it 'leaves conditions as nil' do
        param_obj = { fields: [section_field] }
        expect(validate_lookup_field_creation(param_obj)).to eq(true)
        expect(nested_lookup_field.dig(:reference, 'field_options', 'conditions')).to be_nil
      end
    end
  end

  describe '#add_lookup_link' do
    it 'sets ITAM link when data_source is an ITAM data_source id' do
      field = {
        'type' => 'custom_lookup',
        'field_options' => { 'data_source' => 10 }
      }.with_indifferent_access
      add_lookup_link(field)
      expect(field.dig('field_options', 'link')).to eq(LookupFields::Constants::ITAM_LINK_BY_DATA_SOURCE_ID['10'])
    end

    it 'sets default lookup link when data_source is not an ITAM data_source id' do
      field = {
        'type' => 'custom_lookup',
        'field_options' => { 'data_source' => 1 }
      }.with_indifferent_access
      add_lookup_link(field)
      expect(field.dig('field_options', 'link')).to eq(LookupFields::Constants::LOOKUP_LINK)
    end
  end
end
