# frozen_string_literal: true

module Channel::Internal::AuthHelper
  SERVICE_CONFIGS = Psych.load_file("#{Rails.root}/config/service_configs.yml")[Rails.env].deep_symbolize_keys!

  def jwt_token_for(iss:, account_id: nil)
    payload = { 'iss' => iss, 'exp' => 2.days.from_now.to_i }
    payload['account_id'] = account_id if account_id
    JWT.encode(payload, ::AuthHelper.get_service_secret(iss))
  end

  def auth_token_for(iss:, account_id: nil)
    "Token #{jwt_token_for(iss: iss, account_id: account_id)}"
  end

  def auth_token
    auth_token_for(iss: 'fsoncall_api')
  end
end
