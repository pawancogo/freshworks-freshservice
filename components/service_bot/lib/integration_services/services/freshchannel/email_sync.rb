# frozen_string_literal: true

class IntegrationServices::Services::Freshchannel::EmailSync
  def initialize(params:)
    @account = Account.current
    @params = params
  end

  def call
    http_call
  end

  private

  def http_call
    # Contract https://confluence.freshworks.com/pages/viewpage.action?spaceKey=PLAT&title=FreshChannel+APIs+for+MSTeams+Bot #Email Sync API section
    VirtualAgent::FreshchannelProxy.new(
      request_method: :patch,
      url: url,
      headers: headers,
      params: query_params,
      handler_type: :freshchannel
    ).call
  end

  def url
    "#{FRESHCHANNEL_CONFIG[:base_url]}/api/v1/msteams/profiles/-/update_email"
  end

  def headers
    {
      'ACCOUNT_ID' => @account.id,
      'AUTHORIZATION' => FRESHCHANNEL_CONFIG[:basic_token],
      'Content-Type' => 'application/json'
    }
  end

  def query_params
    { profile_unique_id: profile_unique_id, channel_id: channel_id }
  end

  def profile_unique_id
    @params.dig(:appUser, :profile, :profileUniqueId) || @params.dig(:app_users, 0, :profile, :profile_unique_id)
  end

  def channel_id
    @params.dig(:client, :channel_id) || @params.dig(:client, :channelId)
  end
end
