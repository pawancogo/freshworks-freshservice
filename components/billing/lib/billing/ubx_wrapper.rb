# frozen_string_literal: true
class Billing::UbxWrapper
  def initialize(args, path, meth, options = {})
    @params = args
    @path = path
    @method = meth
    @query_params = options[:query_params]
    @currency_id = options[:currency_id]
  end

  def perform
    Rails.logger.tagged("UBX-WRAPPER-REQUEST-#{Account.current.id}") { Rails.logger.info("method: #{@method}, url: #{url}, request_id: #{header["x-request-id"]}") }
    ServiceHelpers::ServiceClient.new(header, uri_encode(@params), @method, url, :ubx).make_request
  end

  private

  def header
    @header ||= {'Content-Type': 'application/x-www-form-urlencoded' }.tap do |headers|
      headers['Authorization'] = "Bearer #{get_freshid_access_token}"
      headers['x-access-key'] = currency_gateway_key
      headers['x-request-id'] = SecureRandom.uuid
    end
  end

  def uri_encode(params)
    URI.encode_www_form(params) if params
  end

  def url
    "#{Billing::UBX_CONFIG['endpoint']}#{@path}#{"?#{uri_encode(@query_params)}" if @query_params}"
  end

  def currency_gateway_key
    current_account.unified_billing_enabled? ? Billing::UBX_CONFIG['unified_billing']['access_token'] : Billing::UBX_CONFIG['access_token'][currency_id]
  end

  def currency_id
    @currency_id || current_account.subscription_from_cache.subscription_currency_id
  end

  def get_freshid_access_token
    Freshid::V2::Auth.refresh_client_access_token(org_domain).try(:credentials)&.access_token
  end

  def org_domain
    current_account.organisation_domain
  end

  def current_account
    @current_account ||= Account.current
  end
end
