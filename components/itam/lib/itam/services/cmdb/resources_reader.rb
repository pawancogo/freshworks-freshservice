# frozen_string_literal: true
require_relative 'base_reader'

module Itam
  module Services
    module Cmdb
      class ResourcesReader < BaseReader
        KEY_NAMES = {
          id: 'id',
          name: 'resource_name'
        }

        def initialize
          super(endpoint: :resources)
        end

        def filter_and_pluck(filters:, page: nil, per_page: nil, keys:[KEY_NAMES[:id], KEY_NAMES[:name]])
          response = filter(filters: filters, page: page, per_page: per_page)
          data = response.dig('resource') || []
          keys.present? ? pluck_keys_from_response(data, keys) : data
        end

        private

        def empty_collection
          { resource: [] }
        end
      end
    end
  end
end
