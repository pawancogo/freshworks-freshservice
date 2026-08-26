# frozen_string_literal: true
class IntegrationServices::Services::Freshconnect::CreateProductAccount
  include IntegrationServices::Services::Freshconnect::Auth
  def initialize
    @account = Account.current
    @portal = @account.main_portal_from_cache
  end

  def call
    http_call
  end

  private

  def http_call
    Rails.logger.info { "Start http request with url: #{url}, body: #{payload}" }
    begin
      response = VirtualAgent::FreshconnectProxy.new(
        request_method: :post,
        url: url,
        headers: headers,
        body: payload,
        handler_type: :freshconnect).call
      Rails.logger.info { "Response from server #{response.body}, status: #{response.status}" }
      response
    rescue => e
      Rails.logger.info { "Exception during create product account call #{e}" }
    end
  end

  def url
    "#{SERVICE_BOT_CONFIG[:freshconnect][:host]}#{SERVICE_BOT_CONFIG[:freshconnect][:create_product_account]}"
  end

  def headers
    {
      'AUTHORIZATION' => jwt_token,
      'Content-Type' => 'application/json'
    }
  end

  def jwt_token
    JWT.encode(jwt_payload, SERVICE_BOT_CONFIG[:freshconnect][:jwt_secret])
  end

  def jwt_payload
    {
      'product': 'freshservice',
      'exp': 1.hour.from_now.to_i,
      'is_server': true
    }
  end

  def payload
    {
      "rts_account_id" => chatbot_setting&.rts_account_id.to_s,
      "rts_auth_key" => chatbot_setting&.rts_key.to_s,
      "product_account_domain" => @account.full_domain,
      "product_account_id" => @account.id.to_s,
      "org_id" => @account.organisation.org_uid,
      "fw_account_id" => @account.freshid_account_id,
      'metadata' => {
        'cname' => @portal.portal_url.to_s
      }
    }.to_json
  end

  def chatbot_setting
    @_chatbot_setting ||= @account.chatbot_setting
  end
end
