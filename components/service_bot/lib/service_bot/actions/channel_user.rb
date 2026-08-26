# frozen_string_literal: true

class ServiceBot::Actions::ChannelUser
  include IntegrationServices::Services::Freshconnect::Auth
  def initialize(params:)
    @params = params
  end

  def call
    http_call.body
  end

  def realms
    (call.presence || {}).with_indifferent_access.dig(:data, :item, :realms)
  end

  private

  def http_call
    # https://confluence.freshworks.com/pages/viewpage.action?spaceKey=COL&title=API+Documentation#APIDocumentation-GetUser  - Get User API
    @_http_call ||= VirtualAgent::FreshconnectProxy.new(
      request_method: :get,
      url: url,
      headers: headers,
      params: query_params,
      handler_type: :freshconnect
    ).call
  end

  def url
    "#{SERVICE_BOT_CONFIG[:freshconnect][:host]}/api/ypages/v1/users/-"
  end

  def jwt_payload
    {
      "product": 'freshservice',
      "product_account_id": Account.current.id,
      "exp": 1.hour.from_now.to_i,
      "is_server": true
    }
  end

  def query_params
    { email: @params[:user_email] }
  end
end
