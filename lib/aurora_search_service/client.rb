# frozen_string_literal: true
module AuroraSearchService
  class Client
    include AuroraSearchService::Constants

    attr_reader :account_id, :base_language, :module_name, :uuid

    def initialize(account_id: , base_language: I18n.locale, uuid: generate_request_id)
      @account_id = account_id
      @base_language = base_language
      @uuid = uuid
    end

    def query(payload = nil, additional_log_info = {}, module_name = nil)
      search_query_request = query_request(payload, additional_log_info, module_name)
      search_query_request.make
      search_query_request.response
    end

    def onboard_account
      onboard_request = AuroraSearchService::Request.new(ONBOARD_PATH, :post, uuid, account_onboard_payload, request_headers, account_id)
      onboard_request.make
    end

    def offboard_account
      offboard_request = AuroraSearchService::Request.new(offboard_path, :delete, uuid, {}, request_headers, account_id)
      offboard_request.make
    end

    def query_request(payload = nil, additional_log_info = {}, module_name = nil)
      AuroraSearchService::Request.new(query_path(module_name), :post, uuid, payload, request_headers, account_id, additional_log_info)
    end

    private

    def query_path(module_name)
      AuroraSearchService::Constants::SEARCH_PATH % { account_id: account_id, module_name: module_name }
    end

    def offboard_path
      OFFBOARD_PATH % { account_id: account_id }
    end

    def request_headers
      {
        'accept' => 'application/json',
        'Content-type' => 'application/json',
        'Content-Encoding' => 'gzip, deflate',
        'Authorization' => "Bearer #{aurora_jwt_token}",
        'User-Agent' => '',
        'X-Request-Id' => uuid,
        'X-Amzn-Trace-Id' => "Root=#{uuid}"
      }
    end

    def aurora_jwt_token
      return  BaseRedis.get_key(jwt_token_key) if BaseRedis.key_exists?(jwt_token_key)
      generate_and_store_jwt_token
    end

    def generate_and_store_jwt_token
      jwt_token = generate_jwt_token
      BaseRedis.set_key_and_expiry(jwt_token_key, jwt_token, JWT_TOKEN_EXPIRE_TIME)
      jwt_token
    end

    def generate_jwt_token
      JWT.encode( { exp: Time.now.to_i + JWT_TOKEN_EXPIRE_TIME, sub: AURORA_SEARCH_CONFIG[:product_name] },
                 AURORA_SEARCH_CONFIG[:secret],
                 'HS256')
    end

    def generate_request_id
      UUIDTools::UUID.timestamp_create.hexdigest
    end

    def account_onboard_payload
      {
        id: account_id,
        language: base_language
      }.to_json
    end

    def jwt_token_key
      Itil::RedisKeys::AURORA_JWT_TOKEN
    end
  end
end
