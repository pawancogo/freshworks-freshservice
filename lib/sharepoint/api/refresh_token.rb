# frozen_string_literal: true

class Sharepoint::Api::RefreshToken
  def initialize(params:)
    @params = params
  end

  def call
    http_call.body.with_indifferent_access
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
    'https://login.microsoftonline.com/common/oauth2/v2.0/token'
  end

  def body
    # URI.encode_www_form
    {
      client_id: SHAREPOINT_CONFIG[:client_id],
      client_secret: SHAREPOINT_CONFIG[:client_secret],
      scope: URI::DEFAULT_PARSER.escape('https://graph.microsoft.com/.default offline_access'),
      redirect_uri: SHAREPOINT_CONFIG[:redirect_uri],
      grant_type: 'authorization_code',
      code: @params[:code]
    }
  end
end
