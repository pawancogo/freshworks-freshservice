# frozen_string_literal: true
require_relative '../../spec_helper'
require Rails.root.join('components/software/spec/helpers/software/applications_test_helper.rb')

RSpec.describe Contract::InventoryService, type: :serviceobject do
  include Cmdb::VendorHelper
  include Contract::ContractsTestHelper
  include Software::ApplicationsTestHelper

  let(:account) { Account.current }
  let(:vendor) { create_itil_vendor }
  let(:application) { create_application }
  let(:contract) { create_license(vendor_id: vendor.id, application_id: application.id) }
  let(:config_items_reader_service) { double('Itam::Services::Cmdb::InventoryService') }

  before do
    @account.make_current
    allow(Itam::Services::Cmdb::ConfigItemsReader).to receive(:new).and_return(config_items_reader_service)
    allow(Rails.logger).to receive(:error)
    allow(NewRelic::Agent).to receive(:notice_error)
  end

  describe '#initialize' do
    it 'sets instance variables correctly' do
      reader = described_class.new(contract)

      expect(reader.instance_variable_get(:@contract)).to eq(contract)
      expect(reader.instance_variable_get(:@skip_response_processing)).to eq(false)
      expect(reader.result).to eq({})
    end

    it 'sets skip_response_processing when provided' do
      reader = described_class.new(contract, true)

      expect(reader.instance_variable_get(:@skip_response_processing)).to eq(true)
    end

    it 'fetches contract items during initialization' do
      expect(contract).to receive(:contract_items).and_return(double('relation', where: double('relation', select: [])))
      described_class.new(contract)
    end
  end

  describe '#call' do
    let(:reader) { described_class.new(contract) }

    context 'when construct_query returns nil' do
      before do
        allow(reader).to receive(:construct_query).and_return(nil)
      end

      it 'returns early without making API call' do
        expect(config_items_reader_service).not_to receive(:list)
        result = reader.call
        expect(result).to be_nil
      end
    end

    context 'when construct_query returns empty hash' do
      before do
        allow(reader).to receive(:construct_query).and_return({})
      end

      it 'returns early without making API call' do
        expect(config_items_reader_service).not_to receive(:list)
        result = reader.call
        expect(result).to be_nil
      end
    end

    context 'when construct_query returns valid data' do
      let(:query_hash) { { 'assets' => [1, 2], 'devices' => [3] } }
      let(:api_response) do
        {
          'assets' => [
            { 'asset_id' => 1, 'name' => 'Asset 1', 'user_id' => 100, 'department_id' => 200, 'impact' => 'high' },
            { 'asset_id' => 2, 'name' => 'Asset 2' }
          ],
          'devices' => [
            { 'device_id' => 3, 'name' => 'Device 1', 'impact' => 1 }
          ]
        }
      end

      before do
        allow(reader).to receive(:construct_query).and_return(query_hash)
        allow(config_items_reader_service).to receive(:list).with(query_hash.symbolize_keys).and_return(api_response)
      end

      it 'makes API call with symbolized keys' do
        expect(config_items_reader_service).to receive(:list).with(query_hash.symbolize_keys)
        reader.call
      end

      it 'processes response when response is present' do
        expect(reader).to receive(:process_response).with(api_response)
        reader.call
      end

      it 'does not process response when response is blank' do
        allow(config_items_reader_service).to receive(:list).and_return(nil)
        expect(reader).not_to receive(:process_response)
        reader.call
      end

      it 'returns the result' do
        allow(reader).to receive(:process_response)
        result = reader.call
        expect(result).to eq({})
      end
    end

    context 'when an exception occurs' do
      let(:error) { StandardError.new('Test error') }

      before do
        allow(reader).to receive(:construct_query).and_return({ 'assets' => [1] })
        allow(config_items_reader_service).to receive(:list).and_raise(error)
      end

      it 'logs the error' do
        expect(Rails.logger).to receive(:error).with(/Error in Contract::Services::InventoryService#call/)
        reader.call
      end

      it 'notifies NewRelic' do
        expect(NewRelic::Agent).to receive(:notice_error).with(error)
        reader.call
      end

      it 'returns empty result' do
        result = reader.call
        expect(result).to eq({})
      end
    end
  end

  describe '#available_item_types' do
    let(:contract_items) do
      [
        double('contract_item', item_type: 2), # asset
        double('contract_item', item_type: 3), # device
        double('contract_item', item_type: 2), # asset (duplicate)
        double('contract_item', item_type: 4)  # resource
      ]
    end

    before do
      allow(contract).to receive_message_chain(:contract_items, :where, :select).and_return(contract_items)
    end

    it 'returns unique item type names' do
      reader = described_class.new(contract)
      result = reader.available_item_types

      expect(result).to contain_exactly('asset', 'device', 'resource')
    end

    it 'handles empty contract items' do
      allow(contract).to receive_message_chain(:contract_items, :where, :select).and_return([])
      reader = described_class.new(contract)
      result = reader.available_item_types

      expect(result).to eq([])
    end
  end

  describe '#construct_query' do
    let(:contract_items) do
      [
        double('contract_item', item_type: 2, item_id: 1), # asset
        double('contract_item', item_type: 2, item_id: 2), # asset
        double('contract_item', item_type: 3, item_id: 3), # device
        double('contract_item', item_type: 4, item_id: 4)  # resource
      ]
    end

    before do
      allow(contract).to receive_message_chain(:contract_items, :where, :select).and_return(contract_items)
    end

    it 'groups items by pluralized type' do
      reader = described_class.new(contract)
      result = reader.send(:construct_query)

      expect(result).to eq({
        'assets' => [1, 2],
        'devices' => [3],
        'resources' => [4]
      })
    end

    it 'handles empty contract items' do
      allow(contract).to receive_message_chain(:contract_items, :where, :select).and_return([])
      reader = described_class.new(contract)
      result = reader.send(:construct_query)

      expect(result).to eq({})
    end

    it 'memoizes the query' do
      reader = described_class.new(contract)

      # First call
      result1 = reader.send(:construct_query)
      # Second call should return memoized result
      result2 = reader.send(:construct_query)

      expect(result1).to eq(result2)
      expect(result1.object_id).to eq(result2.object_id)
    end
  end

  describe '#fetch_contract_items' do
    let(:contract_items_relation) { double('contract_items_relation') }
    let(:where_relation) { double('where_relation') }
    let(:contract_items) { [double('contract_item')] }

    it 'filters by D42_ITEM_TYPES values' do
      expect(contract).to receive(:contract_items).and_return(contract_items_relation)
      expect(contract_items_relation).to receive(:where).with(item_type: [2, 3, 4]).and_return(where_relation)
      expect(where_relation).to receive(:select).with(:id, :item_type, :item_id).and_return(contract_items)

      reader = described_class.new(contract)
      reader.send(:fetch_contract_items)
    end

    it 'selects only required fields' do
      expect(contract).to receive(:contract_items).and_return(contract_items_relation)
      expect(contract_items_relation).to receive(:where).with(item_type: Cmdb::ContractItem::D42_ITEM_TYPES.values).and_return(where_relation)
      expect(where_relation).to receive(:select).with(:id, :item_type, :item_id).and_return(contract_items)

      reader = described_class.new(contract)
      reader.send(:fetch_contract_items)
    end

    it 'memoizes the result' do
      allow(contract).to receive(:contract_items).and_return(contract_items_relation)
      allow(contract_items_relation).to receive(:where).with(item_type: Cmdb::ContractItem::D42_ITEM_TYPES.values).and_return(where_relation)
      allow(where_relation).to receive(:select).with(:id, :item_type, :item_id).and_return(contract_items)

      reader = described_class.new(contract)

      # First call
      result1 = reader.send(:fetch_contract_items)
      # Second call should return memoized result
      result2 = reader.send(:fetch_contract_items)

      expect(result1).to eq(result2)
      expect(result1.object_id).to eq(result2.object_id)
    end
  end

  describe '#process_response' do
    let(:reader) { described_class.new(contract) }
    let(:response) { { 'assets' => [{ 'asset_id' => 1, 'name' => 'Asset 1' }] } }
    let(:contract_items) { [double('contract_item')] }

    before do
      allow(reader).to receive(:fetch_contract_items).and_return(contract_items)
    end

    context 'when skip_response_processing is true' do
      let(:reader) { described_class.new(contract, true) }

      it 'returns raw response' do
        reader.send(:process_response, response)
        expect(reader.result).to eq(response)
      end
    end

    context 'when skip_response_processing is false' do
      it 'processes response with items and records_lookup' do
        allow(reader).to receive(:create_records_lookup).with(response).and_return({ 'lookup' => 'data' })

        reader.send(:process_response, response)

        expect(reader.result).to eq({
          'items' => contract_items,
          'records_lookup' => { 'lookup' => 'data' }
        }.with_indifferent_access)
      end
    end
  end

  describe '#deduce_required_attributes' do
    let(:reader) { described_class.new(contract) }
    let(:user) { double('user', name: 'John Doe') }
    let(:department) { double('department', name: 'IT Department') }

    before do
      allow(reader).to receive(:fetch_used_by).and_return('John Doe')
      allow(reader).to receive(:fetch_department).and_return('IT Department')
      allow(reader).to receive(:transform_impact).and_return('High')
    end

    context 'with assets' do
      let(:response) do
        {
          assets: [
            { 'asset_id' => 1, 'name' => 'Asset 1', 'user_id' => 100 },
            { 'asset_id' => 2, 'name' => 'Asset 2', 'department_id' => 200 }
          ]
        }
      end

      it 'extracts asset attributes correctly' do
        result = reader.send(:deduce_required_attributes, response)

        expect(result[:assets]).to contain_exactly(
          { id: 1, name: 'Asset 1', used_by: 'John Doe' },
          { id: 2, name: 'Asset 2', department: 'IT Department' }
        )
      end
    end

    context 'with devices' do
      let(:response) do
        {
          devices: [
            { 'device_id' => 1, 'name' => 'Device 1', 'impact' => 2 },
            { 'device_id' => 2, 'name' => 'Device 2' }
          ]
        }
      end

      it 'extracts device attributes correctly' do
        result = reader.send(:deduce_required_attributes, response)

        expect(result[:devices]).to contain_exactly(
          { id: 1, name: 'Device 1', impact: 'High' },
          { id: 2, name: 'Device 2' }
        )
      end
    end

    context 'with missing entity types' do
      let(:response) { {} }

      it 'returns empty result' do
        result = reader.send(:deduce_required_attributes, response)
        expect(result).to eq({})
      end
    end

    context 'with blank entity arrays' do
      let(:response) do
        {
          resources: [],
          assets: nil,
          devices: [{ 'device_id' => 1, 'name' => 'Device 1' }]
        }
      end

      it 'skips blank arrays and processes valid ones' do
        result = reader.send(:deduce_required_attributes, response)

        expect(result.keys).to contain_exactly(:devices)
        expect(result[:devices]).to contain_exactly({ id: 1, name: 'Device 1' })
      end
    end
  end

  describe '#extract_entity_attributes' do
    let(:reader) { described_class.new(contract) }
    let(:config) { { id_key: 'asset_id', name_key: 'name' } }

    before do
      allow(reader).to receive(:fetch_used_by).with(100).and_return('John Doe')
      allow(reader).to receive(:fetch_department).with(200).and_return('IT Department')
      allow(reader).to receive(:transform_impact).with('high').and_return('High')
    end

    context 'with minimal entity data' do
      let(:entity) { { 'asset_id' => 1, 'name' => 'Asset 1' } }

      it 'extracts basic attributes' do
        result = reader.send(:extract_entity_attributes, entity, config)

        expect(result).to eq({ id: 1, name: 'Asset 1' })
      end
    end

    context 'with complete entity data' do
      let(:entity) do
        {
          'asset_id' => 1,
          'name' => 'Asset 1',
          'user_id' => 100,
          'department_id' => 200,
          'impact' => 'high'
        }
      end

      it 'extracts all attributes' do
        result = reader.send(:extract_entity_attributes, entity, config)

        expect(result).to eq({
          id: 1,
          name: 'Asset 1',
          used_by: 'John Doe',
          department: 'IT Department',
          impact: 'High'
        })
      end
    end

    context 'with blank optional fields' do
      let(:entity) do
        {
          'asset_id' => 1,
          'name' => 'Asset 1',
          'user_id' => '',
          'department_id' => nil,
          'impact' => ''
        }
      end

      it 'skips blank optional fields' do
        result = reader.send(:extract_entity_attributes, entity, config)

        expect(result).to eq({ id: 1, name: 'Asset 1' })
        expect(reader).not_to have_received(:fetch_used_by)
        expect(reader).not_to have_received(:fetch_department)
        expect(reader).not_to have_received(:transform_impact)
      end
    end
  end

  describe '#create_records_lookup' do
    let(:reader) { described_class.new(contract) }
    let(:response) do
      {
        'assets' => [
          { 'asset_id' => 1, 'name' => 'Asset 1' },
          { 'asset_id' => 2, 'name' => 'Asset 2' }
        ],
        'devices' => [
          { 'device_id' => 3, 'name' => 'Device 1' }
        ]
      }
    end

    before do
      allow(reader).to receive(:deduce_required_attributes).with(response).and_return({
        assets: [
          { id: 1, name: 'Asset 1' },
          { id: 2, name: 'Asset 2' }
        ],
        devices: [
          { id: 3, name: 'Device 1' }
        ]
      })
    end

    it 'creates lookup hash indexed by id' do
      result = reader.send(:create_records_lookup, response)

      expect(result).to eq({
        assets: {
          1 => { id: 1, name: 'Asset 1' },
          2 => { id: 2, name: 'Asset 2' }
        },
        devices: {
          3 => { id: 3, name: 'Device 1' }
        }
      })
    end
  end

  describe '#fetch_used_by' do
    let(:reader) { described_class.new(contract) }
    let(:user) { double('user', name: 'John Doe') }
    let(:users_relation) { double('users_relation') }

    before do
      allow(account).to receive(:all_users).and_return(users_relation)
    end

    context 'when user exists' do
      before do
        allow(users_relation).to receive(:find).with(100).and_return(user)
      end

      it 'returns user name' do
        result = reader.send(:fetch_used_by, 100)
        expect(result).to eq('John Doe')
      end
    end

    context 'when user does not exist' do
      before do
        allow(users_relation).to receive(:find).with(999).and_raise(ActiveRecord::RecordNotFound)
      end

      it 'raises ActiveRecord::RecordNotFound' do
        expect { reader.send(:fetch_used_by, 999) }.to raise_error(ActiveRecord::RecordNotFound)
      end
    end

    context 'when user exists but has no name' do
      let(:user_without_name) { double('user', name: nil) }

      before do
        allow(users_relation).to receive(:find).with(100).and_return(user_without_name)
      end

      it 'returns nil' do
        result = reader.send(:fetch_used_by, 100)
        expect(result).to be_nil
      end
    end
  end

  describe '#fetch_department' do
    let(:reader) { described_class.new(contract) }
    let(:department) { double('department', name: 'IT Department') }
    let(:departments_relation) { double('departments_relation') }

    before do
      allow(account).to receive(:departments).and_return(departments_relation)
    end

    context 'when department exists' do
      before do
        allow(departments_relation).to receive(:find).with(200).and_return(department)
      end

      it 'returns department name' do
        result = reader.send(:fetch_department, 200)
        expect(result).to eq('IT Department')
      end
    end

    context 'when department does not exist' do
      before do
        allow(departments_relation).to receive(:find).with(999).and_raise(ActiveRecord::RecordNotFound)
      end

      it 'raises ActiveRecord::RecordNotFound' do
        expect { reader.send(:fetch_department, 999) }.to raise_error(ActiveRecord::RecordNotFound)
      end
    end

    context 'when department exists but has no name' do
      let(:department_without_name) { double('department', name: nil) }

      before do
        allow(departments_relation).to receive(:find).with(200).and_return(department_without_name)
      end

      it 'returns nil' do
        result = reader.send(:fetch_department, 200)
        expect(result).to be_nil
      end
    end
  end

  describe '#transform_impact' do
    let(:reader) { described_class.new(contract) }

    context 'when impact is a string' do
      it 'capitalizes the string' do
        result = reader.send(:transform_impact, 'high')
        expect(result).to eq('High')
      end

      it 'handles mixed case strings' do
        result = reader.send(:transform_impact, 'mEdIuM')
        expect(result).to eq('Medium')
      end

      it 'handles empty strings' do
        result = reader.send(:transform_impact, '')
        expect(result).to eq('')
      end
    end

    context 'when impact is a number' do
      before do
        stub_const('Cmdb::ConfigItem', Class.new)
        allow(Cmdb::ConfigItem).to receive(:business_impact_list).and_return({
          1 => 'Low',
          2 => 'Medium',
          3 => 'High',
          4 => 'Critical'
        })
      end

      it 'looks up the impact from business_impact_list' do
        result = reader.send(:transform_impact, 2)
        expect(result).to eq('Medium')
      end

      it 'handles unknown impact numbers' do
        result = reader.send(:transform_impact, 999)
        expect(result).to be_nil
      end
    end

    context 'when impact is nil' do
      it 'returns nil' do
        result = reader.send(:transform_impact, nil)
        expect(result).to be_nil
      end
    end
  end

  # Integration test to ensure all parts work together
  describe 'integration test' do
    let(:integration_contract) { create_license(vendor_id: vendor.id, application_id: application.id) }
    let(:contract_items) do
      [
        double('contract_item', id: 1, item_type: 2, item_id: 101), # asset
        double('contract_item', id: 2, item_type: 3, item_id: 201)  # device
      ]
    end

    let(:api_response) do
      {
        assets: [
          { 'asset_id' => 101, 'name' => 'Laptop 1', 'user_id' => 100, 'impact' => 'high' }
        ],
        devices: [
          { 'device_id' => 201, 'name' => 'Server 1', 'department_id' => 200, 'impact' => 2 }
        ]
      }
    end

    let(:user) { double('user', name: 'John Doe') }
    let(:department) { double('department', name: 'IT Department') }

    before do
      allow(integration_contract).to receive_message_chain(:contract_items, :where, :select).and_return(contract_items)
      allow(config_items_reader_service).to receive(:list).and_return(api_response)

      allow(account).to receive_message_chain(:all_users, :find).with(100).and_return(user)
      allow(account).to receive_message_chain(:departments, :find).with(200).and_return(department)

      stub_const('Cmdb::ConfigItem', Class.new)
      allow(Cmdb::ConfigItem).to receive(:business_impact_list).and_return({ 2 => 'Medium' })
    end

    it 'processes the complete flow successfully' do
      reader = described_class.new(integration_contract)
      result = reader.call

      expect(result).to be_a(Hash)
      expect(result[:items]).to eq(contract_items)
      expect(result[:records_lookup]).to have_key(:assets)
      expect(result[:records_lookup]).to have_key(:devices)

      # Check asset lookup
      asset_lookup = result[:records_lookup][:assets][101]
      expect(asset_lookup[:id]).to eq(101)
      expect(asset_lookup[:name]).to eq('Laptop 1')
      expect(asset_lookup[:used_by]).to eq('John Doe')
      expect(asset_lookup[:impact]).to eq('High')

      # Check device lookup
      device_lookup = result[:records_lookup][:devices][201]
      expect(device_lookup[:id]).to eq(201)
      expect(device_lookup[:name]).to eq('Server 1')
      expect(device_lookup[:department]).to eq('IT Department')
      expect(device_lookup[:impact]).to eq('Medium')
    end
  end
end
