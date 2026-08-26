# frozen_string_literal: true
require_relative 'base_reader'

module Itam
  module Services
    module Cmdb
      class AssetsReader < BaseReader
        KEY_NAMES = {
          id: 'asset_id',
          name: 'name'
        }

        def initialize
          super(endpoint: :assets)
        end

        def filter_and_pluck(filters:, page: nil, per_page: nil, keys:[KEY_NAMES[:id], KEY_NAMES[:name]])
          response = filter(filters: filters, page: page, per_page: per_page)
          data = response.dig('assets') || []
          keys.present? ? pluck_keys_from_response(data, keys) : data
        end

        private

        def empty_collection
          { assets: [] }
        end
      end
    end
  end
end
