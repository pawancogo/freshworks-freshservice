# frozen_string_literal: true
require_relative 'base_reader'

module Itam
  module Services
    module Cmdb
      class BusinessServicesReader < BaseReader
        KEY_NAMES = {
          id: 'businessapp_id',
          name: 'name'
        }

        def initialize
          super(endpoint: :business_services)
        end

        def filter_and_pluck(filters:, page: nil, per_page: nil, keys:[KEY_NAMES[:id], KEY_NAMES[:name]])
          response = filter(filters: filters, page: page, per_page: per_page)
          data = response.dig('businessapps') || []
          keys.present? ? pluck_keys_from_response(data, keys) : data
        end

        private

        def empty_collection
          { businessapps: [] }
        end
      end
    end
  end
end
