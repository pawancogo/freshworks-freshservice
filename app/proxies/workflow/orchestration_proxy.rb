# frozen_string_literal: true
module Workflow
  class OrchestrationProxy < HttpBaseProxy
    include Itil::OrchestrationServerConstants
    attr_reader :body, :url
    def initialize(url:, body: nil, request_id:)
      @url = url
      @body = body
      @request_id = request_id
    end

    def call
      log_request
      response = super
      log_response(response)
      response
    end

    def request_method
      :post
    end

    def headers
      OSR_AUTH_KEY
    end

    def log_request
      Rails.logger.info "Orchestration Request | Method: #{request_method.upcase}, URL: #{@url}, Payload: #{@body&.to_json}, Request ID: #{@request_id}"
    end

    def log_response(response)
      Rails.logger.info "Orchestration Response | Status: #{response.status}, Body: #{response.body}, Request ID: #{@request_id}"
    end

    def handler_type
      :wf_orchestrator
    end
  end
end
