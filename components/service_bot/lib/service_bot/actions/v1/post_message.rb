# frozen_string_literal: true

class ServiceBot::Actions::V1::PostMessage
  def initialize(payload:)
    @payload = payload
  end

  def call
    return if Current::PartnerMigration.partner_migration_enabled?
    http_call
  end

  private

  def  http_call
    Rails.logger.info { "Start http request with url: #{url}, body: #{@payload}" }
    response = VirtualAgent::FreshchannelProxy.new(
      headers: headers,
      body: @payload,
      request_method: :post,
      url: url,
      handler_type: :channels
      ).call
    Rails.logger.info { "Response from server #{response.body}, status: #{response.status}" }
  end

  def headers
    {
      'authorization' => FRESHCHANNEL_CONFIG[:basic_token],
      'ACCOUNT_ID' => Account.current.id.to_s,
      'Content-Type' => 'application/json'
    }
  end

  def url
    "#{FRESHCHANNEL_CONFIG[:base_url]}#{FRESHCHANNEL_CONFIG[:message_path]}"
  end
end
