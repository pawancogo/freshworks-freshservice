# frozen_string_literal: true

# TODO: Will be refactored once AMS independent endpoints auth changes gets merged
module StatusPage
  module JwtHelper
    extend self

    def generate_jwt(issuer: AppConfig['app_name'].downcase, secret:)
      payload = {
        iss: issuer,
        iat: Time.now.to_i,
        exp: (Time.now.to_i + token_expiry_time)
      }
      JWT.encode(payload, secret)
    end

    private

    def token_expiry_time
      @token_expiry_time ||= 15.minutes.to_i
    end
  end
end
