# frozen_string_literal: true
module AuroraSearchService
  class Request < SearchService::Request
    def initialize(path, method, uuid, payload, headers, account_id, additional_info = {})
      @logger = SearchService::Logger.new(uuid, Search::Utils::SEARCH_LOGGING[:request])
      @account_id = account_id
      @additional_info = (additional_info || {})
      @typhoeus_request = Typhoeus::Request.new(path, method: method, body: payload, headers: headers, accept_encoding: 'gzip, deflate', timeout: @additional_info.fetch(:timeout, TIMEOUT))
      attach_callbacks
    end

    def make
      circuit.run do
        typhoeus_request.run
      end
    end

    def circuit
      Circuitbox.circuit(:aurora_search_service, CircuitConstants.get_config[:aurora_search_service])
    end

    private

    def attach_callbacks
      @typhoeus_request.on_failure do |response|
        @response = Response.new(response)
        log_details(@typhoeus_request)
        handle_failure
      end

      @typhoeus_request.on_success do |response|
        @response = Response.new(response)
        log_details(@typhoeus_request)
      end
    end
  end
end
