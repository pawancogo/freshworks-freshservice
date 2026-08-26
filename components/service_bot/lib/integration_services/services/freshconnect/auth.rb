# frozen_string_literal: true

module IntegrationServices::Services::Freshconnect::Auth
  config = Psych.load_file("#{Rails.root}/config/service_configs.yml")[Rails.env].deep_symbolize_keys!
  SERVICE_CONFIGS = config[:service_configs]

  private

  def headers
    {
      'AUTHORIZATION' => jwt_token,
      'Content-Type' => 'application/json'
    }
  end

  def jwt_token
    JWT.encode(jwt_payload, SERVICE_BOT_CONFIG[:freshconnect][:jwt_secret])
  end

  def jwt_payload
    {
      'product': 'freshservice',
      'product_account_domain': @account.full_domain,
      'exp': 1.hour.from_now.to_i
    }
  end
end
