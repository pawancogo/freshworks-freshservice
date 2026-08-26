# frozen_string_literal: true
require 'factory_bot_rails' unless ENV.fetch('RAILS_ASSET_BUILD', false)

Helpkit::Application.configure do
  # Settings specified here will take precedence over those in config/environment.rb

  # The production environment is meant for finished, "live" apps.
  # Code is not reloaded between requests
  config.i18n.raise_on_missing_translations = true

  config.log_level = ENV["LOGGING_LEVEL"] ? ENV["LOGGING_LEVEL"].to_sym : :info

  config.cache_classes = true
  config.eager_load = true

  config.action_controller.allow_forgery_protection = true

  config.active_support.deprecation = :log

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

  # Setting this to false will stop dumping the schema file
  # Adding it for staging, so after migration we wont get readonly container error
  config.active_record.dump_schema_after_migration = false

  # Remove deprecated TimeWithZone name behavior. When true, the deprecated
  # TimeWithZone#name and related time-with-zone name APIs are no longer available,
  # avoiding deprecation warnings and preparing for future Rails versions.
  config.active_support.remove_deprecated_time_with_zone_name = true

  # Compress JavaScripts and CSS
  config.assets.js_compressor = Uglifier.new(harmony: true)

  # Don't fallback to assets pipeline if a precompiled asset is missed
  config.assets.compile = true

  # Generate digests for assets URLs
  config.assets.digest = true

  # Use a different logger for distributed setups
  # config.logger = SyslogLogger.new

  #ActiveRecord::Base.logger = Logger.new("log/debug.log")

  # Full error reports are disabled and caching is turned on
  config.action_controller.perform_caching             = true
  config.action_view.cache_template_loading            = true

  # Use a different cache store in production
  # config.cache_store = :mem_cache_store

  #ActiveRecord::Base.logger = Logger.new("log/debug.log")
  MAX_LOG_CHARACHTER = 15000
  log_file_name = ENV["LOG_FILE_NAME"].presence || Rails.env
  log_path = Rails.root.join("log", "#{log_file_name}.log")
  raw_logger = ActiveSupport::Logger.new(log_path)
  # Capture the original formatter (SimpleFormatter)
  original_formatter = ActiveSupport::Logger::SimpleFormatter.new
  raw_logger.formatter = proc do |severity, time, progname, msg|
    truncated_msg = (String === msg) ? msg[0..MAX_LOG_CHARACHTER] : msg.inspect[0..MAX_LOG_CHARACHTER]
    original_formatter.call(severity, time, progname, truncated_msg)
  end
  config.logger = ActiveSupport::TaggedLogging.new(raw_logger)

  config.log_tags = [ :uuid ]

  config.active_record.verbose_query_logs = true

  # Disable delivery errors, bad email addresses will be ignored
  # config.action_mailer.raise_delivery_errors = false

  config.after_initialize do
    Sass::Plugin.options[:never_update] = true
    if ENV['RSPEC']
      Bullet.enable = true
      Bullet.n_plus_one_query_enable = false
      Bullet.counter_cache_enable        = false
      Bullet.unused_eager_loading_enable = false
      Bullet.raise = true
    end
  end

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

# Disable delivery errors, bad email addresses will be ignored
# config.action_mailer.raise_delivery_errors = false
if defined?(PhusionPassenger)
  PhusionPassenger.on_event(:starting_worker_process) do |forked|
    if forked
      $organisation_client = Freshworks::Organisation::V2::OrganisationService::Client.new
      $account_client = Freshworks::Account::V2::AccountService::Client.new
      $user_client = Freshworks::User::V2::UserService::Client.new
      $bundle_client = Freshworks::Bundle::V2::BundleService::Client.new
      $user_hash_client = Freshworks::User::V2::UserHashService::Client.new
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


# This is used only in test environment, This will be removed in future as the the test suite
# executes in the Staging env in CI.
require 'env_helper'
