# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Itam::Cache::Device, type: :unit do
  let(:devices_response) do
    [
      { 'device_id' => 21, 'name' => 'ChuHjczbWj', 'type_id' => 2, 'type' => 'physical', 'user_id' => 3358 },
      { 'device_id' => 22, 'name' => 'Device Two', 'type_id' => 2, 'type' => 'physical', 'user_id' => nil }
    ]
  end

  describe '.fetch_data' do
    before { RequestStore.clear! }

    it 'delegates to reader.list and returns the response' do
      reader = instance_double(Itam::Services::Cmdb::DevicesReader, devices: devices_response)
      allow(Itam::Services::Cmdb::DevicesReader).to receive(:new).and_return(reader)
      allow(reader).to receive(:list).with({}, [:name], {}).and_return(devices_response)

      result = described_class.fetch_data({}, [:name], {})
      expect(result).to eq(devices_response)
    end

    it 'stores device names in RequestStore[:item_data] when columns include :name' do
      reader = instance_double(Itam::Services::Cmdb::DevicesReader, devices: devices_response)
      allow(Itam::Services::Cmdb::DevicesReader).to receive(:new).and_return(reader)
      allow(reader).to receive(:list).with({}, [:name], {}).and_return(devices_response)

      described_class.fetch_data({}, [:name], {})
      expect(RequestStore.store[:item_data]).to be_present
      devices_data = RequestStore.store[:item_data]['devices'] || RequestStore.store[:item_data][:devices]
      expect(devices_data[21][:name]).to eq('ChuHjczbWj')
      expect(devices_data[22][:name]).to eq('Device Two')
    end

    it 'accepts a custom reader instance' do
      reader = instance_double(Itam::Services::Cmdb::DevicesReader, devices: devices_response)
      allow(reader).to receive(:list).with({}, [:name], {}).and_return(devices_response)

      result = described_class.fetch_data({}, [:name], {}, reader: reader)
      expect(result).to eq(devices_response)
    end
  end

  describe '.filter_and_pluck' do
    it 'delegates to reader.filter_and_pluck and returns the response' do
      reader = instance_double(Itam::Services::Cmdb::DevicesReader)
      allow(Itam::Services::Cmdb::DevicesReader).to receive(:new).and_return(reader)
      plucked = [{ 'device_id' => 21, 'name' => 'ChuHjczbWj' }]
      allow(reader).to receive(:filter_and_pluck).with(filters: { type_id: 2 },
        keys: [Itam::Services::Cmdb::DevicesReader::KEY_NAMES[:id], Itam::Services::Cmdb::DevicesReader::KEY_NAMES[:name]],
        page: nil, per_page: nil).and_return(plucked)

      result = described_class.filter_and_pluck(filters: { type_id: 2 })
      expect(result).to eq(plucked)
    end
  end

  describe '.collect_data_from_response' do
    it 'collects requested fields keyed by device_id under devices category' do
      result = described_class.collect_data_from_response(devices_response, [:name, :user_id])
      expected = {
        21 => { name: 'ChuHjczbWj', user_id: 3358 },
        22 => { name: 'Device Two', user_id: nil }
      }
      expect(result['devices'] || result[:devices]).to eq(expected)
    end

    it 'returns hash with empty devices when response is blank' do
      result = described_class.collect_data_from_response([], [:name])
      expect(result['devices'] || result[:devices]).to be_blank
    end

    it 'maps :name field using KEY_NAMES[:name]' do
      response = [{ 'device_id' => 99, 'name' => 'TestDev' }]
      result = described_class.collect_data_from_response(response, [:name])
      devices = result['devices'] || result[:devices]
      expect(devices[99][:name]).to eq('TestDev')
    end
  end
end
