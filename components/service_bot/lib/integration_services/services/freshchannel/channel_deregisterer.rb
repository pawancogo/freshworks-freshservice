# frozen_string_literal: true

class IntegrationServices::Services::Freshchannel::ChannelDeregisterer
  def initialize(channel_id:, host: nil, token: nil)
    @channel_id = channel_id
    @current_account = Account.current
    @host = host || FRESHCHANNEL_CONFIG[:base_url]
    @token = token || FRESHCHANNEL_CONFIG[:basic_token]
  end

  def call
    VirtualAgent::FreshchannelProxy.new(
      request_method: :delete,
      url: url,
      headers: headers,
      body: {},
      handler_type: :freshchannel).call if @channel_id
  end

  private

  def headers
    {
      'authorization' => @token,
      'ACCOUNT_ID' => @current_account.id,
      'Content-Type' => 'application/json'
    }
  end

  def url
    "#{@host}#{FRESHCHANNEL_CONFIG[:register_path]}/#{@channel_id}"
  end
end
