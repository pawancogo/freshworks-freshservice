# frozen_string_literal: true
module Itam
  module Services
    module Cmdb
      class BaseReader < ApplicationService
        include Itam::AuthGateway::Device42Core::Constants
        include Itam::Constants

        attr_reader :endpoint

        def initialize(endpoint:)
          @endpoint = endpoint
        end

        # Accepts ONLY a Hash:
        #   { id: [735, 567], 'model.id': 45 }
        # Produces:
        #   "id in (735, 567) AND model.id = 45"
        def filter(filters:, page: nil, per_page: nil, order_by: nil, order_type: nil, include_cols: nil)
          raise ArgumentError, 'filters must be a Hash' unless filters.is_a?(Hash)

          # Extract the actual filters hash if it's nested
          actual_filters = filters.key?(:filters) ? filters[:filters] : filters

          filter_str = build_filter_string(actual_filters)
          return empty_collection if filter_str.blank?
          index(page: page, per_page: per_page, filter: filter_str, order_by: order_by, order_type: order_type, include_cols: include_cols)
        end

        def index(options = {})
          query = build_query(options)
          Itam::Utils::ApiClientService.new.get(query, ENDPOINTS.fetch(endpoint))
        end

        def find(id)
          Itam::Utils::ApiClientService.new.get({}, "#{ENDPOINTS.fetch(endpoint)}/#{id}")
        end

        def filter_response_root_key
          empty_collection.keys.first.to_s
        end

        private

        def build_query(options)
          {
            page: options[:page] || DEFAULT_PAGINATE_OPTIONS[:page],
            per_page: options[:per_page] || DEFAULT_PAGINATE_OPTIONS[:per_page],
            filter: options[:filter],
            order_by: options[:order_by],
            order_type: options[:order_type],
            include_cols: options[:include_cols],
          }.compact
        end

        def build_filter_string(filters_hash)
          clauses = filters_hash.each_with_object([]) do |(field, value), arr|
            next if value.blank?
            if value.is_a?(Array)
              # Join array values as comma-separated list
              format_string_elements(value)
              vals = value.join(', ')
              arr << "#{field} in (#{vals})"
            else
              # Single value becomes equality
              value = append_quotes_to_string_value(value) if value.is_a?(String)
              arr << "#{field} = #{value}"
            end
          end
          clauses.join(' AND ')
        end

        def format_string_elements(value)
          i = 0
          while i < value.length
            value[i] = append_quotes_to_string_value(value[i]) if value[i].is_a?(String)
            i += 1
          end
        end

        # Override in subclass if API returns different root key
        def empty_collection
          {}
        end

        def append_quotes_to_string_value(value)
          '"' + value + '"'
        end

        def pluck_keys_from_response(data, keys_to_pluck)
          data.map { |item| item.slice(*keys_to_pluck) }
        end
      end
    end
  end
end
