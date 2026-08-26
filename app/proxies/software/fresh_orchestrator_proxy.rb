# frozen_string_literal: true
module Software
  class FreshOrchestratorProxy < HttpBaseProxy
    attr_reader :body, :url, :request_method, :params

    def initialize(url:, request_method:, params: nil, body: nil)
      @url = url
      @request_method = request_method
      @body = body
      @params = params
    end

    def call
      log_request
      response = {}
      circuit.run do
        response = HttpProxy::Client.request(
          method: request_method,
          url: url,
          headers: headers,
          params: params,
          body: body,
          open_timeout: open_timeout,
          read_timeout: read_timeout,
          adapter: adapter)
        handle_failure(response)
      end
      log_response(response)
      response
    end

    def headers
      { 'flint-secret-key' => ORCHESTRATOR_CONFIG[:token], 'Content-Type' => 'application/json' }
    end

    def log_request
      Rails.logger.info "Request: payload: #{@body.to_json}, url: #{@url}, method: #{@request_method}"
    end

    def log_response(response)
      Rails.logger.info "Response: #{response.body} , status: #{response.status}" unless response.status.eql?(200) # logging non 200 response.
    end

    def handler_type
      :freshorchestrator
    end

    def handle_failure(response)
      raise Software::FreshorchestratorErrors::ServiceUnavailableException.new('FO server unavailable') if [0, 503].include?(response.status)
      raise Software::FreshorchestratorErrors::UnexpectedException.new('FO internal server error') if response.status == 500
    end
  end
end
