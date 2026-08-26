# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Itam::Services::Cmdb::ConfigItemsReader do
  it 'should return config items from D42 with all columns when no columns are provided' do
    User.first.make_current
    d42_config_items_response = {devices: [{'name' => 'device 1', 'device_id' => 1, 'serial_no' => 'null', 'asset_no' => 'null', 'preferred_alias' => 'null', 'device_url' => '/api/api/1.0/devices/id/34/', 'device_id' => '34', 'type' => 'physical', 'uuid' => '07FCE572-B2B3-B44C-BB1C-6799B509CC31'}], resources: [], assets: [], businessapps: []}
    allow(RestClient::Request).to receive(:execute).and_return(double('response', code: 200, body: d42_config_items_response.to_json))
    response = described_class.new.list({ devices: [1], business_services: [], assets: [], resources: []})
    expect(response[:devices].first).to include(d42_config_items_response[:devices].first)
  end
end
