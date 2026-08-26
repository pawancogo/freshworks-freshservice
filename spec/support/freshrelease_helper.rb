# frozen_string_literal: true

module FreshreleaseHelper
  config = Psych.load_file(Rails.root.join('config/service_configs.yml'))[Rails.env].deep_symbolize_keys!
  SERVICE_CONFIGS = config[:service_configs]

  def generate_fr_jwt
    payload = {
        iss: 'freshrelease',
        iat: Time.now.to_i,
        exp: 2.minutes.from_now.to_i
    }
    JWT.encode(payload, SERVICE_CONFIGS[:freshrelease])
  end
end
