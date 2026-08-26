# frozen_string_literal: true
module WorkflowService
  class Proxy < HttpBaseProxy
    attr_reader :url

    def initialize(request_method:, url:, body: nil, params: {})
      @body = body
      @url = url
      @params = params
      @request_method = request_method
    end

    def call
      log_request
      response = super
      log_response(response)
      response
    end

    private

    def headers
      headers = {
        'Content-Type' => 'application/json',
        'x-fwi-client-id' => 'fs-workflow',
        'x-fwi-client-token' => "Bearer #{build_iam_jwt}"
      }
      headers
    end

    def build_iam_jwt
      JwtHelper.build_service_jwe(private_key: PRIVATE_KEY, sub: 'fs-workflow')
    end

    def log_request
      Rails.logger.info "#{Thread.current[:message_uuid]} Request: payload: #{@body.to_json}, url: #{@url}, method: #{@request_method}"
    end

    def log_response(response)
      Rails.logger.info "#{Thread.current[:message_uuid]} Response: #{response.body} , status: #{response.status}"
    end
  end
end
