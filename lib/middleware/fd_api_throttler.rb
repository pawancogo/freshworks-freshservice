require 'rack/throttle'

# frozen_string_literal: true
module Middleware
  class FdApiThrottler < Rack::Throttle::Hourly

    include Helpdesk::ApiMethods

    FRESHSERVICE_DOMAIN = 'freshservice'
    SKIPPED_SUBDOMAINS =  %w(admin billing signup freshsignup email login emailparser mailboxparser freshops) + FreshopsSubdomains + PartnerSubdomains 
    THROTTLE_PERIOD = 1.minute.to_i
    API_LIMIT = 1000
    DEFAULT_USED_LIMIT = 1
    API_CURRENT_VERSION = 'v2'
    NOT_FOUND_RESPONSE = [404, { 'Content-Type' => 'application/json' }, [' ']]
    LIMIT_EXCEEDED_MESSAGE = [{ message: 'You have exceeded the limit of requests per minute' }.to_json]
    CHANNEL_PATH = '/api/channel/'.freeze # used in channels (like slack) integration
    SKIPPED_PATHS = %w(/api/channel/slack/message /api/channel/msteams/message /api/channel/ubx).freeze

    def initialize(app, options = {})
      super(app, options)
      @app = app
    end

    def call(env)
      @request = Rack::Request.new(env)
      @host = env['HTTP_HOST']
      @shard = fetch_shard(env)
      @key = nil

      ::Current.private_api = @request.env["PATH_INFO"].include?(::ApplicationConcern::PRIVATE_NAMESPACE)

      if @shard.try(:not_found?)
        @status, @headers, @response = NOT_FOUND_RESPONSE
      elsif throttle?
        @api_limit = api_min_limit[:total] # overall_min_limit of account's plan for Throttling
        increment_redis_key(DEFAULT_USED_LIMIT)

        if allowed?
          @status, @headers, @response = @app.call(@request.env)
          # In order to avoid a 'get' and an 'incrby' call to redis for every request, 'incrby' is being called twice conditionally.
          increment_redis_key(extra_credits) unless extra_credits == 0
          set_rate_limit_headers if @count
          Rails.logger.debug("FdApiThrottler :: Throttled :: Host: #{@host}, Count: (#{@count})")
        else
          @status, @headers, @response = [429, { 'Retry-After' => retry_after.to_s, 'Content-Type' => 'application/json' },
                                          LIMIT_EXCEEDED_MESSAGE]
          Rails.logger.error("API 429 Error :: Time: #{Time.now}, Host: #{@host}, Count: #{@count}}")
        end
      else
        @status, @headers, @response = @app.call(@request.env)
      end

      set_version_headers unless @status == 404 # Version will not be present if status is 404
      [@status, @headers, @response]
    ensure
      unset_current_account
      unset_shard_in_env(env)
    end

    private

    def account_id
      @shard.try(:account_id)
    end

    def skipped_domain?
      split_host = @host.split('.')
      subdomain = split_host[0]
      domain = split_host[1]
      channel_subdomain?(subdomain) || (SKIPPED_SUBDOMAINS.include?(subdomain) && domain == FRESHSERVICE_DOMAIN)
    end

    def skipped_path?
      SKIPPED_PATHS.any? { |path| @request.env['PATH_INFO'].include?(path) }
    end

    def throttle?
      return false if skipped_domain? || skipped_path? || fluffy_rate_limited? || Rails.env.test?
      if !private_api? && account_id && !@request.env['HTTP_X_FW_RATELIMITING_MANAGED'].nil?
        Rails.logger.error "Fluffy rate limit not enabled for account #{account_id}"
        signup_to_fluffy account_id
      end
      !private_api? && account_id
    end

    def channel_subdomain?(subdomain)
      subdomain.eql?(AppConfig['freshchannel'][PodConfig['CURRENT_POD']])
    end

    def private_api?
      ::Current.private_api?
    end

    def increment_redis_key(used)
      @count = increment_redis(key, used)
      set_redis_expiry(key, THROTTLE_PERIOD) if @count <= used_limit # Setting expiry for first time.
    end

    def allowed?
      @shard.try(:ok?) ? @count <= @api_limit : true
    end

    def retry_after
      newrelic_begin_rescue { return $rate_limit.ttl(key) }
    end

    def extra_credits
      RequestStore.store[:extra_credits]
    end

    def set_rate_limit_headers # Rate Limit headers are not set when status is 429
      remaining = [(@api_limit - @count), 0].max.to_s
      @headers.merge!('X-RateLimit-Total' => @api_limit.to_s, 'X-RateLimit-Remaining' => remaining,
        'X-RateLimit-Used' => used_limit.to_s)
    end

    def set_version_headers
      version = api_version
      @headers.merge!('X-Freshservice-API-Version' => "latest=#{API_CURRENT_VERSION}; requested=#{version}") if version
    end

    def fetch_plan_id
      Sharding.run_on_shard(@shard.shard_name) do
        Subscription.fetch_by_account_id(account_id)&.plan_id
      end
    rescue => e
      Rails.logger.error "Exception on FdApiThrottler ::: #{e.message}"
      NewRelic::Agent.notice_error(e, custom_params: { description: 'Freshservice API Throttler Error', 
        domain: @host, account_id: account_id })
    end

    def increment_redis(key, used)
      newrelic_begin_rescue { return $rate_limit.INCRBY(key, used.to_i) }
    end

    def set_redis_expiry(key, expires)
      newrelic_begin_rescue { $rate_limit.expire(key, expires) }
    end

    def key
      @key ||= Redis::RedisKeys.key(:api_throttler_v2, account_id)
    end

    def used_limit
      DEFAULT_USED_LIMIT + extra_credits.to_i
    end

    def api_version
      @request.env['action_dispatch.request.path_parameters'].try(:[], :version) # This parameter would come from api_routes
    end

    # This is the first custom middleware which has account based logic where the api request will hit first.
    # So setting env & thread variable here and unsetting it in ensure block. Only CorsEnabler is present above this in the chain.
    # If any middleware is going to be at the top of the chain with account based logic, all this should move there.
    def fetch_shard(env)
      shard = ShardMapping.lookup_with_domain(env["HTTP_HOST"])
      if shard
        env['SHARD'] = shard
        # Finding account & setting it in the thread variable also here. So trusted ip & controller will make use of it.
        # Instead of finding the account repeatedly in trusted_ip & controllers.
        Sharding.run_on_shard(shard.shard_name) do
          account = ::Account.fetch_by_id(shard.account_id)
          account ? account.make_current : unset_current_account
        end
      else
        unset_shard_in_env(env)
        unset_current_account
      end
      env['SHARD']
    end
 
    def unset_shard_in_env(env)
      env['SHARD'] = nil
    end
 
    def unset_current_account
      Thread.current[:account] = nil
    end

    def fluffy_rate_limited?
      @request.env['HTTP_X_FW_RATELIMITING_MANAGED'] && (@request.env['HTTP_X_FW_RATELIMITING_MANAGED'].eql?("true") || @request.env['HTTP_X_FW_RATELIMITING_MANAGED'].eql?(true))
    end

    def signup_to_fluffy account_id
      # Signup to fluffy if job is not already enqueued and not accessed using cname
      if(!$rate_limit.sismember(Redis::RedisKeys::FLUFFY_SIGNUP_PROGRESS, account_id) && @host.include?(ApiConstants::ALLOWED_DOMAIN))
        $rate_limit.sadd(Redis::RedisKeys::FLUFFY_SIGNUP_PROGRESS, account_id)
        SidekiqWorker.enqueue(UpdateFluffy, { account_id: account_id, action: "create_account", granularity: "HOUR", from_throttler: true})
      end
    end
  end
end
