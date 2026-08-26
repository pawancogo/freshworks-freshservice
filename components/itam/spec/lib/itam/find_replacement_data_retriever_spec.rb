# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Itam::FindReplacementDataRetriever, type: :unit do
  let(:user) { User.first }
  let(:params) { {} }
  let(:catalog_item) do
    double(
      'Catalog::Item',
      ci_type_id: nil,
      physicalsubtype_id: 10,
      product_id: nil,
      device_type_id: nil,
      hardware_model_id: nil
    )
  end
  let(:requested_item) do
    double(
      'Catalog::RequestedItem',
      from_date: nil,
      to_date: nil,
      location_id: nil,
      cmdb_requests: []
    )
  end
  let(:devices_reader) do
    reader = double('DevicesReader', list: [], devices: [], meta: {})
  end

  before { user.make_current }

  describe '#initialize' do
    it 'sets catalog_item, devices, device_ids, and meta' do
      retriever = described_class.new(params, catalog_item, requested_item, devices_reader: devices_reader)

      expect(retriever.catalog_item).to eq(catalog_item)
      expect(retriever.devices).to eq([])
      expect(retriever.device_ids).to eq([])
      expect(retriever.meta).to eq({})
    end

    it 'extracts options from params when page and per_page present' do
      retriever = described_class.new(
        { page: 2, per_page: 25 },
        catalog_item,
        requested_item,
        devices_reader: devices_reader
      )
      expect(retriever.options[:page]).to eq(2)
      expect(retriever.options[:per_page]).to eq(25)
    end

    it 'extracts arguments from requested_item (from_date, to_date) and device42 filters' do
      requested = double(
        'RequestedItem',
        from_date: '2025-01-01',
        to_date: '2025-01-31',
        location_id: 5,
        cmdb_requests: []
      )
      retriever = described_class.new(
        { search_term: 'laptop' },
        catalog_item,
        requested,
        devices_reader: devices_reader
      )
      expect(retriever.arguments[:from_date]).to eq('2025-01-01')
      expect(retriever.arguments[:to_date]).to eq('2025-01-31')
      expect(retriever.arguments[:location_id]).to eq(5)
      expect(retriever.arguments[:name]).to eq({ 'op' => 'contains', 'value' => 'laptop' })
    end

    it 'adds id filter with not_in when requested_item has cmdb_requests' do
      cmdb_requests_relation = double('cmdb_requests')
      allow(cmdb_requests_relation).to receive(:present?).and_return(true)
      allow(cmdb_requests_relation).to receive(:pluck).with(:item_id).and_return([10, 20])
      requested = double(
        'RequestedItem',
        from_date: nil,
        to_date: nil,
        location_id: nil,
        cmdb_requests: cmdb_requests_relation
      )
      retriever = described_class.new(params, catalog_item, requested, devices_reader: devices_reader)

      expect(retriever.arguments[:id]).to eq({ 'op' => 'not_in', 'value' => [10, 20] })
    end
  end

  describe '#call' do
    context 'when catalog_item is blank for loaner (no ci_type, physicalsubtype, or product)' do
      let(:blank_catalog_item) do
        double(
          'Catalog::Item',
          ci_type_id: nil,
          physicalsubtype_id: nil,
          product_id: nil,
          device_type_id: nil,
          hardware_model_id: nil
        )
      end

      it 'returns devices calling devices_reader' do
        retriever = described_class.new(
          params,
          blank_catalog_item,
          requested_item,
          devices_reader: devices_reader
        )

        expect(devices_reader).to receive(:list)
          .with({:filter => {:state => ["In Stock", "In Use"], :usage_type => "Loaner"}}, [:device_id, :name, "location_id"], {})
          .and_return([])
        result = retriever.call

        expect(result).to eq([])
        expect(retriever.device_ids).to eq([])
      end
    end

    context 'when devices_reader returns empty list' do
      before do
        allow(devices_reader).to receive_messages(list: [], devices: [], meta: {})
      end

      it 'returns empty array and does not call filter or enricher' do
        retriever = described_class.new(params, catalog_item, requested_item, devices_reader: devices_reader)

        expect(Itam::FindReplacement::DeviceAssociationEnricher).not_to receive(:call)
        result = retriever.call

        expect(result).to eq([])
        expect(retriever.device_ids).to eq([])
      end
    end

    context 'when devices_reader returns devices' do
      let(:device_response) do
        {
          'devices' => [
            { 'device_id' => 101, 'name' => 'Device A', 'location_id' => 1 }.with_indifferent_access,
            { 'device_id' => 102, 'name' => 'Device B', 'location_id' => 2 }.with_indifferent_access
          ]
        }
      end
      let(:raw_devices) do
        device_response['devices']
      end

      let(:cmdb_requests_double) do
        double('cmdb_requests').tap do |d|
          allow(d).to receive(:where).and_return(d)
          allow(d).to receive(:uniq).and_return(d)
          allow(d).to receive(:pluck).with(:item_id).and_return([])
        end
      end

      before do
        allow(devices_reader).to receive(:devices).and_return(raw_devices)
        allow(devices_reader).to receive(:meta).and_return('total_count' => 2)
        allow(Account.current).to receive(:cmdb_requests).and_return(cmdb_requests_double)
        allow(Itam::FindReplacement::DeviceAssociationEnricher).to receive(:call).and_return(raw_devices)
      end

      it 'fetches devices, filters reserved, enriches, and returns devices' do
        retriever = described_class.new(params, catalog_item, requested_item, devices_reader: devices_reader)

        result = retriever.call

        expect(result).to eq(raw_devices)
        expect(retriever.device_ids).to eq([101, 102])
        expect(retriever.meta).to eq('total_count' => 2)
      end

      it 'calls devices_reader.list with args and fields including enricher config keys' do
        retriever = described_class.new(params, catalog_item, requested_item, devices_reader: devices_reader)

        expect(devices_reader).to receive(:list) do |args, fields, options|
          expect(args).to be_a(Hash)
          expect(fields).to include(:device_id, :name)
          expect(fields.map(&:to_s)).to include('location_id')
          expect(options).to eq(retriever.options)
          raw_devices
        end

        retriever.call
      end

      it 'calls DeviceAssociationEnricher with devices and current account' do
        retriever = described_class.new(params, catalog_item, requested_item, devices_reader: devices_reader)

        expect(Itam::FindReplacement::DeviceAssociationEnricher).to receive(:call)
          .with(raw_devices, account: Account.current)
          .and_return(raw_devices)

        retriever.call
      end
    end

    context 'when some devices are reserved' do
      let(:device_response) do
        {
          'devices' => [
            { 'device_id' => 101, 'name' => 'Device A', 'location_id' => 1 }.with_indifferent_access,
            { 'device_id' => 102, 'name' => 'Device B', 'location_id' => 2 }.with_indifferent_access
          ],
          'meta' => {
            'per_page' => 1000,
            'total_count' => 2,
            'page' => 1
          }
        }
      end
      let(:raw_devices) do
        device_response['devices']
      end
      let(:reserved_relation) do
        double('reserved_relation').tap do |d|
          allow(d).to receive(:uniq).and_return(d)
          allow(d).to receive(:pluck).with(:item_id).and_return([102])
        end
      end
      let(:cmdb_requests_reserved_double) do
        double('cmdb_requests').tap do |d|
          allow(d).to receive(:where).and_return(d)
          allow(d).to receive(:uniq).and_return(d)
          allow(d).to receive(:pluck).with(:item_id).and_return([102])
        end
      end

      before do
        allow(devices_reader).to receive(:devices).and_return(raw_devices)
        allow(devices_reader).to receive(:meta).and_return(device_response['meta'].dup)
        allow(Account.current).to receive(:cmdb_requests).and_return(cmdb_requests_reserved_double)
        allow(Itam::FindReplacement::DeviceAssociationEnricher).to receive(:call).and_call_original
      end

      it 'filters out reserved devices and updates device_ids' do
        retriever = described_class.new(params, catalog_item, requested_item, devices_reader: devices_reader)

        result = retriever.call

        expect(result.size).to eq(1)
        expect(result[0]['device_id']).to eq(101)
        expect(retriever.device_ids).to eq([101])
      end

      it 'queries reserved devices with RESERVED_DEVICES_WHERE_CONDITION and arguments' do
        requested = double(
          'RequestedItem',
          from_date: '2025-01-01',
          to_date: '2025-01-31',
          location_id: nil,
          cmdb_requests: []
        )
        retriever_with_dates = described_class.new(
          params,
          catalog_item,
          requested,
          devices_reader: devices_reader
        )

        expect(Account.current.cmdb_requests).to receive(:where).with(
          Itam::Cmdb::Request::RESERVED_DEVICES_WHERE_CONDITION,
          [101, 102],
          '2025-01-31',
          '2025-01-01'
        ).and_return(reserved_relation)

        retriever_with_dates.call
        expected = device_response['devices'].reject { |d| d['device_id'] == 102 }
        expect(retriever_with_dates.devices).to eq(expected.as_json)
      end
    end
  end

  describe 'DEFAULT_FIELDS' do
    it 'includes :device_id and :name' do
      expect(described_class::DEFAULT_FIELDS).to eq([:device_id, :name])
    end
  end

  describe 'default_devices_reader' do
    it 'uses DevicesReader when devices_reader is not injected' do
      list_response = { 'devices' => [ { 'device_id' => 1, 'name' => 'Device 1' } ] }
      default_reader = double('DevicesReader', list: list_response, devices: list_response['devices'], meta: {})
      allow(Itam::Services::Cmdb::DevicesReader).to receive(:new).and_return(default_reader)
      allow(Account.current).to receive(:cmdb_requests).and_return(
        double.tap { |d| allow(d).to receive(:where).and_return(d); allow(d).to receive(:uniq).and_return(d); allow(d).to receive(:pluck).with(:item_id).and_return([]) }
      )
      allow(Itam::FindReplacement::DeviceAssociationEnricher).to receive(:call).and_return([{ 'device_id' => 1, 'name' => 'Device 1' }])

      retriever = described_class.new(params, catalog_item, requested_item)
      result = retriever.call

      expect(Itam::Services::Cmdb::DevicesReader).to have_received(:new)
      expect(default_reader).to have_received(:list)
      expect(result).to eq([{ 'device_id' => 1, 'name' => 'Device 1' }])
    end
  end
end
