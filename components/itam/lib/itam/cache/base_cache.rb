# frozen_string_literal: true
module Itam
  module Cache
    class BaseCache
      class << self
        include Itam::Constants

        def fetch_data(query_params = {},  columns = [], options = {})
          Rails.logger.info("module = #{name}, method = fetch data from device42, query_params =  #{query_params}")
          response = make_api_request(query_params, columns, options)
          # stores the item names in RequestStore
          store_item_data_in_request_store(response, [:name])
          response
        end

        def clear_fetched_data(cache_key)
          Rails.logger.info("module = itam cache, method = clear request store cache #{cache_key}")
          RequestStore.store[cache_key.to_sym] = nil
        end

        def fetch_data_from_cache(cache_key)
          Rails.logger.info("module = itam cache, method = fetching from request store cache #{cache_key}")
          RequestStore.store[cache_key.to_sym]
        end

        private

        # @param response [Hash] The response hash from the D42 API.
        def store_item_data_in_request_store(response, fields)
          return if response.blank?
          RequestStore.store[:item_data] ||= {}.with_indifferent_access
          RequestStore.store[:item_data].merge!(collect_data_from_response(response, fields))
        end

        # @param response [Hash] The parsed response from the D42 API.
        # @param fields [Array<Symbol>] The list of fields to extract for each item.
        # @return [Hash] A hash where each key is the CI category and the value is a hash of item IDs and their corresponding fields.
        # @example
        #   {
        #     "business_services": { 1 => { name: "Business App 1" } },
        #     "assets": { 3 => { name: "Asset 1" } },
        #     "devices": { 5 => { name: "Device 1" } },
        #     "resources": { 7 => { name: "Resource 1" } }
        #   }
        def collect_data_from_response(response, fields)
          raise NotImplementedError, "Subclasses must implement #collect_data_from_response"
        end
      end
    end
  end
end
