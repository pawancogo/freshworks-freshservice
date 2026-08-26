# frozen_string_literal: true

class IntegrationServices::Services::Freshconnect::AccountUpdater
  include IntegrationServices::Services::Freshconnect::Auth
  def initialize(params:)
    @account = Account.current
    @portal = (params[:portal_id] ? Account.current.portals.find(params[:portal_id]) : Account.current.main_portal_from_cache)
  end

  def call
    http_call
  end

  private

  def http_call
    # Contract: https://confluence.freshworks.com/display/COL/Unified+API
    VirtualAgent::FreshconnectProxy.new(
      request_method: :patch,
      url: url,
      headers: headers,
      body: payload,
      handler_type: :freshconnect).call
  end

  def url
    "#{SERVICE_BOT_CONFIG[:freshconnect][:host]}/api/v3/products/-/accounts/-"
  end

  def payload
    {
      'metadata' => {
        'cname' => @portal.portal_url
      }
    }.to_json
  end
end
