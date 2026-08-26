# frozen_string_literal: true
module ServiceHelpers
  class Device42ServiceClient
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
      rest_client_params.merge!(options)
      Rails.logger.info("Testing API Call to D42 with REST API Params | Cert: #{rest_client_params[:ssl_client_cert].to_s} | Cert key: #{rest_client_params[:ssl_client_key].to_s} | Headers: #{rest_client_params[:headers]} | Payload: #{rest_client_params[:payload]} | URL: #{rest_client_params[:url]} | Method: #{rest_client_params[:method]} | Read timeout: #{rest_client_params[:read_timeout]} | Open timeout: #{rest_client_params[:open_timeout]}")
      circuit.run do
        RestClient::Request.execute(rest_client_params)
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
