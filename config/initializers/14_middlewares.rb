Rails.application.configure do
  # Configuring middlewares -- Game begins from here ;)
  # Disabling query cache to avoid quering global shard on request start since all are cached
  unless Rails.env.development?
    require Rails.root.join('lib/redis/others_redis')
    require Rails.root.join('lib/middleware/cors_enabler')
  end
  require Rails.root.join('lib/middleware/pod_redirect')
  require Rails.root.join('lib/middleware/health_check')
  require Rails.root.join('lib/middleware/bad_multipart_form_data_sanitizer')
  require Rails.root.join('components/cmdb/lib/cmdb/client/discovery_errors')
  require Rails.root.join('lib/itil/service_auth')
  require Rails.root.join('lib/redis/others_redis')
  require Rails.root.join('lib/middleware/api_throttler')
  require Rails.root.join('lib/middleware/trusted_ip')
  require Rails.root.join('lib/middleware/custom_logging')
  config.middleware.delete ActiveRecord::QueryCache
  config.middleware.insert_before 0, Middleware::CorsEnabler unless Rails.env.development?
  config.middleware.insert_before 0, Middleware::PodRedirect
  config.middleware.insert_before 0, Middleware::HealthCheck
  config.middleware.insert_before ActionDispatch::Cookies, Rack::SSL
  config.middleware.insert_before Rack::Runtime, Middleware::BadMultipartFormDataSanitizer
  config.middleware.insert_before Rack::Runtime, Rack::URISanitizer
  config.middleware.use Middleware::ApiThrottler, max: 1000
  config.middleware.use Middleware::TrustedIp
  config.middleware.insert_before Rack::Runtime, Middleware::CustomLogging
  # Including actionpatch-xmlparser gem is enough and no need to include a middleware in rails 5, also this class is not available

  if $infra['API_LAYER'] && ENV['DEV_CONTAINER'].blank?
    require Rails.root.join('lib/middleware/api_request_interceptor')
    require Rails.root.join('lib/helpdesk/api_methods')
    require Rails.root.join('lib/middleware/fd_api_throttler')
    config.middleware.delete Middleware::ApiThrottler
    config.middleware.insert_before Middleware::TrustedIp, Middleware::ApiRequestInterceptor

    # API layer uses new verison API throttler. Hence deleted the above middleware and inserted new.
    config.middleware.insert_before Middleware::ApiRequestInterceptor, Middleware::FdApiThrottler, max: 1000

    # This middleware will attempt to return the contents of a file's body from disk in the response.
    # If a file is not found on disk, the request will be delegated to the application stack.
    # This middleware is commonly initialized to serve assets from a server's `public/` directory.
    config.middleware.delete ActionDispatch::Static

    # Adds response time header to response.
    config.middleware.delete Rack::Runtime

    # Callbacks for each request.
    config.middleware.delete ActionDispatch::Callbacks

    # Flash
    config.middleware.delete ActionDispatch::Flash

    # We are not allowing HEAD for CORS.
    config.middleware.delete Rack::Head

    # https://github.com/rack/rack/blob/master/lib/rack/conditionalget.rb
    # env['HTTP_IF_MODIFIED_SINCE'] or env['HTTP_IF_NONE_MATCH'] should be present in response headers, for this to work.
    config.middleware.delete Rack::ConditionalGet

    # set_cache_buster sets "no-cache" header, which makes this middleware superfluous.
    # Refer to https://github.com/rack/rack/blob/master/lib/rack/etag.rb for rationale.
    config.middleware.delete Rack::ETag

    # sets X-UA-Compatible header, used by browsers.
    # https://github.com/rails-api/rails-api/pull/66
    # config.middleware.delete ActionDispatch::BestStandardsSupport

    # Authentication
    config.middleware.delete OpenIdAuthentication

    # Authentication
    config.middleware.delete OmniAuth::Builder

    # A gem which helps you detect the users preferred language,
    # as sent by the "Accept-Language" HTTP header. Used only in account create.
    config.middleware.delete HttpAcceptLanguage::Middleware
  end

  if $infra['FRESHID_LAYER'] || ENV['DEV_CONTAINER']
    require 'middleware/freshid_callback_api_authenticator'
    config.middleware.insert_before Middleware::TrustedIp, Middleware::FreshidCallbackApiAuthenticator
  end

  if Rails.env.development?
    require Rails.root.join('lib/middleware/turbo_assets')
    config.middleware.insert 0, Middleware::TurboAssets
    config.middleware.insert_before Rack::MethodOverride, Middleware::DisableAssetsLogger
    config.middleware.insert_after Middleware::HealthCheck, Rack::Cors do 
      allow do  
        origins /(.*)/
        resource '*', headers: :any, methods: :any, credentials: true, expose: ['X-Path', 'X-Method', 'X-Query-String', 'X-Ua-Compatible', 'X-Meta-Request-Version', 'X-Request-Id', 'X-Runtime']
      end 
    end
  end
  #config.middleware.insert_before ActionDispatch::ParamsParser, "Middleware::ApiRequestInterceptor"
end
