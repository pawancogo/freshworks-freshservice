# frozen_string_literal: true

class Sharepoint::Api::Sites
  def initialize(tenant_id:)
    @account = Account.current
    @tenant_id = tenant_id
  end

  def call
    http_call.body.with_indifferent_access
  end

  private

  def http_call
    VirtualAgent::FreshconnectProxy.new(
      request_method: :get,
      url: url,
      headers: headers,
      handler_type: :sharepoint).call
  end

  def headers
    {
      'Content-Type' => 'application/json',
      'Authorization' => "Bearer #{access_token}"
    }
  end

  def url
    'https://graph.microsoft.com/v1.0/sites'
  end

  def access_token
    Sharepoint::Api::AccessToken.new(tenant_id: @tenant_id).call
  end
end
