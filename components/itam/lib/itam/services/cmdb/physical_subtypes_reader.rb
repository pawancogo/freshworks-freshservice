# frozen_string_literal: true
require_relative 'base_reader'

module Itam
  module Services
    module Cmdb
      class PhysicalSubtypesReader < BaseReader
        KEY_NAMES = {
          id: 'physical_subtype_id',
          name: 'name'
        }

        def initialize
          super(endpoint: :physical_subtypes)
        end

        def filter_and_pluck(filters:, page: nil, per_page: nil, keys:[KEY_NAMES[:id], KEY_NAMES[:name]])
          response = filter(filters: filters, page: page, per_page: per_page)
          data = response.dig('physical_subtypes') || []
          keys.present? ? pluck_keys_from_response(data, keys) : data
        end

        private

        def empty_collection
          { physical_subtypes: [] }
        end
      end
    end
  end
end
