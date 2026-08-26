# frozen_string_literal: true
module Cmdb::Client::SnmpAssetUpdateValidator
  private

  def snmp_asset_update_conflict?(args = {})
    matched_asset_serial_number = args[:asset_serial_number]
    serial_no_conflict?(matched_asset_serial_number) || mac_address_conflict?(args)
  end

  def mac_address_conflict?(args = {})
    primary_mac_address = args[:matched_asset].primary_mac_address
    return false if primary_mac_address.blank?
    !discovered_mac_addresses(args[:discovery_payload]).include?(primary_mac_address)
  end

  def discovered_mac_addresses(discovery_payload)
    discovery_payload['Components'].try(:[], 'interface').collect { |interface| interface['mac_address'] if interface['mac_address'].present? && valid_mac_address?(interface['mac_address']) }.compact
  end
end
