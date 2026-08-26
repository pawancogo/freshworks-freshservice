# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Itam::Device, type: :model do
  let(:sample_device_data) do
    {
      'name' => 'WIN10WD01FL1084',
      'device_id' => 18,
      'type' => 'virtual',
      'hardware_id' => 1,
      'first_added' => '2024-11-15T18:58:14.051327Z'
    }
  end

  let(:additional_device_data) do
    {
      'name' => 'WIN10WD01FL1085',
      'device_id' => 19,
      'type' => 'physical',
      'hardware_id' => 2,
      'first_added' => '2024-11-15T18:58:14.051327Z'
    }
  end

  let(:devices_reader) { instance_double(Itam::Services::Cmdb::DevicesReader) }

  before do
    allow(Itam::Services::Cmdb::DevicesReader).to receive(:new).and_return(devices_reader)
  end

  describe '.available_attributes' do
    it 'returns array of available attribute names' do
      attributes = described_class.available_attributes

      expect(attributes).to be_an(Array)
      expect(attributes).to include('device_id', 'hardware_id', 'name', 'type')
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
    let(:devices_response) { { 'devices' => [sample_device_data] } }

    context 'with valid filter response' do
      it 'returns filtered devices' do
        allow(devices_reader).to receive(:filter).and_return(devices_response)

        devices = described_class.filter(filters: filter_params, per_page: 2)

        expect(devices).to be_an(Array)
        expect(devices.size).to eq(1)
        expect(devices.first).to be_a(described_class)
        expect(devices.first.device_id).to eq(18)
      end

      it 'passes correct parameters to DevicesReader#filter' do
        expect(devices_reader).to receive(:filter).with(
          filters: filter_params,
          page: nil,
          per_page: 2,
          include_cols: 'device_id,hardware_id,name,type,first_added'
        ).and_return(devices_response)

        described_class.filter(filters: filter_params, per_page: 2)
      end

      it 'passes custom include_cols parameter to DevicesReader#filter' do
        expect(devices_reader).to receive(:filter).with(
          filters: filter_params,
          page: nil,
          per_page: 2,
          include_cols: 'device_id,name'
        ).and_return(devices_response)

        described_class.filter(filters: filter_params, per_page: 2, include_cols: 'device_id,name')
      end

      it 'handles different filter combinations' do
        complex_filters = { id: [18, 19], 'hardware.id': 909 }
        expect(devices_reader).to receive(:filter).with(
          filters: complex_filters,
          page: 1,
          per_page: 10,
          include_cols: 'device_id,hardware_id,name,type,first_added'
        ).and_return(devices_response)

        described_class.filter(filters: complex_filters, page: 1, per_page: 10)
      end
    end

    context 'with empty or invalid filter response' do
      it 'returns empty array when response is nil' do
        allow(devices_reader).to receive(:filter).and_return(nil)

        devices = described_class.filter(filters: filter_params)

        expect(devices).to eq([])
      end

      it 'returns empty array when response is blank' do
        allow(devices_reader).to receive(:filter).and_return('')

        devices = described_class.filter(filters: filter_params)

        expect(devices).to eq([])
      end

      it 'returns empty array when devices key is empty' do
        allow(devices_reader).to receive(:filter).and_return({ 'devices' => [] })

        devices = described_class.filter(filters: filter_params)

        expect(devices).to eq([])
      end
    end
  end

  describe 'instance methods' do
    let(:device) { described_class.new(sample_device_data) }

    describe '#id' do
      it 'returns the device_id value' do
        expect(device.id).to eq(18)
      end

      it 'returns nil when device_id is not set' do
        device_without_id = described_class.new(name: 'Test Device')

        expect(device_without_id.id).to be_nil
      end
    end

    describe '#try' do
      context 'when method exists and responds' do
        it 'calls the method and returns result' do
          expect(device.try(:name)).to eq('WIN10WD01FL1084')
          expect(device.try(:device_id)).to eq(18)
          expect(device.try(:id)).to eq(18)
          expect(device.try(:type)).to eq('virtual')
        end
      end

      context 'when method does not exist' do
        it 'returns nil without raising error' do
          expect(device.try(:non_existent_method)).to be_nil
          expect(device.try(:undefined_attribute)).to be_nil
        end
      end
    end

    describe '#as_json' do
      it 'returns hash with all attributes' do
        json_output = device.as_json

        expect(json_output).to be_a(Hash)
        expect(json_output).to include(
          'device_id' => 18,
          'name' => 'WIN10WD01FL1084',
          'type' => 'virtual'
        )
      end

      it 'ignores options parameter' do
        json_with_options = device.as_json(only: [:device_id])
        json_without_options = device.as_json

        expect(json_with_options).to eq(json_without_options)
      end
    end
  end

  describe 'attribute handling and initialization' do
    context 'with valid attributes' do
      it 'sets and retrieves all defined attributes' do
        device = described_class.new(
          device_id: 123,
          name: 'TEST-DEVICE-456',
          type: 'physical'
        )

        expect(device.device_id).to eq(123)
        expect(device.name).to eq('TEST-DEVICE-456')
        expect(device.type).to eq('physical')
      end
    end

    context 'with missing or nil attributes' do
      it 'handles nil initialization gracefully' do
        device = described_class.new(nil)

        expect(device.device_id).to be_nil
        expect(device.name).to be_nil
        expect(device.type).to be_nil
      end

      it 'handles empty hash initialization' do
        device = described_class.new({})

        expect(device.device_id).to be_nil
        expect(device.name).to be_nil
        expect(device.type).to be_nil
      end

      it 'handles partial attribute initialization' do
        device = described_class.new(device_id: 42, name: 'PARTIAL')

        expect(device.device_id).to eq(42)
        expect(device.name).to eq('PARTIAL')
        expect(device.type).to be_nil
      end
    end

    context 'with unknown attributes' do
      it 'ignores unknown attributes during initialization' do
        # This test verifies that unknown attributes are filtered out
        expect do
          described_class.new({
            device_id: 100,
            name: 'KNOWN',
            unknown_field: 'should_be_ignored',
            another_unknown: 'also_ignored'
          })
        end.not_to raise_error
      end

      it 'only stores defined attributes' do
        device = described_class.new({
          device_id: 100,
          name: 'KNOWN',
          type: 'virtual',
          unknown_field: 'should_be_ignored'
        })

        expect(device.device_id).to eq(100)
        expect(device.name).to eq('KNOWN')
        expect(device.type).to eq('virtual')
        expect(device.respond_to?(:unknown_field)).to be_falsey
      end
    end
  end

  describe 'integration scenarios' do
    context 'complete workflow' do
      it 'supports filter functionality' do
        # Setup mocks for filter workflow
        allow(devices_reader).to receive(:filter).and_return({ 'devices' => [sample_device_data] })

        # Test filter
        filtered_devices = described_class.filter(filters: { id: [18] })
        expect(filtered_devices.size).to eq(1)
        expect(filtered_devices.first.device_id).to eq(18)
      end
    end

    context 'different device types' do
      it 'handles various device types correctly' do
        virtual_device_data = { 'device_id' => 1, 'name' => 'VM-001', 'type' => 'virtual' }
        physical_device_data = { 'device_id' => 2, 'name' => 'SERVER-001', 'type' => 'physical' }

        devices_response = { 'devices' => [virtual_device_data, physical_device_data] }
        allow(devices_reader).to receive(:filter).and_return(devices_response)

        devices = described_class.filter(filters: { id: [1, 2] })

        virtual_device = devices.find { |d| d.type == 'virtual' }
        physical_device = devices.find { |d| d.type == 'physical' }

        expect(virtual_device.name).to eq('VM-001')
        expect(physical_device.name).to eq('SERVER-001')
      end
    end
  end

  describe 'error handling' do
    context 'when DevicesReader raises an error' do
      it 'allows errors to bubble up from filter' do
        allow(devices_reader).to receive(:filter).and_raise(StandardError, 'API Error')

        expect { described_class.filter(filters: { id: [18] }) }.to raise_error(StandardError, 'API Error')
      end
    end
  end
end
