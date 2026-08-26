# frozen_string_literal: true
require_relative 'base_reader'

module Itam
  module Services
    module Cmdb
      class DevicesReader < BaseReader
        include Itam::Utils::QueryHelper

        attr_reader :devices, :meta

        KEY_NAMES = {
          id: 'device_id',
          name: 'name'
        }

        def initialize
          @devices, @meta = [], {}
          super(endpoint: :devices)
        end

        def list(args, columns = [], options = {})
          devices_response = {}
          begin
            response = Itam::Utils::ApiClientService.new.get(build_query_params(args, columns, options), ENDPOINTS[:devices]).with_indifferent_access
            Rails.logger.info("D42 Devices endpoint response: #{response}") # added for debugging purpose
            devices_response = parse_response(response, columns)
          rescue => e
            Rails.logger.error("Error while communicating to D42 to fetch devices for the account #{Account.current.id} | Message: #{e.message}")
            devices_response = {}
          end
          devices_response
        end

        def filter_and_pluck(filters:, page: nil, per_page: nil, keys:[KEY_NAMES[:id], KEY_NAMES[:name]])
          response = filter(filters: filters, page: page, per_page: per_page)
          data = response.dig('devices') || []
          keys.present? ? pluck_keys_from_response(data, keys) : data
        end

        private

        def empty_collection
          { devices: [] }
        end

        def parse_response(response, columns)
          @devices = response.dig('devices') || []
          @meta = response.dig('meta') || {}
          return [] if devices.empty?

          if columns.size == 1
            devices.map { |device| device[columns.first.to_s] }
          else
            devices.map do |device|
              columns.each_with_object({}) do |col, hash|
                col = col.to_s
                hash[col] = device[col]
              end
            end
          end
        end
      end
    end
  end
end
