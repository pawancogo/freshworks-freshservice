# frozen_string_literal: true
module Freshchat
  class CallbackProcessor < Freshchat::Integration
    attr_accessor :params

    def create
      begin
        response = FreshchatProxy.new(
          headers: freshchat_headers,
          request_method: :get,
          url: FreshchatConfig['acc_config'][PodConfig['CURRENT_POD']] % {domain: domain},
          handler_type: :freshchat
        ).call
        Rails.logger.info("create::: status:: #{response.success?}, response_body:: #{response.body}")
        raise StandardError.new("Fchat-failed") unless response.success?
        @response = response.body
        installed_application.save
      ensure
        clear_redis_keys
      end
    end

    private

    def domain
      params.dig(:domain)
    end

    def client_token
      @fid_response = FreshidProxy.new(
        headers: freshid_headers,
        request_method: :post,
        url: "#{org_domain}oauth/token?grant_type=client_credentials",
        body: {
          'grant_type' => 'client_credentials'
        },
        handler_type: :freshid
      ).call
      Rails.logger.info("client_token::: status:: #{@fid_response.success?}, response_body:: #{@fid_response.body}")
      raise StandardError.new("fid-token-error") unless @fid_response.success?
      @fid_response.body.dig("access_token")
    end

    def org_domain
      params.dig(:unified_url).gsub(params.dig(:alias_name), "")
    end

    def freshid_headers
      {
        'Authorization' => 'Basic ' + Base64.strict_encode64("#{FRESH_ID_V2_CONFIG[:client_id]}:#{FRESH_ID_V2_CONFIG[:client_secret]}"),
        'Content-Type' => 'application/x-www-form-urlencoded'
      }
    end

    def freshchat_headers
      {
        "Content-Type" => "application/json",
        "x-fc-sales360" => true,
        "Authorization" => "Bearer #{client_token}"
      }
    end

    def permitted_params
      Rails.logger.info("permitted params called")
      { domain: domain, app_id: @response['app_id'], token: @response['web_chat_id'], is_signup: 'true' }
    end

    def clear_redis_keys
      signup_key = Itil::RedisKeys::FRESHCHAT_SIGNUP % { account_id: Account.current.id }
      BaseRedis.remove_key(signup_key)
      signup_callback_key = Itil::RedisKeys::FRESHCHAT_SIGNUP_CALLBACK % { bundle_id: "fid_#{params.dig(:bundle_id)}" }
      BaseRedis.remove_key(signup_callback_key)
    end
  end
end
