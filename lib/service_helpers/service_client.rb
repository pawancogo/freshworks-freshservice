# frozen_string_literal: true

class ServiceHelpers::ServiceClient

	attr_reader :headers, :params, :method, :url, :handler

	def initialize(headers, params, method, url, handler)
		@headers = headers
		@params = params
		@method = method
		@url = url
		@handler = handler
	end

	def make_request
		@response = circuit.run do
			RestClient::Request.execute(method: method, url: url, payload: params, headers: headers,
				read_timeout: circuit_config[:read_timeout], 
				open_timeout: circuit_config[:open_timeout]
			)
		end
		@response
	end

	def parsed_response
		response_code = @response.code
    response_hash = JSON.parse(@response.body)
    Rails.logger.tagged("#{handler.upcase}-API-RESPONSE") { Rails.logger.info("Code: #{response_code} :: Response: #{response_hash}") }
    { code: response_code, body: response_hash }
	end

	private

	def circuit
		Circuitbox.circuit(handler, circuit_config)
	end

	def circuit_config
		@circuit_config ||= CircuitConstants.get_config[handler] || CircuitConstants.get_config[:pm]
	end
end
