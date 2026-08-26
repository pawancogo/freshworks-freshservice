# frozen_string_literal: true

module ServiceBot::AuthHelper
  SERVICE_CONFIGS = Psych.load_file("#{Rails.root}/config/service_configs.yml")[Rails.env].deep_symbolize_keys!
  def freshchannel_token
    SERVICE_CONFIGS[:service_configs][:freshchannel]
  end

  def jwt_token
    JWT.encode({"iss": "freshchannel", "exp": 2.days.from_now.to_i}, freshchannel_token)
  end

  def auth_token
    "Token #{jwt_token}"
  end
end
