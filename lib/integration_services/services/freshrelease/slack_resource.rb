# frozen_string_literal: true

class IntegrationServices::Services::Freshrelease::SlackResource
  fresh_connect = SERVICE_BOT_CONFIG[:freshconnect]
  SLACK_GROUP_URL = "#{fresh_connect[:host]}#{fresh_connect[:collab_group_uri]}"
  config = Psych.load_file("#{Rails.root}/config/service_configs.yml")[Rails.env].deep_symbolize_keys!
  SERVICE_CONFIGS = config[:service_configs]
  ALLOWED_CHANNEL_TYPES = %w[PRIVATE PUBLIC PRIVATE,PUBLIC]
  ALLOWED_REALM_TYPES = %w[slack]

  def slack_channels(types = 'PRIVATE,PUBLIC', realm = 'slack')
    raise StandardError.new('Invalid channel type or realm') unless ALLOWED_CHANNEL_TYPES.include?(types) && ALLOWED_REALM_TYPES.include?(realm)
    result = []
    url = SLACK_GROUP_URL
    q_params = "types=#{types}&realm=#{realm}"
    url = "#{url}?#{q_params}"
    begin
      response = make_slack_api_call(url, :get, nil)
      return result if response.blank?
      items = response.dig('items')
      url = "#{url}&cursor=#{response['next_cursor']}" if response['next_cursor'].present?
      result = result | items if items # [1,2] | [2,3] => [1,2,3] duplicates will be taken care.
    end while response['next_cursor'].present?
    result
  end

  private

  # :nocov:
  def make_slack_api_call(url, method, params = nil)
    jwt_payload = {
      'product' => 'freshservice',
      'product_account_id' => Account.current.id,
      'exp' => 1.hour.from_now.to_i,
      'is_server' => true
    }
    headers = {
      'Authorization' => JWT.encode(jwt_payload, SERVICE_BOT_CONFIG[:freshconnect][:jwt_secret]),
      'Content-Type' => 'application/json'
    }
    newrelic_begin_rescue do
      response = ServiceHelpers::ServiceClient.new(headers, params&.to_json, method.to_sym, url, :freshconnect).make_request
      json_response = response.present? ? JSON.parse(response) : {}
      response = json_response.dig('data')
      response || {}
    end
  end
  # :nocov:
end
