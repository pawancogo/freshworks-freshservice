# frozen_string_literal: true
require_relative '../../../spec_helper'
RSpec.describe Cmdb::Client::CloudCiService do
  include Cmdb::DiscoveryHelper

  it 'should return ip_address value present inside network_adapter' do
    discovery_payload = discovery_device_data
    discovery_payload['items'][0].deep_stringify_keys!
    expected_ip_addres = discovery_payload['items'][0]["Components"]["network_adapter"][0]['ip_addr']
    actual_ip_address = Cmdb::Client::DeviceInfoProvider.new(discovery_payload['items'][0]).ip_address
    expect(actual_ip_address).to be_eql(expected_ip_addres)
  end

  it 'should return blank ip_address if ip_address value is not present inside network_adapter' do
    discovery_payload = discovery_device_data
    discovery_payload['items'][0].deep_stringify_keys!
    discovery_payload['items'][0]["Components"]["network_adapter"][0].delete('ip_addr') # removing ip_address from network adapter
    actual_ip_address = Cmdb::Client::DeviceInfoProvider.new(discovery_payload['items'][0]).ip_address
    expect(actual_ip_address).to be_empty
  end

  it 'should truncate ip_address if ip_address values size is greater than 255' do
    components = components_payload
    components[:network_adapter] = components[:network_adapter] * 23 # making ip address values more than 255 chars
    discovery_payload = discovery_device_data(Components: components)
    discovery_payload['items'][0].deep_stringify_keys!
    actual_ip_address = Cmdb::Client::DeviceInfoProvider.new(discovery_payload['items'][0]).ip_address
    expect(actual_ip_address.length).to be <= Cmdb::Discovery::Constants::TEXT_FIELD_MAX_LENGTH
  end

  it 'should return cpu_core_count value present in discovery_payload' do
    discovery_payload = discovery_device_data
    discovery_payload['items'][0].deep_stringify_keys!
    expected_cpu_core_count = discovery_payload['items'][0]["Components"]["processor"][0]['no_of_cores'].to_i
    actual_cpu_core_count = Cmdb::Client::DeviceInfoProvider.new(discovery_payload['items'][0]).cpu_core_count
    expect(actual_cpu_core_count).to be_eql(expected_cpu_core_count)
  end

  it 'should return cpu_core_count value as 0 if components is present in discovery_payload' do
    discovery_payload = discovery_device_data(Components: {})
    discovery_payload['items'][0].deep_stringify_keys!
    actual_cpu_core_count = Cmdb::Client::DeviceInfoProvider.new(discovery_payload['items'][0]).cpu_core_count
    expect(actual_cpu_core_count).to be_eql(0)
  end

  it 'should return cpu_core_count value as 0 if processor info is not present inside components' do
    components = components_payload
    components.delete(:processor)
    discovery_payload = discovery_device_data(Components: components)
    discovery_payload['items'][0].deep_stringify_keys!
    actual_cpu_core_count = Cmdb::Client::DeviceInfoProvider.new(discovery_payload['items'][0]).cpu_core_count
    expect(actual_cpu_core_count).to be_eql(0)
  end

  it 'should return cpu_speed value present in discovery_payload' do
    discovery_payload = discovery_device_data
    discovery_payload['items'][0].deep_stringify_keys!
    expected_cpu_speed = discovery_payload['items'][0]["Components"]["processor"][0]['cpu_speed']
    actual_cpu_speed = Cmdb::Client::DeviceInfoProvider.new(discovery_payload['items'][0]).cpu_speed
    expect(actual_cpu_speed).to be_eql(expected_cpu_speed)
  end

  it 'should return empty cpu_speed if components is present in discovery_payload' do
    discovery_payload = discovery_device_data(Components: {})
    discovery_payload['items'][0].deep_stringify_keys!
    actual_cpu_speed = Cmdb::Client::DeviceInfoProvider.new(discovery_payload['items'][0]).cpu_speed
    expect(actual_cpu_speed).to be_nil
  end

  it 'should return empty cpu_speed if processor info is not present inside components' do
    components = components_payload
    components.delete(:processor)
    discovery_payload = discovery_device_data(Components: components)
    discovery_payload['items'][0].deep_stringify_keys!
    actual_cpu_speed = Cmdb::Client::DeviceInfoProvider.new(discovery_payload['items'][0]).cpu_speed
    expect(actual_cpu_speed).to be_nil
  end

  it 'should return mac_address present inside device info in discovery_payload' do
    discovery_payload = discovery_device_data
    discovery_payload['items'][0].deep_stringify_keys!
    discovery_payload['items'][0]["Device"]["mac_address"] = "1a:2b:3c"
    expected_mac_address = "1a:2b:3c"
    actual_mac_address = Cmdb::Client::DeviceInfoProvider.new(discovery_payload['items'][0]).mac_address
    expect(actual_mac_address).to be_eql(expected_mac_address)
  end

  it 'should return mac_address present inside network_adapter in discovery_payload' do
    discovery_payload = discovery_device_data
    discovery_payload['items'][0].deep_stringify_keys!
    expected_mac_address = discovery_payload['items'][0]["Components"]["network_adapter"][0]["mac_address"]
    actual_mac_address = Cmdb::Client::DeviceInfoProvider.new(discovery_payload['items'][0]).mac_address
    expect(actual_mac_address).to be_eql(expected_mac_address)
  end

  it 'should return mac_address from interface present in discovery_payload' do
    discovery_payload = discovery_device_data
    discovery_payload['items'][0].deep_stringify_keys!
    test_mac_address = '1234.3456.5678'
    discovery_payload['items'][0]["Components"]["interface"] = [{'mac_address' => test_mac_address } ]
    actual_mac_address = Cmdb::Client::DeviceInfoProvider.new(discovery_payload['items'][0]).mac_address
    expect(actual_mac_address).to be_eql(test_mac_address)
  end

  it 'should return empty mac_address if network_adapter is not present in discovery_payload' do
    discovery_payload = discovery_device_data
    discovery_payload['items'][0].deep_stringify_keys!
    discovery_payload['items'][0]["Components"].delete("network_adapter")
    actual_mac_address = Cmdb::Client::DeviceInfoProvider.new(discovery_payload['items'][0]).mac_address
    expect(actual_mac_address).to be_nil
  end

  it 'should return empty mac_address if components is not present in discovery_payload' do
    discovery_payload = discovery_device_data(Components: {})
    discovery_payload['items'][0].deep_stringify_keys!
    actual_mac_address = Cmdb::Client::DeviceInfoProvider.new(discovery_payload['items'][0]).mac_address
    expect(actual_mac_address).to be_nil
  end
end
