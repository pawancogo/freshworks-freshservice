# frozen_string_literal: true
require "#{Rails.root}/lib/middleware/disable_assets_logger"
require 'rbtrace'
require 'factory_bot_rails'

Helpkit::Application.configure do
  # Settings specified here will take precedence over those in config/application.rb

  # In the development environment your application's code is reloaded on
  # every request. This slows down response time but is perfect for development
  # since you don't have to restart the web server when you make code changes.
  config.i18n.raise_on_missing_translations = true
  config.cache_classes = false
  config.allow_concurrency = false

  config.eager_load = false

  # rails needs a load_path containing generators/**/* pattern to recognise it as a valid rails generator.
  # using engine_generators as a dummy encapsulation.
  config.autoload_paths += Dir["engine_generators"]

  # Log error messages when you accidentally call methods on nil.
  config.whiny_nils = true

  # Show full error reports and disable caching
  config.consider_all_requests_local       = true
  config.action_controller.perform_caching = false
  
  # Only reloading classes if dependencies files changed
  config.reload_classes_only_on_change = true

  # Don't care if the mailer can't send
  # config.action_mailer.raise_delivery_errors = false

  config.active_record.verbose_query_logs = true

  # Print deprecation notices to the Rails logger
  config.active_support.deprecation = lambda do |message, _callstack|
    ignored = message.include?('segment in a route is deprecated') || message.include?('Using legacy connection handling is deprecated')
    raise ActiveSupport::DeprecationException, message unless ignored
  end

  # Remove deprecated TimeWithZone name behavior. When true, the deprecated
  # TimeWithZone#name and related time-with-zone name APIs are no longer available,
  # avoiding deprecation warnings and preparing for future Rails versions.
  config.active_support.remove_deprecated_time_with_zone_name = true

  # Do not compress assets
  config.assets.js_compressor = Uglifier.new(harmony: true)

  # In Rails 6, hosts are blocked unless defined in config
  config.hosts << /.*\.freshservice-dev\.com/

  config.log_tags = [ :uuid ]

  if ENV['DEV_CONTAINER']
    config.logger = ActiveSupport::TaggedLogging.new(ActiveSupport::Logger.new(STDOUT))
    config.logger.extend(ActiveSupport::Logger.broadcast(Logger.new('log/development.log')))
  end
  
  # No Digest paths for Development environment
  config.assets.digest = false

  # Expands the lines which load the assets
  config.assets.debug = false

  config.after_initialize do
    Bullet.enable = true
    Bullet.alert = false
    Bullet.rails_logger = true
    Bullet.bullet_logger = true
  end

  config.action_controller.asset_host = Proc.new { |source, request= nil, *_|
    $asset_sync_https_url.sample
  }

  config.middleware.use I18n::JS::Middleware

  if ENV['DISABLE_SPROCKETS_PARALLELISATION']
    # https://freshworks.freshrelease.com/ws/FS/tasks/FS-275062
    TurboSprockets.configure do |config|
      config.preloader.enabled = false
    end
  else
    # https://freshworks.freshrelease.com/ws/FS/tasks/FS-277452
    TurboSprockets.configure do |config|
      is_dev_container = ActiveRecord::Type::Boolean.new.cast(ENV['DEV_CONTAINER'])
      config.preloader.enabled = (is_dev_container && !ENV['SIDEKIQ_SERVER']) ||
        !ActiveRecord::Type::Boolean.new.cast($infra['API_LAYER']) || false
      config.preloader.worker_count = [ Etc.nprocessors - 3, ENV.fetch('SPROCKETS_DEV_PARALLELISATION', 7).to_i ].min
    end
    config.assets.js_compressor = nil
    config.assets.css_compressor = nil
    config.assets.digest = true
    config.assets.configure do |asset_env|
      asset_env.cache = Sprockets::Cache::FileStore.new(
        "tmp/cache/assets",
        300.megabytes # Avoid garbage collection issues with large cache sizes.
      )
    end
  end
end

if defined?(PhusionPassenger)
  PhusionPassenger.on_event(:starting_worker_process) do |forked|
    if forked
      $organisation_client = Freshworks::Organisation::V2::OrganisationService::Client.new
      $account_client = Freshworks::Account::V2::AccountService::Client.new
      $user_client = Freshworks::User::V2::UserService::Client.new
      $user_hash_client = Freshworks::User::V2::UserHashService::Client.new
      $portal_client = Freshworks::Portal::V2::PortalService::Client.new
      $useralias_client = Freshworks::Useralias::V2::UserAliasService::Client.new
      $workspace_client = Freshworks::Workspace::V2::WorkspaceService::Client.new
      $productgroup_client = Freshworks::Productgroup::V2::ProductGroupService::Client.new
      $bundle_client = Freshworks::Bundle::V2::BundleService::Client.new
      $product_user_role_client = Freshworks::Productuserrole::V2::ProductUserRoleService::Client.new
      $product_user_role_mapping_client = Freshworks::Productuserrolemapping::V2::ProductUserRoleMappingService::Client.new
      $user_workspace_client = Freshworks::User::V2::UserWorkspaceManagementService::Client.new
      $rbac_read = Freshworks::Platformauthz::Freshservice::Read::PlatformAuthzFreshServiceReadService::Client.new
      $platform_authz_read = Freshworks::Platformauthz::Read::PlatformAuthzReadService::Client.new
      $user_portal_mapping_client = Freshworks::Userportalmapping::V2::UserPortalMappingService::Client.new
    end
  end
end

