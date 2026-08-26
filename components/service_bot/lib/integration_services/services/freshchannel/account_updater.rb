# frozen_string_literal: true

class IntegrationServices::Services::Freshchannel::AccountUpdater
  def initialize(params:)
    @account = Account.current
    @portal = (params[:portal_id] ? Account.current.portals.find(params[:portal_id]) : Account.current.main_portal_from_cache)
    @channel_type = params[:channel_type]
  end

  def call
    http_call
  end

  private

  def http_call
    # Contract: https://confluence.freshworks.com/display/PLAT/Accounts
    VirtualAgent::FreshchannelProxy.new(
      request_method: :put,
      url: url,
      headers: headers,
      body: payload,
      handler_type: :freshchannel).call
  end

  def url
    "#{SERVICE_BOT_CONFIG[:freshchannel][:host]}/api/v1/accounts"
  end

  def headers
    {
      'ACCOUNT_ID' => @account.id,
      'AUTHORIZATION' => SERVICE_BOT_CONFIG[@channel_type][:authorization],
      'Content-Type' => 'application/json'
    }
  end

  def payload
    {
      accountCname: @portal.portal_url.to_s, # freshchannel does not support null update, so sending as ""
      accountDomain: @account.full_domain
    }
  end
end
