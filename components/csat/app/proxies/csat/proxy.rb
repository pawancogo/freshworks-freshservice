# frozen_string_literal: true
module Csat
  class Proxy < HttpBaseProxy
    attr_reader :body, :config_keys, :params, :placeholder_url_params, :request_method, :payload, :request_headers, :multipart

    def initialize(request_method:, config_keys:, body: nil, params: nil, placeholder_url_params: {}, payload: {}, headers: {}, multipart: false)
      @request_method = request_method
      @body = body
      @config_keys = config_keys
      @params = params
      @placeholder_url_params = placeholder_url_params
      @payload = payload
      @request_headers = headers
      @multipart = multipart
    end

    def url
      "#{SURVEY_SERV_CONFIG[:host]}#{Constants::SURVEYSERV_ENPOINTS[config_keys.to_sym] % placeholder_url_params}"
    end

    def headers
      { 'Authorization' => "Bearer #{generate_survey_token}", 'Content-Type' => header_content_type }.merge(request_headers)
    end

    def generate_survey_token
      JWT.encode(payload, SURVEY_SERV_CONFIG[:client_secret], 'HS512')
    end

    def handler_type
      :survey_serv
    end

    def flat_params_encoder
      true
    end

    private

    def header_content_type
      return 'multipart/form-data' if multipart
      'application/json'
    end
  end
end
