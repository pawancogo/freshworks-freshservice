# frozen_string_literal: true

require 'rack/throttle'

module Middleware
  class ApiThrottler < Rack::Throttle::Hourly
    include Redis::OthersRedis
    include Itil::ServiceAuth

    SKIPPED_SUBDOMAINS = %w( admin billing signup email login emailparser mailboxparser freshops ) + FreshopsSubdomains + PartnerSubdomains
    API_FORMATS        = ['.xml', '.json', 'format=json', 'format=xml']
    THROTTLED_TYPES    = ["application/json", "application/x-javascript", "text/javascript",
                        "text/x-javascript", "text/x-json", "application/xml", "text/xml"]
    SKIPPED_PATHS      = %w[/freshid/event_callback /alert_management/tickets /integrations/marketplace_apps /api/_/ /api/v2/ /api/channel/device42/ /integrations/adapter/jamf /service_bot/freddy/intent]
    ILLEGAL_REQUEST_FORMATS = [".xml", "format=xml"]
    # Apps using "HTTP_APPLICATION_API" should adopt token
    SKIPPED_KEYS = [true, ConvUiConfig['ratelimit_skip']]
    ONE_HOUR = 3600

    FS_PROBE = "FreshServiceProbe"
    FS_AGENT = "FreshServiceAgent"
    CLIENT_USER_AGENT = { probe: FS_PROBE, agent: FS_AGENT }
    SCAN_AGENT_ACCOUNT_SUSPENDED_RESPONSE = [
      200,
      {'Content-Type' => 'application/json'},
      [
        {
          success: false,
          error_code: Cmdb::Client::DiscoveryErrors::ERROR_CODES_BY_KEY[:access_denied],
          errors: "Your account has been suspended. Please contact your account administrator"
        }.to_json
      ]
    ]

    ILLEGAL_REQUEST_FORMAT_RESPONSE = [
      400,
      {'Content-Type' => 'application/xml'},
      [{message: "Currently XML is not available! , Please try JSON"}.to_xml]
    ]

    def initialize(app, options = {})
      super(app, options)
      @app = app
    end

    def allowed?(env)
      begin
        return true if env['SHARD'].blank? || !env['SHARD'].ok?
        return true if by_pass_throttle?
        ::Current.api_v1 = true # Here only Public and part of internal API V1 calls are tracked. Not for all V1
        api_limit = run_on_replica { current_account.api_limit_from_cache }
        remove_others_redis_key(key) if get_others_redis_key("#{key}_expiry").nil?
        @count = get_others_redis_key(key).to_i
        return api_limit > @count
      rescue => e
        NewRelic::Agent.notice_error(e)
        true
      end
    end

    def call(env)
      @host = env["HTTP_HOST"]
      @content_type = env['CONTENT-TYPE'] || env['CONTENT_TYPE']
      @api_path = env["REQUEST_URI"]
      @sub_domain = @host.split(".")[0]
      @path_info = env["PATH_INFO"]
      @is_internal_call = SKIPPED_KEYS.include?(env['HTTP_APPLICATION_API'])
      @shard = ShardMapping.lookup_with_domain(env["HTTP_HOST"])
      @account = nil
      @key = nil
      @http_user_agent = env["HTTP_USER_AGENT"] # Used to detect probe in Freshservice
      @registration_key = env["HTTP_REGISTRATIONKEY"] # Used for scan_agent and probe requests
      @discovery_client_version = env['HTTP_AGENTVERSION'] || env['HTTP_PROBEVERSION']
      if @shard
        env['SHARD'] = @shard
        @account_id = @shard.account_id
        # pod_info = shard.pod_info
      elsif discovery_domain_request?
        @account_id = decode_account_id
        @shard = env['SHARD'] = ShardMapping.fetch_by_account_id(@account_id) if @account_id
      else
         env['SHARD'] = nil
      end

      ::Current.private_api = env['PATH_INFO'].include?(::ApplicationConcern::PRIVATE_NAMESPACE)
      @http_auth = env["HTTP_AUTHORIZATION"]
      @account_state = nil # used for handling probe and agent request of suspended accounts
      @valid_account_object = true
      @valid_token = true
      @valid_scan_client = valid_scan_client?
      # Blocking Probe calls to server for suspended accounts in Freshservice
      # Reusing SUSPENDED ERROR RESPONSE for other error states too; Can be modified when the probe handling is done for different error codes
      return SCAN_AGENT_ACCOUNT_SUSPENDED_RESPONSE if @scan_client && !@valid_scan_client

      # Blocking XML calls in Freshservice
      return ILLEGAL_REQUEST_FORMAT_RESPONSE if @path_info.include?(ILLEGAL_REQUEST_FORMATS[0]) || @api_path.include?(ILLEGAL_REQUEST_FORMATS[1])

      if SKIPPED_SUBDOMAINS.include?(@sub_domain)
        @status, @headers, @response = @app.call(env)
        return [@status, @headers, @response]
      end
      if allowed? env
        @status, @headers, @response = @app.call(env)
        unless by_pass_throttle?
          remove_others_redis_key(key) if get_others_redis_key("#{key}_expiry").nil?
          increment_others_redis(key)
          value = get_others_redis_key(key).to_i
          set_others_redis_key("#{key}_expiry", 1, ONE_HOUR) if value == 1
        end
      else
        retry_after_sec = retry_after
        Rails.logger.info "Rate Execeeded - #{@host} - Count - #{@count} - Limit - #{current_account.api_limit_from_cache} - Retry after - #{retry_after_sec}"
        @status, @headers, @response = 403, {'Retry-After' => retry_after_sec, 'Content-Type' => 'text/html'},
          ["You have exceeded the limit of requests per hour"]
      end
      [@status, @headers, @response]
    end

    private

    def by_pass_throttle?
      return true if  SKIPPED_SUBDOMAINS.include?(@sub_domain) || (@scan_client && @valid_scan_client) # Added probe check to by pass probe's requests
      return true if @http_user_agent.present? && @http_user_agent[/#{AppConfig['app_name']}_Native/].present?
      return true if @is_internal_call

      SKIPPED_PATHS.each { |p| return true if @path_info.include? p }
      return false if API_FORMATS.any? { |x| @api_path.include?(x) }

      return !THROTTLED_TYPES.include?(@content_type) if @content_type
      true
    end

    def retry_after
      get_others_redis_expiry("#{key}_expiry").to_s
    end

    def key
      @key ||= Redis::RedisKeys.key(:api_throttler, @host)
    end

    def decode_account_id
      JSON.parse(jwt_decode64(@registration_key.split('.')[1]))['account_id']
      rescue => e
        Rails.logger.error("Error while decoding JWT token through Discovery domain - #{e.message}")
    end

    def discovery_domain_request?
      CLIENT_USER_AGENT.value?(@http_user_agent) && supported_version?
    end

    def supported_version?
      supported_version = @http_user_agent.eql?(FS_AGENT) ? Cmdb::Discovery::Constants::AGENT_DISC_DOMAIN_VERSION : Cmdb::Discovery::Constants::PROBE_DISC_DOMAIN_VERSION
      Gem::Version.new(@discovery_client_version) >= supported_version
    rescue
      false
    end

    def validate_scan_client
      @scan_client = false
      return unless @http_user_agent.present? && CLIENT_USER_AGENT.value?(@http_user_agent)
      @scan_client = true
      if @http_user_agent.eql?(FS_AGENT) || @http_user_agent.eql?(FS_PROBE) # agent 2.0 / probe > 3.0.0
        begin
          @account_state = run_on_replica { current_account.subscription_from_cache.state }
        rescue
          @valid_account_object = false
        end
      else
        @valid_token = false
      end
    end

    def valid_scan_client?
      validate_scan_client
      @valid_account_object && @valid_token && @account_state != 'suspended'
    end

    def current_account
      @account ||= run_on_replica { ::Account.fetch_by_id(@account_id) }
    end

    def run_on_replica(&block)
      Sharding.run_on_shard(@shard.shard_name) do
        Sharding.run_on_replica do
          yield if block_given?
        end
      end
    end
  end
end
