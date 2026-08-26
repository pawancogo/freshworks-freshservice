# frozen_string_literal: true

module ServiceHelpers
  class FreshreleaseServiceClient
    attr_reader :headers, :params, :method, :url, :handler, :options

    def initialize(headers, params, method, url, handler, options = {})
      @headers = headers
      @params = params
      @method = method
      @url = url
      @handler = handler
      @options = options
    end

    def make_request
      rest_client_params = {
        method: method,
        url: url,
        payload: params,
        headers: headers,
        read_timeout: circuit_config[:read_timeout],
        open_timeout: circuit_config[:open_timeout]
      }
      rest_client_params.merge(options)
      circuit.run do
        begin
          RestClient::Request.execute(rest_client_params)
        rescue RestClient::UnprocessableEntity, RestClient::BadRequest, RestClient::ResourceNotFound => e
          return e.response
        end
      end
    end

    private

    def circuit
      Circuitbox.circuit(handler, circuit_config)
    end

    def circuit_config
      @circuit_config ||= CircuitConstants.get_config[handler] || CircuitConstants.get_config[:pm]
    end
  end
end
