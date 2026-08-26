# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Itam::FindReplacement::DeviceAssociationEnricher, type: :unit do
  describe '.call' do
    let(:account) { instance_double(Account) }
    let(:cmdb_locations) { double('cmdb_locations') }

    before do
      allow(account).to receive(:cmdb_locations).and_return(cmdb_locations)
    end

    context 'when devices is blank' do
      it 'returns empty array when devices is empty' do
        result = described_class.call([], account: account)
        expect(result).to eq([])
      end

      it 'returns nil when devices is nil' do
        result = described_class.call(nil, account: account)
        expect(result).to be_nil
      end

      it 'does not query account associations when devices is blank' do
        expect(account).not_to receive(:cmdb_locations)
        described_class.call([], account: account)
      end
    end

    context 'when devices have location_id' do
      let(:devices) do
        [
          { 'device_id' => 1, 'name' => 'Device 1', 'location_id' => 10 },
          { 'device_id' => 2, 'name' => 'Device 2', 'location_id' => 20 }
        ]
      end
      before do
        pluck_result = [[10, 'Location A'], [20, 'Location B']]
        allow(cmdb_locations).to receive(:where).with('id' => [10, 20]).and_return(cmdb_locations)
        allow(cmdb_locations).to receive(:pluck).with('id', 'name').and_return(pluck_result)
      end

      it 'enriches each device with location_name from default config' do
        result = described_class.call(devices, account: account)

        expect(result[0]['location_name']).to eq('Location A')
        expect(result[1]['location_name']).to eq('Location B')
      end

      it 'modifies devices in place' do
        described_class.call(devices, account: account)
        expect(devices[0]['location_name']).to eq('Location A')
        expect(devices[1]['location_name']).to eq('Location B')
      end

      it 'queries account cmdb_locations with correct ids' do
        expect(cmdb_locations).to receive(:where).with('id' => [10, 20])
        described_class.call(devices, account: account)
      end

      it 'returns the same devices array' do
        result = described_class.call(devices, account: account)
        expect(result).to equal(devices)
      end
    end

    context 'when devices have no matching ids for association' do
      let(:devices) do
        [{ 'device_id' => 1, 'name' => 'Device 1', 'location_id' => nil }]
      end

      it 'does not query when all ids are blank' do
        expect(cmdb_locations).not_to receive(:where)
        described_class.call(devices, account: account)
      end

      it 'leaves location_name unset when location_id is nil' do
        result = described_class.call(devices, account: account)
        expect(result[0]).not_to have_key('location_name')
      end
    end

    context 'when some devices have location_id and some do not' do
      let(:devices) do
        [
          { 'device_id' => 1, 'location_id' => 10 },
          { 'device_id' => 2, 'location_id' => nil }
        ]
      end

      before do
        allow(cmdb_locations).to receive(:where).with('id' => [10]).and_return(cmdb_locations)
        allow(cmdb_locations).to receive(:pluck).with('id', 'name').and_return([[10, 'Location A']])
      end

      it 'enriches only devices with present location_id' do
        result = described_class.call(devices, account: account)
        expect(result[0]['location_name']).to eq('Location A')
        expect(result[1]['location_name']).to be_nil
      end
    end

    context 'with custom config' do
      let(:devices) { [{ 'device_id' => 1, 'custom_id' => 5 }] }
      let(:custom_association) { double('custom_association') }
      let(:custom_account) { double('Account', custom_association: custom_association) }
      let(:custom_config) do
        {
          custom_id: {
            association_name: 'custom_association',
            id_field: 'id',
            name_field: 'label',
            field_name: 'custom_label'
          }
        }
      end

      before do
        allow(custom_association).to receive(:where).with('id' => [5]).and_return(custom_association)
        allow(custom_association).to receive(:pluck).with('id', 'label').and_return([[5, 'Custom Label']])
      end

      it 'enriches using custom config association and field names' do
        result = described_class.call(devices, account: custom_account, config: custom_config)
        expect(result[0]['custom_label']).to eq('Custom Label')
      end
    end
  end

  describe '#initialize' do
    it 'accepts account and config' do
      account = instance_double(Account)
      enricher = described_class.new(account: account, config: described_class::DEFAULT_CONFIG)
      expect(enricher).to be_a(described_class)
    end
  end

  describe 'DEFAULT_CONFIG' do
    it 'defines location_id association with expected keys' do
      config = described_class::DEFAULT_CONFIG
      expect(config).to have_key(:location_id)
      expect(config[:location_id][:association_name]).to eq('cmdb_locations')
      expect(config[:location_id][:id_field]).to eq('id')
      expect(config[:location_id][:name_field]).to eq('name')
      expect(config[:location_id][:field_name]).to eq('location_name')
    end
  end
end
