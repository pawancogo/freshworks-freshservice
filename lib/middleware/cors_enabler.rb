# frozen_string_literal: true

require 'rack/cors'

module Middleware
  class CorsEnabler < Rack::Cors

    include Redis::OthersRedis

    CORS_RESOURCE_CONFIG = {
      headers: :any,
      methods: [:get, :post, :put, :patch, :delete, :options],
      max_age: 86400, # allows client to cache preflight request for 24 hours
      credentials: false, # we are setting credentials header in cors as false because we need not allow the XHR cross-origin requests when they are using withCredentials attribute as true (withCredential false will not allow browsers to access cookies)
      # http://stackoverflow.com/questions/25673089/why-is-access-control-expose-headers-needed
      expose: ['X-Path', 'X-Method', 'X-Query-String', 'X-Ua-Compatible', 'X-Meta-Request-Version', 'X-Request-Id', 'X-Runtime'] # Should have all the custom headers that server will send else your client will not have access to those headers
    }

    RESOURCE_PATH_REGEX = /\/.+(\.json|\?(format=json)|(.+)format=json(.+))|\/api\/(.+)/

    SIGNUP_PATH = '/accounts/new_signup_free'
    EMAIL_ONLY_SIGNUP_PATH = '/accounts/email_only_signup'

    WHITELISTED_SIGNUP_DOMAINS = Set.new(YAML::load_file(Rails.root.join('config','whitelisted_signup_domains.yml'))).freeze

    SIGNUP_CORS_CONFIG = {
      headers: :any,
      methods: [:get, :post],
      credentials: true,
      expose: %w[X-Envoy-Upstream-Service-Time X-Runtime]
    }.freeze

    def initialize(app, options = {})
      super(app, options)
      @app = app
    end

    # @all_resources is not initialized again for new request in super class. Hence empty array.
    def allow(&block)
      @all_resources = [] 
      super(&block)
    end

    def call(env)
      return @app.call(env) unless(env['HTTP_ORIGIN'])
        
      if signup_request?(env) && valid_signup_domain?(env)
        allow do
          origins env['HTTP_ORIGIN']
          resource SIGNUP_PATH, SIGNUP_CORS_CONFIG
        end
      elsif email_only_signup_request?(env) && valid_signup_domain?(env)
        allow do
          origins env['HTTP_ORIGIN']
          resource EMAIL_ONLY_SIGNUP_PATH, SIGNUP_CORS_CONFIG
        end
      else
        allow do 
          origins "*"
          resource RESOURCE_PATH_REGEX, CORS_RESOURCE_CONFIG
        end
      end
      super(env)
    end

    private

    def signup_request?(env)
      env["PATH_INFO"].eql?(SIGNUP_PATH)
    end

    def email_only_signup_request?(env)
      env["PATH_INFO"].eql?(EMAIL_ONLY_SIGNUP_PATH)
    end

    def valid_signup_domain?(env)
      WHITELISTED_SIGNUP_DOMAINS.include?(env["HTTP_ORIGIN"]) || \
        MemoizeUntil.hour(:whitelisted_signup_domains) {
          get_others_smembers(Redis::RedisKeys::WHITELISTED_SIGNUP_DOMAINS)
        }.include?(env["HTTP_ORIGIN"])
    end
  end
end
