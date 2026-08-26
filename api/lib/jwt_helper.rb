# frozen_string_literal: true

module JwtHelper
  extend self

  def build_bearer(issuer: AppConfig['app_name'].downcase, secret:)
    "Bearer #{build_service_jwt(issuer, secret)}"
  end

  def build_service_jwt(issuer , secret)
    payload = {
      iss: issuer,
      iat: Time.now.to_i,
      exp: (Time.now.to_i + token_expiry_time)
    }
    JWT.encode(payload, secret)
  end

  def build_service_jwe(issuer: AppConfig['app_name'].downcase, private_key:, sub:)
    payload = {
      iss: issuer,
      iat: Time.now.to_i,
      exp: (Time.now.to_i + token_expiry_time),
      product: AppConfig['app_name'].downcase,
      sub: sub
    }
    JWT.encode(payload, private_key, 'RS256', { kid: 'authz1' })
  end

  def token_expiry_time
    @token_expiry_time ||= 15.minutes.to_i
  end
end
