# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Itam::Utils::ApiClientService do
  it 'should return all config items from D42 without query params' do
    User.first.make_current
    d42_config_items_response = {'resources' => [{'name' => 'rescource 1', 'id' => 1}], 'assets' => [{'name' => 'asset 1', 'asset_id' => 1}], 'businessapps' => [{'name' => 'businessapp 1', 'businessapp_id' => 1}], 'devices' => [{'name' => 'device 1', 'device_id' => 1}]}
    allow(RestClient::Request).to receive(:execute).and_return(double('response', code: 200, body: d42_config_items_response.to_json))
    response = described_class.new.get({}, '/device42/api/2.0/channel/config-items')
    expect(response).to include(d42_config_items_response)
  end

  it 'should return true when buildings exist' do
    User.first.make_current
    location_ids = Array.new(3) { Faker::Number.number(digits: 4) }
    d42_buildings_check_response = { 'buildings_exist' => true }
    allow(RestClient::Request).to receive(:execute).and_return(double('response', code: 200, body: d42_buildings_check_response.to_json))
    response = described_class.new.post({ location_ids: location_ids }, '/device42/api/2.0/channel/buildings/check')
    expect(response).to include(d42_buildings_check_response)
  end

  describe '#put' do
    it 'builds url with id and calls make_request with PUT (build_url with id, put method)' do
      User.first.make_current
      devices_endpoint = Itam::AuthGateway::Device42Core::Constants::ENDPOINTS[:devices]
      device_id = Faker::Number.unique.number(digits: 5)
      department_id = Faker::Number.number(digits: 3)
      body = "state=In+Stock&department_id=#{department_id}"
      headers = { 'Content-Type' => 'application/x-www-form-urlencoded' }
      expected_url = "#{devices_endpoint}/#{device_id}/"

      proxy_double = instance_double(Itam::AuthGateway::Device42Core::ProxyService)
      allow(Itam::AuthGateway::Device42Core::ProxyService).to receive(:new).with(body, expected_url, :PUT, headers).and_return(proxy_double)
      allow(proxy_double).to receive(:perform).and_return(double(body: '{}'))

      response = described_class.new.put(device_id, body, devices_endpoint, headers)

      expect(devices_endpoint).to eq(Itam::AuthGateway::Device42Core::Constants::ENDPOINTS[:devices])
      expect(Itam::AuthGateway::Device42Core::ProxyService).to have_received(:new).with(body, expected_url, :PUT, headers)
      expect(response).to eq({})
    end
  end
end
