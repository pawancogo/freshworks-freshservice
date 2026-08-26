# frozen_string_literal: true
class TurnstileVerifyProxy < HttpBaseProxy
  TURNSTILE_CONFIG = YAML.load_file(Rails.root.join('config/cloudflare.yml'))['turnstile']

  def initialize(token:)
    @token = token
    @request_method = :post
  end

  def url
    TURNSTILE_CONFIG['verify_endpoint']
  end

  def headers
    {
      'Content-Type' => 'application/json'
    }
  end

  def body
    {
      secret: TURNSTILE_CONFIG['site_secret'],
      response: @token
    }.to_json
  end
end
