# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Itam::Part, type: :model do
  let(:sample_part_data) do
    {
      'serial_no' => 'VMWARE-42 1A 25 12 C0 50 86 70-12 E4 A3 4F C8 2F 34 F6',
      'part_id' => 18,
      'count' => 1,
      'partmodel_id' => 1,
      'first_added' => '2024-11-15T18:58:14.051327Z'
    }
  end

  let(:additional_part_data) do
    {
      'serial_no' => 'SN-12345-ABCDEF',
      'part_id' => 19,
      'count' => 2,
      'partmodel_id' => 2,
      'first_added' => '2023-01-01T10:00:55.345678Z'
    }
  end

  let(:parts_reader) { instance_double(Itam::Services::Cmdb::PartsReader) }

  before do
    allow(Itam::Services::Cmdb::PartsReader).to receive(:new).and_return(parts_reader)
  end

  describe '.available_attributes' do
    it 'returns array of available attribute names' do
      attributes = described_class.available_attributes

      expect(attributes).to be_an(Array)
      expect(attributes).to include('part_id', 'partmodel_id', 'serial_no', 'count', 'first_added')
      expect(attributes.size).to eq(5)
    end

    it 'returns string attribute names' do
      attributes = described_class.available_attributes

      attributes.each do |attr|
        expect(attr).to be_a(String)
      end
    end
  end

  describe '.filter' do
    let(:filter_params) { { id: [18, 19] } }
    let(:parts_response) { { 'parts' => [sample_part_data] } }

    context 'with valid filter response' do
      it 'returns filtered parts' do
        allow(parts_reader).to receive(:filter).and_return(parts_response)

        parts = described_class.filter(filters: filter_params, per_page: 2)

        expect(parts).to be_an(Array)
        expect(parts.size).to eq(1)
        expect(parts.first).to be_a(described_class)
        expect(parts.first.part_id).to eq(18)
      end

      it 'passes correct parameters to PartsReader#filter' do
        expect(parts_reader).to receive(:filter).with(
          filters: filter_params,
          page: nil,
          per_page: 2,
          include_cols: 'part_id,partmodel_id,serial_no,count,first_added'
        ).and_return(parts_response)

        described_class.filter(filters: filter_params, per_page: 2)
      end

      it 'passes custom include_cols parameter to PartsReader#filter' do
        expect(parts_reader).to receive(:filter).with(
          filters: filter_params,
          page: nil,
          per_page: 2,
          include_cols: 'part_id,serial_no'
        ).and_return(parts_response)

        described_class.filter(filters: filter_params, per_page: 2, include_cols: 'part_id,serial_no')
      end

      it 'handles different filter combinations' do
        complex_filters = { id: [18, 19], 'model.id': 909 }
        expect(parts_reader).to receive(:filter).with(
          filters: complex_filters,
          page: 1,
          per_page: 10,
          include_cols: 'part_id,partmodel_id,serial_no,count,first_added'
        ).and_return(parts_response)

        described_class.filter(filters: complex_filters, page: 1, per_page: 10)
      end
    end

    context 'with empty or invalid filter response' do
      it 'returns empty array when response is nil' do
        allow(parts_reader).to receive(:filter).and_return(nil)

        parts = described_class.filter(filters: filter_params)

        expect(parts).to eq([])
      end

      it 'returns empty array when response is blank' do
        allow(parts_reader).to receive(:filter).and_return('')

        parts = described_class.filter(filters: filter_params)

        expect(parts).to eq([])
      end

      it 'returns empty array when parts key is empty' do
        allow(parts_reader).to receive(:filter).and_return({ 'parts' => [] })

        parts = described_class.filter(filters: filter_params)

        expect(parts).to eq([])
      end
    end
  end

  describe 'instance methods' do
    let(:part) { described_class.new(sample_part_data) }

    describe '#id' do
      it 'returns the part_id value' do
        expect(part.id).to eq(18)
      end

      it 'returns nil when part_id is not set' do
        part_without_id = described_class.new(serial_no: 'TEST-SERIAL')

        expect(part_without_id.id).to be_nil
      end
    end

    describe '#try' do
      context 'when method exists and responds' do
        it 'calls the method and returns result' do
          expect(part.try(:serial_no)).to eq('VMWARE-42 1A 25 12 C0 50 86 70-12 E4 A3 4F C8 2F 34 F6')
          expect(part.try(:part_id)).to eq(18)
          expect(part.try(:id)).to eq(18)
          expect(part.try(:count)).to eq(1)
        end
      end

      context 'when method does not exist' do
        it 'returns nil without raising error' do
          expect(part.try(:non_existent_method)).to be_nil
          expect(part.try(:undefined_attribute)).to be_nil
        end
      end
    end

    describe '#as_json' do
      it 'returns hash with all attributes' do
        json_output = part.as_json

        expect(json_output).to be_a(Hash)
        expect(json_output).to include(
          'part_id' => 18,
          'serial_no' => 'VMWARE-42 1A 25 12 C0 50 86 70-12 E4 A3 4F C8 2F 34 F6',
          'count' => 1
        )
      end

      it 'ignores options parameter' do
        json_with_options = part.as_json(only: [:part_id])
        json_without_options = part.as_json

        expect(json_with_options).to eq(json_without_options)
      end
    end
  end

  describe 'attribute handling and initialization' do
    context 'with valid attributes' do
      it 'sets and retrieves all defined attributes' do
        part = described_class.new(
          part_id: 123,
          serial_no: 'TEST-SERIAL-456',
          count: 5
        )

        expect(part.part_id).to eq(123)
        expect(part.serial_no).to eq('TEST-SERIAL-456')
        expect(part.count).to eq(5)
      end
    end

    context 'with missing or nil attributes' do
      it 'handles nil initialization gracefully' do
        part = described_class.new(nil)

        expect(part.part_id).to be_nil
        expect(part.serial_no).to be_nil
        expect(part.count).to be_nil
      end

      it 'handles empty hash initialization' do
        part = described_class.new({})

        expect(part.part_id).to be_nil
        expect(part.serial_no).to be_nil
        expect(part.count).to be_nil
      end

      it 'handles partial attribute initialization' do
        part = described_class.new(part_id: 42, serial_no: 'PARTIAL')

        expect(part.part_id).to eq(42)
        expect(part.serial_no).to eq('PARTIAL')
        expect(part.count).to be_nil
      end
    end

    context 'with unknown attributes' do
      it 'ignores unknown attributes during initialization' do
        # This test verifies that unknown attributes are filtered out
        expect do
          described_class.new({
            part_id: 100,
            serial_no: 'KNOWN',
            unknown_field: 'should_be_ignored',
            another_unknown: 'also_ignored'
          })
        end.not_to raise_error
      end

      it 'only stores defined attributes' do
        part = described_class.new({
          part_id: 100,
          serial_no: 'KNOWN',
          count: 3,
          unknown_field: 'should_be_ignored'
        })

        expect(part.part_id).to eq(100)
        expect(part.serial_no).to eq('KNOWN')
        expect(part.count).to eq(3)
        expect(part.respond_to?(:unknown_field)).to be_falsey
      end
    end
  end

  describe 'integration scenarios' do
    context 'complete workflow' do
      it 'supports filter functionality' do
        # Setup mocks for filter workflow
        allow(parts_reader).to receive(:filter).and_return({ 'parts' => [sample_part_data] })

        # Test filter
        filtered_parts = described_class.filter(filters: { id: [18] })
        expect(filtered_parts.size).to eq(1)
        expect(filtered_parts.first.part_id).to eq(18)
      end
    end

    context 'different part types' do
      it 'handles various part configurations correctly' do
        memory_part_data = { 'part_id' => 1, 'serial_no' => 'MEM-001', 'count' => 1 }
        storage_part_data = { 'part_id' => 2, 'serial_no' => 'SSD-001', 'count' => 2 }

        parts_response = { 'parts' => [memory_part_data, storage_part_data] }
        allow(parts_reader).to receive(:filter).and_return(parts_response)

        parts = described_class.filter(filters: { id: [1, 2] })

        memory_part = parts.find { |p| p.serial_no == 'MEM-001' }
        storage_part = parts.find { |p| p.serial_no == 'SSD-001' }

        expect(memory_part.count).to eq(1)
        expect(storage_part.count).to eq(2)
      end
    end
  end

  describe 'error handling' do
    context 'when PartsReader raises an error' do
      it 'allows errors to bubble up from filter' do
        allow(parts_reader).to receive(:filter).and_raise(StandardError, 'API Error')

        expect { described_class.filter(filters: { id: [18] }) }.to raise_error(StandardError, 'API Error')
      end
    end
  end
end
