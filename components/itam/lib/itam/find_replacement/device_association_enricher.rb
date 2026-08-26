# frozen_string_literal: true
module Itam
  module FindReplacement
    # Enriches device hashes with associated Freshservice data (e.g. location name).
    class DeviceAssociationEnricher
      DEFAULT_CONFIG = {
        location_id: {
          association_name: 'cmdb_locations',
          id_field: 'id',
          name_field: 'name',
          field_name: 'location_name'
        }
      }.with_indifferent_access.freeze

      # @param devices [Array<Hash>] device hashes (modified in place)
      # @param account [Account]
      # @param config [Hash] association config (default: DEFAULT_CONFIG)
      # @return [Array<Hash>] same devices with enriched fields
      def self.call(devices, account:, config: DEFAULT_CONFIG)
        new(account: account, config: config).call(devices)
      end

      def initialize(account:, config: DEFAULT_CONFIG)
        @account = account
        @config = config.with_indifferent_access
      end

      def call(devices)
        return devices if devices.blank?
        @config.each do |association_field, association_field_info|
          ids = pluck_field(devices, association_field)
          next if ids.blank?
          id_to_name = @account.public_send(association_field_info[:association_name])
            .where(association_field_info[:id_field] => ids)
            .pluck(association_field_info[:id_field], association_field_info[:name_field])
            .to_h
          devices.each do |device|
            device[association_field_info[:field_name]] = id_to_name[device[association_field.to_s]]
          end
        end
        devices
      end

      private

      def pluck_field(devices, field_name)
        devices.map { |d| d[field_name.to_s] }.compact.uniq
      end
    end
  end
end
