# frozen_string_literal: true

# Helper class to fetch different device information such ip address, mac address from device payload coming through agent/probe.
module Cmdb
  module Client
    class DeviceInfoProvider
      def initialize(item_payload)
        @item = item_payload
      end

      def ip_address
        ip_addresses = []
        if item["Components"].try(:[], "network_adapter").present?
          item["Components"]["network_adapter"].each do |value|
            ip_addresses << value["ip_addr"] if value["ip_addr"].present?
          end
        end
        truncate_ip_address((ip_addresses - ["-"]).join(','))
      end

      def os_name
        item["OperatingSystem"]["os"]
      end

      def mac_address
        component = item["Components"]
        mac_address = item['Device']['mac_address']
        mac_address = (component["interface"]&.first && component["interface"][0]["mac_address"].presence) || (component["network_adapter"]&.first && component["network_adapter"][0]["mac_address"].presence) if mac_address.blank? && component.present?
        mac_address
      end

      def cpu_speed
        item["Components"]["processor"].first["cpu_speed"] if item["Components"].present? && item["Components"]["processor"].present?
      end

      def cpu_core_count
        no_of_cores = 0
        item["Components"]["processor"].each { |processor| no_of_cores += processor["no_of_cores"].to_i } if item["Components"].present? && item["Components"]["processor"].present?
        no_of_cores
      end

      private

      attr_reader :item

      def truncate_ip_address(value)
        return value if value.length <= Cmdb::Discovery::Constants::TEXT_FIELD_MAX_LENGTH
        last_ip_value = value.truncate(Cmdb::Discovery::Constants::TEXT_FIELD_MAX_LENGTH, omission: '').rindex(',')
        value.truncate(last_ip_value, omission: '')
      end
    end
  end
end
