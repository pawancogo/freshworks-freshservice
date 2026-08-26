# frozen_string_literal: true
require_relative 'base_cache'
module Itam
  module Cache
    class ImpactedService < BaseCache
      class << self
        def reader_class
          Itam::Services::Cmdb::ImpactedServicesReader
        end

        def make_api_request(ci_hash, columns, options)
          reader_class.new.list(ci_hash, options)
        end

        def collect_data_from_response(response, fields = [])
          return {} if response['associations'].blank?
          response['associations'].each_with_object({}) do |item, result|
            ci_category = CONFIG_ITEM_NAMES_BY_API_KEYS[item['type'].pluralize]
            result[ci_category] ||= {}
            result[ci_category][item['id'].to_i] = fields.index_with do |field|
              item[field]
            end
          end
        end
      end
    end
  end
end
