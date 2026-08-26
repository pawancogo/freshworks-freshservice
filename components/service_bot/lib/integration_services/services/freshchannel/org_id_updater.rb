# frozen_string_literal: true

class IntegrationServices::Services::Freshchannel::OrgIdUpdater
  def initialize(params:)
    @account = Account.current
    @channel_type = params[:channel_type]
  end

  def call
    http_call
  end

  private

  def http_call
    # Contract: https://confluence.freshworks.com/display/PLAT/Accounts
    VirtualAgent::FreshchannelProxy.new(
      request_method: :patch,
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
      'AUTHORIZATION' => SERVICE_BOT_CONFIG[@channel_type][:authorization],
      'Content-Type' => 'application/json'
    }
  end

  def payload
    {
      mapping: [{
          accountId: @account.id,
          organisationId: @account.organisation_from_cache&.org_uid
      }]
    }
  end
end
