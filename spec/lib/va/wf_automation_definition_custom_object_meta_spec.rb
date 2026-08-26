# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Va::WfAutomationDefinition, type: :unit do
  let(:wf_automation_obj) { Object.new.extend(Va::WfAutomationDefinition, Itil::BusinessObject::Fields) }

  describe 'add_custom_object_meta_data' do
    context 'fetch_custom_objects_record_values' do
      let(:type) { :all }
      let(:field_name_to_bo_id) { {} }
      let(:relationship_field) do
        double('Field', type: "RELATIONSHIP", name: 'lookup', field_options: { 'custom_object_id' => '1001' })
      end
      let(:relationship_field_two) do
        double('Field', type: "RELATIONSHIP", name: 'sim', field_options: { 'custom_object_id' => '1002' })
      end

      let(:field_without_bo_id) do
        field = double('Field', type: "RELATIONSHIP", name: 'missing_bo')
        allow(field).to receive(:field_options).and_return({})
        field
      end

      let(:field_without_options) do
        field = double('Field', type: "RELATIONSHIP", name: 'no_options')
        allow(field).to receive(:field_options).and_return(nil)
        field
      end

      let(:field_without_method) do
        double('FieldWithoutMethod', type: "RELATIONSHIP", name: 'no_method')
      end

      let(:non_relationship_field) { double('Field', type: "TEXT", name: 'cf_text', field_options: {}) }
      let(:lego_entity) { double('LegoEntity', fields: [relationship_field, relationship_field_two, field_without_bo_id, field_without_options, field_without_method, non_relationship_field]) }
      let(:filter_hash) do
        {
          evaluate_on: 662174288,
          evaluate_type: 'custom_objects',
          return_type: 1,
          sort_by: 'bo_updated_at',
          order_by: 'DESC',
          label_id: '1',
          all: [
            { name: 'lookup', operator: 'is', value: '1', lookup_type: 'custom_objects' },
            { name: 'sim', operator: 'is', value: '1', lookup_type: 'custom_objects' },
            { name: 'textLabel', operator: 'is', value: '1'},
          ]
        }
      end

      it 'returns empty hash when lego entity is missing', :aggregate_failures do
        allow(wf_automation_obj).to receive(:load_bo).with(662174288).and_return(nil)
        expect(wf_automation_obj).not_to receive(:populate_relationship_field_map)
        expect(wf_automation_obj).not_to receive(:extract_custom_object_values)

        result = wf_automation_obj.send(:fetch_custom_objects_record_values, type, filter_hash, field_name_to_bo_id)
        expect(result).to eq({})
        expect(field_name_to_bo_id).to eq({})
      end

      it 'maps relationship fields, extracts lookup values, and skips filter elements without a mapped bo_id', :aggregate_failures do
        allow(wf_automation_obj).to receive(:load_bo).with(662174288).and_return(lego_entity)
        filter_hash[:all] << { name: 'missing_bo', operator: 'is', value: '1', lookup_type: 'custom_objects' }

        result = wf_automation_obj.send(:fetch_custom_objects_record_values, type, filter_hash, field_name_to_bo_id)

        expect(field_name_to_bo_id).to eq({ 'lookup' => '1001', 'sim' => '1002' })
        expect(result).to eq({ '1001' => [1], '1002' => [1] })
      end
    end

    context 'check meta data added for the custom object' do
      let(:type) { :all }
      let(:field_name_to_bo_id) { { 'lookup' => '1001', 'sim' => '1002', 'ignored' => '1003' } }
      let(:meta_hsh) do
        {
          custom_objects_meta: {
            '1001' => { '1' => 'Lookup Label' },
            '1002' => { '1' => 'Sim Label' }
          }
        }
      end
      let(:filter_hash) do
        {
          all: [
            { name: 'lookup', operator: 'is', value: '1', lookup_type: 'custom_objects' },
            { name: 'sim', operator: 'is', value: '1', lookup_type: 'custom_objects' },
            { name: 'ignored', operator: 'is', value: '1', lookup_type: 'custom_objects' },
            { name: 'sample', operator: 'is', value: '1', lookup_type: 'custom_objects' },
            { name: 'other', operator: 'is', value: '1', lookup_type: 'other' }
          ],
          meta_data: {}
        }
      end

      it 'adds custom object metadata for matching fields and omits when bo_id missing or lookup_type not custom_objects', :aggregate_failures do
        wf_automation_obj.send(:add_meta_data_for_custom_objects, filter_hash, type, meta_hsh, field_name_to_bo_id)

        expect(filter_hash[:meta_data]).to eq(
          lookup: { '1' => 'Lookup Label' },
          sim: { '1' => 'Sim Label' }
        )
        expect(filter_hash[:meta_data]).not_to have_key(:ignored)
        expect(filter_hash[:meta_data]).not_to have_key(:other)
      end
    end
  end

  describe '#meta_values' do
    let(:filter_hash) do
      {
        all: [
          { name: 'lookup', operator: 'is', value: '1', lookup_type: 'custom_objects' },
          { name: 'sim', operator: 'is', value: '1', lookup_type: 'custom_objects' },
          { name: 'textLabel', operator: 'is', value: '1' }
        ],
        meta_data: {}
      }
    end

    it 'adds custom_objects meta when records are present' do
      custom_objects_record_value = { '1001' => [1] }
      custom_objects_meta = { '1001' => { '1' => 'Label' } }

      allow(wf_automation_obj).to receive(:current_account).and_return(double('Account'))
      allow(wf_automation_obj).to receive(:meta_attr).and_return({})
      allow(wf_automation_obj).to receive(:custom_object_meta_attr).and_return({})
      allow(wf_automation_obj).to receive(:fetch_custom_objects_record_values).and_return(custom_objects_record_value)
      allow(wf_automation_obj).to receive(:fetch_choices_for_multiple_custom_objects).and_return(custom_objects_meta)
      allow(wf_automation_obj).to receive(:add_meta_data_to_filter_hash)
      allow(wf_automation_obj).to receive(:add_meta_data_for_custom_objects)

      wf_automation_obj.send(:meta_values, filter_hash, :reader)
      expect(wf_automation_obj).to have_received(:fetch_choices_for_multiple_custom_objects)
    end

    it 'does not add custom_objects meta when records are empty' do
      allow(wf_automation_obj).to receive(:current_account).and_return(double('Account'))
      allow(wf_automation_obj).to receive(:meta_attr).and_return({})
      allow(wf_automation_obj).to receive(:custom_object_meta_attr).and_return({})
      allow(wf_automation_obj).to receive(:fetch_custom_objects_record_values).and_return({})
      allow(wf_automation_obj).to receive(:fetch_choices_for_multiple_custom_objects).and_return({})
      allow(wf_automation_obj).to receive(:add_meta_data_to_filter_hash)
      allow(wf_automation_obj).to receive(:add_meta_data_for_custom_objects)

      wf_automation_obj.send(:meta_values, filter_hash, :reader)

      expect(wf_automation_obj).not_to have_received(:fetch_choices_for_multiple_custom_objects)
      expect(wf_automation_obj).not_to have_received(:add_meta_data_for_custom_objects)
    end
  end

  describe '#custom_object_lookup?' do
    it 'returns false when lookup_type is missing' do
      result = wf_automation_obj.send(:custom_object_lookup?, { name: 'as', operator: 'is', value: 'dfrf' })
      expect(result).to be(false)
    end
  end
end
