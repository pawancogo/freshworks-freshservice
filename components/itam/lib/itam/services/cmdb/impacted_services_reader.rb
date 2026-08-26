# frozen_string_literal: true
module Itam
  module Services
    module Cmdb
      class ImpactedServicesReader < ApplicationService
        include Itam::AuthGateway::Device42Core::Constants
        include Itam::Constants

        def list(query_params = {}, options = {})
          query = build_qparams(query_params, options)
          uri = ENDPOINTS[:impacted_services]
          Itam::Utils::ApiClientService.new.get(query, uri).with_indifferent_access
        end

        private

        def build_qparams(query_params, options)
          query = query_params.dup
          query[:page] = options[:page] || DEFAULT_PAGINATE_OPTIONS[:page]
          query[:per_page] = options[:per_page] || DEFAULT_PAGINATE_OPTIONS[:per_page]
          query[:types] = query[:types] if query[:types].present?
          query[:level] = options[:level] || DEFAULT_SERVICE_IMPACTS_LEVEL
          format_query(query) # Sample: {level: 5, types: "businessapp", page: 1, per_page: 1000}
        end

        def format_query(query)
          query.transform_values do |v|
            v.is_a?(Array) ? v.join(',') : v
          end
        end
      end
    end
  end
end
