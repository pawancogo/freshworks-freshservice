# frozen_string_literal: true
module InfraConcerns
  module SupremeoneStatusUpdate
    extend ActiveSupport::Concern

    def make_api_supremeone_webhook(status, webhook_id)
      request_url = build_request_url
      options = build_options(status, webhook_id)

      begin
        response = HTTParty.post(request_url, options)
        Rails.logger.info(response)
      rescue => e
        Rails.logger.error('Supremeone status webhook API call failed')
        Rails.logger.error(e.message)
      end
    end

    private

    def build_request_url
      path = API_CONFIG_TOOLS[:supremeone_update_status_webhook_path]
      domain = API_CONFIG_TOOLS[:domain]
      protocol = Rails.env.development? ? 'http' : 'https'
      Rails.logger.info("!!!Supremeone Domain - #{domain}#{path} !!!")
      "#{protocol}://#{domain}#{path}"
    end

    def build_options(status, webhook_id)
      {
        body: {
          webhook_call_id: webhook_id.to_i,
          status: status
        }.to_json,
        headers: {
          'Accept' => AdminApiConfig['accept'],
          'Content-Type' => AdminApiConfig['content_type'],
          'Authorization' => "Basic #{AdminApiConfig['supremeone_status_update_webhook_api_key']}"
        },
        timeout: AdminApiConfig['timeout']
      }
    end
  end
end
