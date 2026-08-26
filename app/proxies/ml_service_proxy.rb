# frozen_string_literal: true
class MlServiceProxy < HttpBaseProxy
  attr_reader :url, :additional_headers
  def initialize(request_method:, url:, body: nil, additional_headers: {})
    @body = body
    @url = url
    @request_method = request_method
    @additional_headers = additional_headers
  end

  def headers
    { 'Content-Type' => MlServiceConfig[:freddy_advice][:content_type], 'authorization' => "Bearer #{jwt_token}" }.merge(additional_headers)
  end

  def jwt_token
    JWT.encode({ aud: Account.current.id,  exp: Time.now.to_i + 10.minutes, iat: Time.zone.now.to_i, iss: AppConfig[:app_name].downcase }, MlServiceConfig[:freddy_advice][:secret], 'HS256')
  end
end
