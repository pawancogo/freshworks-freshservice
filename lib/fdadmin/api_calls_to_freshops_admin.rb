# frozen_string_literal: true

module Fdadmin
  module ApiCallsToFreshopsAdmin
    def self.scale_up_shoryuken_workers
      req_params = { region: PodConfig['CURRENT_REGION'] }
      make_api_request_to_freshops_admin(:post, req_params, "/utility/scale_up_shoryuken_workers")
    end

    def self.make_api_request_to_freshops_admin(request_type, params, path)
      domain = AppConfig['freshops_domain'].to_s
      options = {}
      options[:timeout] = 30
      options[:headers] = { "Accept" => "application/json", "Content-Type" => "application/json", "Authorization" => AdminApiConfig["secret_key"] }
      options[:body] = params.to_json
      req_type = Fdadmin::ApiCallConstants::HTTP_METHOD_TO_CLASS_MAPPING[request_type]
      protocol = Rails.env.development? ? "http" : "https"
      request_url = "#{protocol}://#{domain}#{path}"
      request = HTTParty::Request.new(req_type, request_url, options)
      response = nil
      begin
        response = request.perform
      rescue => e
        Rails.logger.info("Error while making request to Freshops Admin - #{request_url} error: #{e.message}")
      end
      response
    end
  end
end
