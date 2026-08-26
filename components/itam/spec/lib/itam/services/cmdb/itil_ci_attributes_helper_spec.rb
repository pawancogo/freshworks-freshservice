# frozen_string_literal: true

require_relative '../../../../spec_helper'

RSpec.describe Itam::Services::Cmdb::ItilCiAttributesHelper, type: :service do
  describe '.populate_itil_ci_attributes' do
    let(:target_hash) { {} }
    let(:item) { double('item') }

    let(:asset_request) { double('cmdb_request', item_type: Itam::Cmdb::Request::ITEM_TYPE[:assets], item_id: 1) }
    let(:device_request) { double('cmdb_request', item_type: Itam::Cmdb::Request::ITEM_TYPE[:devices], item_id: 2) }
    let(:resource_request) { double('cmdb_request', item_type: Itam::Cmdb::Request::ITEM_TYPE[:resources], item_id: 3) }
    let(:business_service_request) { double('cmdb_request', item_type: Itam::Cmdb::Request::ITEM_TYPE[:business_services], item_id: 4) }

    before do
      allow(item).to receive(:cmdb_requests).and_return(
        [asset_request, device_request, resource_request, business_service_request]
      )
    end

    it 'populates ci_ids from cmdb_requests' do
      described_class.populate_itil_ci_attributes(target_hash, item)
      expect(target_hash[:asset_ids]).to eq([1])
      expect(target_hash[:device_ids]).to eq([2])
      expect(target_hash[:resource_ids]).to eq([3])
    end
  end

  describe '.map_flat_entity_keys_to_itam_cmdb_requests!' do
    let(:flat_entity_keys) { Itam::Constants::ALLOWED_ITAM_QUERY_FIELD_NAMES }

    context 'when no matching keys are present in params_subhash' do
      it 'returns nil without modifying params_subhash' do
        params = { foo: 'bar' }
        result = described_class.map_flat_entity_keys_to_itam_cmdb_requests!(params)
        expect(result).to be_nil
        expect(params).to eq({ foo: 'bar' })
      end

      it 'does not add device42_cmdb_requests_attributes key' do
        params = { unrelated_key: 'value' }
        described_class.map_flat_entity_keys_to_itam_cmdb_requests!(params)
        expect(params).not_to have_key(:device42_cmdb_requests_attributes)
      end
    end

    context 'when values are blank' do
      it 'does not include keys with nil values' do
        params = { 'asset_ids' => nil, 'device_ids' => [1] }
        described_class.map_flat_entity_keys_to_itam_cmdb_requests!(params)
        expect(params[:device42_cmdb_requests_attributes]).to eq({ 'device_ids' => [1] })
        expect(params[:device42_cmdb_requests_attributes]).not_to have_key('asset_ids')
      end

      it 'does not include keys with empty array values' do
        params = { 'asset_ids' => [], 'device_ids' => [1] }
        described_class.map_flat_entity_keys_to_itam_cmdb_requests!(params)
        expect(params[:device42_cmdb_requests_attributes]).to eq({ 'device_ids' => [1] })
        expect(params[:device42_cmdb_requests_attributes]).not_to have_key('asset_ids')
      end
    end

    context 'when device42_cmdb_requests_attributes already exists' do
      it 'preserves existing device42_cmdb_requests_attributes and merges new values' do
        params = {
          device42_cmdb_requests_attributes: { 'existing_key' => 'existing_value' },
          'asset_ids' => [1, 2]
        }
        described_class.map_flat_entity_keys_to_itam_cmdb_requests!(params)
        expect(params[:device42_cmdb_requests_attributes]).to eq({
          'existing_key' => 'existing_value',
          'asset_ids' => [1, 2]
        })
      end
    end

    context 'when device42_cmdb_requests_attributes does not exist' do
      it 'initializes device42_cmdb_requests_attributes as empty hash' do
        params = { 'asset_ids' => [1] }
        described_class.map_flat_entity_keys_to_itam_cmdb_requests!(params)
        expect(params).to have_key(:device42_cmdb_requests_attributes)
      end
    end

    context 'when all allowed keys are present' do
      it 'moves all allowed keys into device42_cmdb_requests_attributes' do
        params = {
          'asset_ids' => [1],
          'businessapp_ids' => [2],
          'device_ids' => [3],
          'resource_ids' => [4]
        }
        described_class.map_flat_entity_keys_to_itam_cmdb_requests!(params)
        expect(params[:device42_cmdb_requests_attributes]).to eq({
          'asset_ids' => [1],
          'businessapp_ids' => [2],
          'device_ids' => [3],
          'resource_ids' => [4]
        })
        flat_entity_keys.each { |key| expect(params).not_to have_key(key) }
      end
    end
  end
end
