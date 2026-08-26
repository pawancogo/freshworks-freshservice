# frozen_string_literal: true

module OrchConfigHelper
  SERVICE_CONFIGS = Psych.load_file("#{Rails.root}/config/service_configs.yml")[Rails.env].deep_symbolize_keys!

  def auth_token
    token = SERVICE_CONFIGS[:service_configs][:flint]
    jwt_token = JWT.encode({iss: :flint, exp: 2.days.from_now.to_i, iat: Time.now.to_i}, token)
    "Token #{jwt_token}"
  end

  def workflow_seedable_pattern(output = {})
    expected_output = output.deep_symbolize_keys
    {
      seedable_data:{
        workflows: expected_output.dig(:seedable_data, :workflows).map do |exp_res|
          {
            name: exp_res[:name]
          }
        end
      }
    }
  end

  def catalog_seedable_pattern(output = {})
    expected_output = output.deep_symbolize_keys
    {
      seedable_data:{
        service_items: expected_output.dig(:seedable_data, :service_items).map do |exp_res|
          {
            name: exp_res[:name]
          }
        end
      }
    }
  end
end
