# frozen_string_literal: true

class ServiceBot::Actions::TeamsHooks
  include IntegrationServices::Services::Freshconnect::Auth
  def initialize(payload:)
    @account = Account.current
    @payload = payload
  end

  def call
    http_call
  end

  private

  def http_call
    VirtualAgent::FreshconnectProxy.new(
      request_method: :put,
      url: url,
      headers: headers,
      body: @payload,
      handler_type: :freshconnect).call
  end

  def url
    "#{SERVICE_BOT_CONFIG[:freshconnect][:host]}/api/collab/v1/ext-messages/#{@payload[:view_id]}"
  end

  def jwt_payload
    super.tap do |hsh|
      hsh["product_account_id"] = @account.id
      hsh["is_server"] = true
    end
  end
end
