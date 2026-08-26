# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Itam::Services::Cmdb::BuildingsReader, type: :service do
  let(:user) { User.first }
  let(:location_ids) { [1, 2, 3] }
  let(:mock_api_client) { instance_double(Itam::Utils::ApiClientService) }
  let(:buildings_check_endpoint) { Itam::AuthGateway::Device42Core::Constants::ENDPOINTS[:buildings_check] }
  let(:service) { described_class.new }

  before do
    user.make_current
    allow(Itam::Utils::ApiClientService).to receive(:new).and_return(mock_api_client)
  end

  describe '#check_locations' do
    it 'makes POST request with location_ids in payload' do
      payload = { location_ids: location_ids }
      expect(mock_api_client).to receive(:post)
        .with(payload.to_json, buildings_check_endpoint)
        .and_return({ 'buildings_present' => 'true' })

      result = service.check_locations(location_ids)

      expect(result).to eq({ 'buildings_present' => 'true' })
    end

    it 'returns the raw API response' do
      payload = { location_ids: location_ids }
      api_response = { 'buildings_present' => 'false' }
      expect(mock_api_client).to receive(:post)
        .with(payload.to_json, buildings_check_endpoint)
        .and_return(api_response)

      result = service.check_locations(location_ids)

      expect(result).to eq(api_response)
    end

    it 'handles empty location_ids array' do
      payload = { location_ids: [] }
      expect(mock_api_client).to receive(:post)
        .with(payload.to_json, buildings_check_endpoint)
        .and_return({ 'buildings_present' => 'false' })

      result = service.check_locations([])

      expect(result).to eq({ 'buildings_present' => 'false' })
    end

    it 'handles large location_ids array' do
      large_location_ids = (1..1000).to_a
      payload = { location_ids: large_location_ids }
      expect(mock_api_client).to receive(:post)
        .with(payload.to_json, buildings_check_endpoint)
        .and_return({ 'buildings_present' => 'true' })

      result = service.check_locations(large_location_ids)

      expect(result).to eq({ 'buildings_present' => 'true' })
    end
  end
end
