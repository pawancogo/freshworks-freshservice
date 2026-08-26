# frozen_string_literal: true
module ItilWebhook
  class ProxyService
    attr_accessor :tracking_options

    def initialize(payload, endpoint, method, tracking_options)
      @params = payload || {}
      @endpoint = endpoint
      @method = method
      @tracking_options = tracking_options
    end

    def perform
      ServiceHelpers::ServiceClient.new(headers, @params.to_json, @method, "#{ITIL_WEBHOOK_CONFIG[:whaas][:host]}#{@endpoint}", :whaas).make_request
    rescue => err
      NewRelic::Agent.notice_error(err, { error_desc: "Error occured on whaas call for account id - #{Account.current.id}" })
      Rails.logger.tagged('ITIL-WEBHOOK') { Rails.logger.error "Error on whaas call for account_id: #{Account.current.id} -> error: #{err.message} backtrace -> #{err.backtrace.join("\n")} " }
      raise err
    end

    private

    def headers
      {
        'Content-Type' => 'application/json',
        'X-Request-Id' => tracking_options[:message_uuid],
        'X-Forwarded-For' => tracking_options[:client_ip],
        'Authorization' => ITIL_WEBHOOK_CONFIG[:whaas][:token],
        'X-FW-ORIGINAL-DOMAIN' => Account.current.full_domain
      }
    end
  end
end
