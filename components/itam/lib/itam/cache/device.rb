# frozen_string_literal: true
require_relative 'base_cache'

module Itam
  module Cache
    class Device < BaseCache
      class << self
        def reader_class
          Itam::Services::Cmdb::DevicesReader
        end

        def fetch_data(query_params = {},  columns = [], options = {}, reader: reader_class.new)
          make_api_request(query_params, columns, options, reader)
        end

        def filter_and_pluck(filters:, page: nil, per_page: nil, keys:[Itam::Services::Cmdb::DevicesReader::KEY_NAMES[:id], Itam::Services::Cmdb::DevicesReader::KEY_NAMES[:name]])
          response = reader_class.new.filter_and_pluck(filters: filters, page: page, per_page: per_page, keys: keys)
          store_item_data_in_request_store(response, [Itam::Services::Cmdb::DevicesReader::KEY_NAMES[:name]])
          response
        end

        def make_api_request(query_params, columns, options, reader)
          response = reader.list(query_params, columns, options)
          store_item_data_in_request_store(reader.devices, [Itam::Services::Cmdb::DevicesReader::KEY_NAMES[:name]])
          response
        end

        def collect_data_from_response(response, fields = [])
          ci_category = CONFIG_ITEM_NAMES_BY_API_KEYS[:devices]
          result = response.each_with_object({}) do |device, hash|
            hash[device[Itam::Services::Cmdb::DevicesReader::KEY_NAMES[:id]].to_i] = fields.index_with do |field|
              (field == :name) ? device[Itam::Services::Cmdb::DevicesReader::KEY_NAMES[:name]] : device[field.to_s]
            end
          end
          { ci_category => result }
        end
      end
    end
  end
end
