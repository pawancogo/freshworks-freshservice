# frozen_string_literal: true

class IntegrationServices::Services::Freshchannel::ChannelDetails
  def initialize(channel_id:, channel_type:)
    @channel_id = channel_id
    @current_account = Account.current
    @channel_type = channel_type
  end

  def call
    http_call.body
  end

  def http_call
    VirtualAgent::FreshchannelProxy.new(
      request_method: :get,
      url: url,
      headers: headers,
      handler_type: :freshchannel).call
  end

  private

  def headers
    {
      'authorization' => SERVICE_BOT_CONFIG[@channel_type][:authorization],
      'ACCOUNT_ID' => @current_account.id,
      'Content-Type' => 'application/json'
    }
  end

  def url
    "#{FRESHCHANNEL_CONFIG[:base_url]}#{FRESHCHANNEL_CONFIG[:register_path]}/#{@channel_id}"
  end
end
