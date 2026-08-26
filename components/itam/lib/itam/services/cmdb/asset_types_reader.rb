# frozen_string_literal: true
require_relative 'base_reader'

module Itam
  module Services
    module Cmdb
      class AssetTypesReader < BaseReader
        KEY_NAMES = {
          id: 'id',
          name: 'name'
        }

        def initialize
          super(endpoint: :asset_types)
        end

        def filter_and_pluck(filters:, page: nil, per_page: nil, keys:[KEY_NAMES[:id], KEY_NAMES[:name]])
          response = filter(filters: filters, page: page, per_page: per_page)
          data = response.dig('asset_types') || []
          keys.present? ? pluck_keys_from_response(data, keys) : data
        end

        private

        def empty_collection
          { asset_types: [] }
        end
      end
    end
  end
end
