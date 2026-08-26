# frozen_string_literal: true

module Workato
  module Connection
    def fetch_connections(options = {})
      filters = {id:  @external_id }
      [:folder_id, :provider].each do |param|
        next if options[param].blank?
        filters[param] = options[param]
      end
      http_parameter = construct_params_for_http(:fetch_connections, filters)
      res_data = process_request(http_parameter)
      res_data.try(:[], :result)
    end

    def update_connection(options = {})
      http_parameter = construct_params_for_http(:update_connection, { id: @external_id,
          connection_id: options[:id],
          body: options[:body]
      })
      process_request(http_parameter)
    end
  end
end
