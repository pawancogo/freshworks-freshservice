# frozen_string_literal: true
require_relative 'base_cache'
module Itam
  module Cache
    class ConfigItem < BaseCache
      class << self
        def reader_class
          Itam::Services::Cmdb::ConfigItemsReader
        end

        def make_api_request(ci_hash, columns, options)
          response = reader_class.new.list(ci_hash, columns, options)
          store_api_response_in_request_store(response)
          response
        end

        def store_api_response_in_request_store(response)
          RequestStore.store[:itam_ci_list] ||= response
        end

        def collect_data_from_response(response, fields = [])
          response.each_with_object({}) do |(ci_category, items), result|
            next unless items.present? && CONFIG_ITEM_NAMES_BY_API_KEYS.value?(ci_category.to_s)
            result[ci_category] = items.each_with_object({}) do |item, item_hash|
              item_hash[item[ID_FIELDS_BY_CONFIG_ITEM_TYPES[ci_category.to_s]]] = fields.index_with do |field|
                (field == :name) ? item[NAME_FIELDS_BY_CONFIG_ITEM_TYPES[ci_category.to_s]] : item[field]
              end
            end
          end
        end
      end
    end
  end
end
