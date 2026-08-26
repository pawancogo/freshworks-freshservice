# frozen_string_literal: true
require_relative 'base_cache'

module Itam
  module Cache
    class SoftwareComponent < BaseCache
      class << self
        def reader_class
          Itam::Services::Cmdb::SoftwareComponentsReader
        end

        def find(id, reader: reader_class.new)
          response = reader.find(id).with_indifferent_access
          process_response(response)
          response
        end

        def index(options = {}, reader: reader_class.new)
          response = reader.index(options).with_indifferent_access
          process_response(response)
          response
        end

        private

        def process_response(response)
          software_list = extract_software_list(response)
          store_item_data_in_request_store(software_list, [:name]) if software_list.present?
        end

        def extract_software_list(response)
          softwares = response.dig('software')
          return [] if softwares.blank?
          softwares.is_a?(Array) ? softwares : [softwares]
        end

        def collect_data_from_response(response, fields = [])
          ci_category = CONFIG_ITEM_NAMES_BY_API_KEYS[:softwares]
          result = response.each_with_object({}) do |item, hash|
            hash[item['id'].to_i] = fields.index_with do |field|
              item[field.to_s]
            end
          end
          { ci_category => result }
        end
      end
    end
  end
end
