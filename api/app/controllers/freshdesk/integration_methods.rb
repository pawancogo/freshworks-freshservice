# frozen_string_literal: true
module Freshdesk::IntegrationMethods
  include ::Freshdesk::Constants

  def request_client(url, payload = {}, headers)
    FreshRequest::Client.new(
      api_endpoint: url,
      payload: payload,
      circuit_breaker: CONN_CB,
      headers: headers,
      conn_timeout: CONN_TIMEOUT,
      read_timeout: CONN_TIMEOUT
    )
  end

  def jwt_header(domain = nil)
    request_id = request.uuid
    payload = { source: ISSUER, domain: domain}
    encoded_payload = JWT.encode payload, SECRET_TOKEN
    Rails.logger.info("Freshdesk Integration Account RequestID::#{request_id}, FS-AccountID::#{Account.current.id}")
    { 'x-channel-auth' => encoded_payload, 'Accept-Language' => I18n.locale || I18n.default_locale }
  end
end
