Helpkit::Application.configure do
  # Settings specified here will take precedence over those in config/application.rb

  # Code is not reloaded between requests
  config.cache_classes = true

  # Full error reports are disabled and caching is turned on
  config.consider_all_requests_local       = false
  config.action_controller.perform_caching = true

  config.eager_load = true

  # Compress JavaScripts and CSS
  config.assets.js_compressor = Uglifier.new(harmony: true)

  # Don't fallback to assets pipeline if a precompiled asset is missed
  config.assets.compile = true

  # Generate digests for assets URLs
  config.assets.digest = true

  # Defaults to nil and saved in location specified by config.assets.prefix
  # config.assets.manifest = YOUR_PATH

  # Specifies the header that your server uses for sending files
  # config.action_dispatch.x_sendfile_header = "X-Sendfile" # for apache
  # config.action_dispatch.x_sendfile_header = 'X-Accel-Redirect' # for nginx

  # Force all access to the app over SSL, use Strict-Transport-Security, and use secure cookies.
  config.force_ssl = true

  config.ssl_options = {
    redirect: {
      exclude: -> request do
        if request.domain.nil?
          Rails.logger.info "[ssl_redirect_skipped] Request domain is nil, skipping ssl redirect. host: #{request.host}, path: #{request.path}, req_id: #{request.x_request_id}"
          return true
        end
        edge_request = (request.domain.include?('.edge') && request.subdomains.first.eql?(AppConfig[:freshops_subdomain][PodConfig['CURRENT_POD']]))
        channel_api = request.path.starts_with?('/api/channel/')
        private_api = request.path.starts_with?('/api/_/')
        bots_api = request.path.starts_with?('/fdadmin/fsbot/')
        edge_request || channel_api || private_api || bots_api
      end
    }
  }

  config.log_level = ENV["LOGGING_LEVEL"] ? ENV["LOGGING_LEVEL"].to_sym : :info

  # Prepend all log lines with the following tags
  # config.log_tags = [ :subdomain, :uuid ]
  config.log_tags = [ :uuid ]

  # Use a different logger for distributed setups
  # config.logger = ActiveSupport::TaggedLogging.new(SyslogLogger.new)

  # Use a different cache store in production
  # config.cache_store = :mem_cache_store

  # Enable serving of images, stylesheets, and JavaScripts from an asset server
  # config.action_controller.asset_host = "http://assets.example.com"

  # Precompile additional assets (application.js, application.css, and all non-JS/CSS are already added)
  # config.assets.precompile += %w( search.js )

  # Disable delivery errors, bad email addresses will be ignored
  # config.action_mailer.raise_delivery_errors = false

  # Enable threaded mode
  # config.threadsafe!

  # Enable locale fallbacks for I18n (makes lookups for any locale fall back to
  # the I18n.default_locale when a translation can not be found)
  config.i18n.fallbacks = true

  # Send deprecation notices to registered listeners
  config.active_support.deprecation = :log

  # Remove deprecated TimeWithZone name behavior. When true, the deprecated
  # TimeWithZone#name and related time-with-zone name APIs are no longer available,
  # avoiding deprecation warnings and preparing for future Rails versions.
  config.active_support.remove_deprecated_time_with_zone_name = true

  config.after_initialize do
    Sass::Plugin.options[:never_update] = true
  end

  # Need to set records for assets1..10.freshdesk.com
  if defined?(PhusionPassenger)
    config.action_controller.asset_host = Proc.new { |source, request= nil, *_|
      $asset_sync_https_url.sample
    }
    PhusionPassenger.on_event(:after_installing_signal_handlers) do
      require 'rbtrace'
    end
  else
    require 'rbtrace'
  end

  TurboSprockets.configure do |config|
    config.preloader.worker_count = 8
    config.precompiler.worker_count = 8 
  end

end

if defined?(PhusionPassenger)
  PhusionPassenger.on_event(:starting_worker_process) do |forked|
    if forked
      $organisation_client = Freshworks::Organisation::V2::OrganisationService::Client.new
      $account_client = Freshworks::Account::V2::AccountService::Client.new
      $user_client = Freshworks::User::V2::UserService::Client.new
      $user_hash_client = Freshworks::User::V2::UserHashService::Client.new
      $bundle_client = Freshworks::Bundle::V2::BundleService::Client.new
      $portal_client = Freshworks::Portal::V2::PortalService::Client.new
      $useralias_client = Freshworks::Useralias::V2::UserAliasService::Client.new
      $workspace_client = Freshworks::Workspace::V2::WorkspaceService::Client.new
      $productgroup_client = Freshworks::Productgroup::V2::ProductGroupService::Client.new
      $product_user_role_client = Freshworks::Productuserrole::V2::ProductUserRoleService::Client.new
      $product_user_role_mapping_client = Freshworks::Productuserrolemapping::V2::ProductUserRoleMappingService::Client.new
      $user_workspace_client = Freshworks::User::V2::UserWorkspaceManagementService::Client.new
      $rbac_read = Freshworks::Platformauthz::Freshservice::Read::PlatformAuthzFreshServiceReadService::Client.new
      $platform_authz_read = Freshworks::Platformauthz::Read::PlatformAuthzReadService::Client.new
      $user_portal_mapping_client = Freshworks::Userportalmapping::V2::UserPortalMappingService::Client.new
      require 'prometheus_exporter/instrumentation'
      PrometheusExporter::Instrumentation::Process.start(type: "passenger")
    end
  end
end
