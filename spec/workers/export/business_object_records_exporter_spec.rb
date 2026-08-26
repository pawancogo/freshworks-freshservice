# frozen_string_literal: true

require 'spec_helper'

describe Export::BusinessObjectRecordsExporter, type: :worker do
  # Test helper to create an exporter instance with stubbed dependencies
  let(:exporter) do
    # Stub the parent class initialization to avoid full setup
    allow_any_instance_of(Export::Exporter).to receive(:initialize).and_return(nil)
    instance = described_class.allocate
    instance.instance_variable_set(:@look_up_ids, false)
    instance.instance_variable_set(:@lego_entity_id, 'test-entity-id')
    instance.instance_variable_set(:@dropdown_hash, {})
    instance.instance_variable_set(:@nested_field_hash, {})
    instance.instance_variable_set(:@lego_records, [])
    instance
  end

  describe '#fetch_shared_fields_dropdown_value' do
    it 'returns value when UUID matches in dropdown hash' do
      exporter.instance_variable_set(:@dropdown_hash, {
        'shared_dd_field' => [
          { id: 'uuid-1', display_id: 'uuid-1', value: 'First choice' },
          { id: 'uuid-2', display_id: 'uuid-2', value: 'Second choice' },
          { custom_dropdown: true }
        ]
      })
      record = { data: { shared_dd_field: 'uuid-2' } }
      field = double('Field', name: 'shared_dd_field')

      result = exporter.send(:fetch_shared_fields_dropdown_value, record, field)
      expect(result).to eq('Second choice')
    end

    it 'returns nil when UUID does not match' do
      exporter.instance_variable_set(:@dropdown_hash, {
        'shared_dd_field' => [
          { id: 'uuid-1', display_id: 'uuid-1', value: 'First choice' },
          { custom_dropdown: true }
        ]
      })
      record = { data: { shared_dd_field: 'non-existent-uuid' } }
      field = double('Field', name: 'shared_dd_field')

      result = exporter.send(:fetch_shared_fields_dropdown_value, record, field)
      expect(result).to be_nil
    end
  end

  describe '#fetch_dropdown_field_values' do
    let(:shared_field) do
      double('Field', name: 'shared_dd_field',
             field_options: { 'source_id' => '6', 'field_type' => '2' },
             type: 'AUTO_COMPLETE')
    end

    let(:service_item_field) do
      double('Field', name: 'si_dd_field',
             field_options: { 'source_id' => '5', 'field_type' => '2' },
             type: 'AUTO_COMPLETE')
    end

    let(:tpcr_field) do
      double('Field', name: 'tpcr_dd_field',
             field_options: { 'source_id' => '0', 'field_type' => '2' },
             type: 'AUTO_COMPLETE')
    end

    before do
      exporter.instance_variable_set(:@dropdown_hash, {
        'shared_dd_field' => [
          { id: 'uuid-1', display_id: 'uuid-1', value: 'Shared Choice' },
          { custom_dropdown: true }
        ],
        'si_dd_field' => [
          { id: 'si-id-1', value: 'SI Choice' },
          { custom_dropdown: true }
        ],
        'tpcr_dd_field' => [
          { id: 1, display_id: 10, value: 'TPCR Choice' },
          { custom_dropdown: true }
        ]
      })
    end

    it 'routes to fetch_shared_fields_dropdown_value for shared fields' do
      record = { data: { shared_dd_field: 'uuid-1' } }
      expect(exporter).to receive(:fetch_shared_fields_dropdown_value).with(record, shared_field).and_call_original
      result = exporter.send(:fetch_dropdown_field_values, record, shared_field)
      expect(result).to eq('Shared Choice')
    end

    it 'routes to service_item handler for service_item fields' do
      record = { data: { si_dd_field: 'si-id-1' } }
      result = exporter.send(:fetch_dropdown_field_values, record, service_item_field)
      expect(result).to eq('SI Choice')
    end

    it 'routes to fetch_tpcr_dropdown_value for TPCR fields' do
      allow(Account).to receive(:current).and_return(double('Account', co_lookup_field_type?: false))
      record = { data: { tpcr_dd_field: '10' } }
      result = exporter.send(:fetch_dropdown_field_values, record, tpcr_field)
      expect(result).to eq('TPCR Choice')
    end
  end

  describe '#get_dd_field_value' do
    let(:nested_field_values) do
      [
        { id: 'uuid-1', display_id: 'uuid-1', value: 'Category 1', nested_options: [] },
        { id: 'uuid-2', display_id: 'uuid-2', value: 'Category 2', nested_options: [] }
      ]
    end

    let(:tpcr_nested_values) do
      [
        { id: 1, display_id: 10, value: 'TPCR Cat 1', nested_options: [] },
        { id: 2, display_id: 20, value: 'TPCR Cat 2', nested_options: [] }
      ]
    end

    context 'when shared_field_dropdown is true' do
      it 'matches by :id without .to_i conversion' do
        result = exporter.send(:get_dd_field_value, false, 'uuid-1', nested_field_values, true)
        expect(result.length).to eq(1)
        expect(result.first[:value]).to eq('Category 1')
      end

      it 'does not convert UUID to integer' do
        result = exporter.send(:get_dd_field_value, false, 'uuid-1', nested_field_values, true)
        expect(result).not_to be_empty
      end
    end

    context 'when service_item_dropdown is true' do
      it 'matches by :id without .to_i conversion' do
        si_values = [{ id: 'si-1', value: 'SI Option' }]
        result = exporter.send(:get_dd_field_value, true, 'si-1', si_values, false)
        expect(result.first[:value]).to eq('SI Option')
      end
    end

    context 'when neither shared nor service_item (TPCR)' do
      it 'matches by :display_id with .to_i conversion' do
        result = exporter.send(:get_dd_field_value, false, '10', tpcr_nested_values, false)
        expect(result.length).to eq(1)
        expect(result.first[:value]).to eq('TPCR Cat 1')
      end

      it 'converts sec_field_id to integer' do
        result = exporter.send(:get_dd_field_value, false, '20', tpcr_nested_values, false)
        expect(result.first[:value]).to eq('TPCR Cat 2')
      end
    end

    context 'when UUID is passed without shared_field_dropdown flag' do
      it 'converts UUID to 0 via .to_i and finds no match' do
        result = exporter.send(:get_dd_field_value, false, 'uuid-1', nested_field_values, false)
        expect(result).to be_empty
      end
    end
  end

  describe '#fetch_dd_field_values' do
    let(:sec_field_one) { double('SecField', name: 'dd1') }
    let(:sec_field_two) { double('SecField', name: 'dd2') }

    context 'with service_catalog_shared_fields source' do
      let(:field) do
        double('Field', name: 'shared_dep_field',
               field_options: { 'source_id' => '6', 'field_type' => '3' },
               type: 'SECTION',
               fields: [sec_field_one, sec_field_two])
      end

      it 'resolves nested values using UUID matching' do
        exporter.instance_variable_set(:@nested_field_hash, {
          'shared_dep_field' => [
            { id: 'uuid-1', display_id: 'uuid-1', value: 'Category 1', nested_options: [
              { id: 'uuid-2', display_id: 'uuid-2', value: 'Subcategory 1', nested_options: [] }
            ] }
          ]
        })

        record = { data: { dd1: 'uuid-1', dd2: 'uuid-2' } }
        result = exporter.send(:fetch_dd_field_values, record, field)
        expect(result).to eq(['Category 1', 'Subcategory 1'])
      end
    end

    context 'with TPCR source' do
      let(:field) do
        double('Field', name: 'tpcr_dep_field',
               field_options: { 'source_id' => '0', 'field_type' => '3' },
               type: 'SECTION',
               fields: [sec_field_one, sec_field_two])
      end

      it 'resolves nested values using display_id with .to_i' do
        exporter.instance_variable_set(:@nested_field_hash, {
          'tpcr_dep_field' => [
            { id: 1, display_id: 10, value: 'TPCR Cat 1', nested_options: [
              { id: 2, display_id: 20, value: 'TPCR Subcat 1', nested_options: [] }
            ] }
          ]
        })

        record = { data: { dd1: '10', dd2: '20' } }
        result = exporter.send(:fetch_dd_field_values, record, field)
        expect(result).to eq(['TPCR Cat 1', 'TPCR Subcat 1'])
      end
    end

    context 'when nested_field_values is empty' do
      let(:field) do
        double('Field', name: 'empty_field',
               field_options: { 'source_id' => '6', 'field_type' => '3' },
               type: 'SECTION',
               fields: [sec_field_one])
      end

      it 'returns nil for each level' do
        exporter.instance_variable_set(:@nested_field_hash, { 'empty_field' => [] })

        record = { data: { dd1: 'uuid-1' } }
        result = exporter.send(:fetch_dd_field_values, record, field)
        expect(result).to eq([nil])
      end
    end
  end
end
