# frozen_string_literal: true

class IntegrationServices::Services::Freshchannel::MsteamsChannelRegisterer
  include ServiceBot::Constants

  def initialize(installed_app:)
    @installed_app = installed_app
  end

  def call
    register_to_channel.success? && update_channel_id
  end

  def response
    register_to_channel
  end

  def errors
    register_to_channel.status.eql?(409) ? I18n.t('integrations.msteams.message.account_already_linked') : 'Unknown error'
  end

  private

  def channel_id
    response.body['channelId']
  end

  def register_to_channel
    @_register_to_channel ||= begin
      VirtualAgent::FreshchannelProxy.new(headers: headers, body: body, request_method: :post, url: url, handler_type: :channels).call
    end
  end

  def update_channel_id
    @installed_app.configs[:inputs][:channel_id] = channel_id
    @installed_app.save!
  end

  def headers
    {
      'authorization' => FRESHCHANNEL_CONFIG[:basic_token],
      'ACCOUNT_ID' => Account.current.id.to_s,
      'Content-Type' => 'application/json',
      'Accept' => 'application/json',
      'ORGANISATION_ID' => Account.current.organisation_from_cache&.org_uid
    }
  end

  def url
    "#{FRESHCHANNEL_CONFIG[:base_url]}#{FRESHCHANNEL_CONFIG[:register_path]}"
  end

  def body
    {
      providerId: FRESHCHANNEL_CONFIG[:provider_id],
      channelType: 'MS_TEAMS',
      isDefault: 1,
      channelUniqueId: ms_tenant_id,
      pod: channel_pod.upcase,
      accountDomain: Account.current.full_domain
    }
  end

  def ms_tenant_id
    @installed_app.configs.dig(:inputs, 'tenant_id')
  end

  def channel_pod
    CommonConstants::POD_REGION_MAPPINGS[FRESHCHANNEL_CONFIG[:pod]] || FRESHCHANNEL_CONFIG[:pod]
  end
end
