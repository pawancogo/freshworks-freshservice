# frozen_string_literal: true

class Sharepoint::Api::AccessToken
  def initialize(tenant_id:)
    @tenant_id = tenant_id
    @account = Account.current
  end

  def call
    http_call.body.with_indifferent_access[:access_token]
  end

  private

  def http_call
    FederatedSearchProxy.new(
      request_method: :post,
      url: url,
      headers: headers,
      body: body,
      handler_type: :sharepoint).call
  end

  def headers
    {
      'Content-Type' => 'application/x-www-form-urlencoded',
    }
  end
  def url
    "https://login.microsoftonline.com/#{@tenant_id}/oauth2/v2.0/token"
  end

  def body
    # URI.encode_www_form
    {
      client_id: SHAREPOINT_CONFIG[:client_id],
      client_secret: SHAREPOINT_CONFIG[:client_secret],
      scope: URI::DEFAULT_PARSER.escape('https://graph.microsoft.com/.default'),
      grant_type: 'client_credentials'
    }
  end
end
