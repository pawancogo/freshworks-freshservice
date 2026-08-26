# frozen_string_literal: true

require_relative 'application_controller'

module StatusPage
  module Accounts
    class DisruptionsController < ApplicationController
      around_replica_for(actions: %i[index])

      def index
        response = make_proxy_call(:GET, nil, build_endpoint_with_params)
        render_data(JSON.parse(response.body), status: response.code)
      end

      private

      def build_endpoint_with_params
        base_endpoint = Constants::ENDPOINTS[endpoint_key][:collection]
        query_param = { external_display_id: entity_id }

        "#{base_endpoint}?#{query_param.to_query}"
      end
    end
  end
end
