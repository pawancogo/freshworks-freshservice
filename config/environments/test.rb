# frozen_string_literal: true
require 'factory_bot_rails'

Helpkit::Application.configure do
  require Rails.root.join('lib/env_helper')
  # Settings specified here will take precedence over those in config/application.rb

  # The test environment is used exclusively to run your application's
  # test suite. You never need to work with it otherwise. Remember that
  # your test database is "scratch space" for the test suite and is wiped
  # and recreated between test runs. Don't rely on the data there!
  config.i18n.raise_on_missing_translations = true
  config.cache_classes = true
  config.eager_load = true

  config.public_file_server.headers = "public, max-age=3600"
  config.active_support.test_order = :sorted
  config.active_record.verbose_query_logs = true

  # Log error messages when you accidentally call methods on nil
  config.whiny_nils = true

  # Show full error reports and disable caching
  config.consider_all_requests_local       = false
  config.action_controller.perform_caching = false

  # Raise exceptions instead of rendering exception templates
  config.action_dispatch.show_exceptions = false

  # Disable request forgery protection in test environment
  config.action_controller.allow_forgery_protection    = false

  # Tell Action Mailer not to deliver emails to the real world.
  # The :test delivery method accumulates sent emails in the
  # ActionMailer::Base.deliveries array.
  config.action_mailer.delivery_method = :test

  config.action_mailer.perform_deliveries = false

  config.active_support.deprecation = lambda do |message, _callstack|
    ignored = message.include?('segment in a route is deprecated') || message.include?('Using legacy connection handling is deprecated') || message.include?('Falling back to an asset that may be in the public folder')
    raise ActiveSupport::DeprecationException, message unless ignored
  end

  # Remove deprecated TimeWithZone name behavior. When true, the deprecated
  # TimeWithZone#name and related time-with-zone name APIs are no longer available,
  # avoiding deprecation warnings and preparing for future Rails versions.
  config.active_support.remove_deprecated_time_with_zone_name = true

  # Print deprecation notices to the stderr
  # config.active_support.deprecation = :log
  #
  # config.active_support.disallowed_deprecation = :raise
  #
  # Tell Active Support which deprecation messages to disallow.
  # config.active_support.disallowed_deprecation_warnings = ["ActiveModel::Errors", "Rendering actions with '.' in the name is deprecated", "Initialization autoloaded the constant"]

  # By default, it is true, and if this is true, while running test db:prepare rake task will be triggered
  # which drops and recreate the DB before running tests
  config.active_record.maintain_test_schema = false

  if ENV['DEV_CONTAINER']
    config.logger = ActiveSupport::TaggedLogging.new(ActiveSupport::Logger.new(STDOUT))
    config.logger.extend(ActiveSupport::Logger.broadcast(Logger.new('log/test.log')))
  end
  # This line sets the queue adapter for active job to run jobs inline, without using a separate queue.
  # Ref: https://github.com/rails/rails/issues/46797
  config.active_job.queue_adapter = :inline

  config.after_initialize do
    Bullet.enable = true
    Bullet.unused_eager_loading_enable = true
    Bullet.counter_cache_enable = false
    Bullet.n_plus_one_query_enable = true
    Bullet.rails_logger = true
    Bullet.bullet_logger = true
    Bullet.stacktrace_excludes = ['spec/support']
    Bullet.raise = false
    if EnvHelper.ci?
      Bullet::Notification.const_set('NPlusOneQuery', Bullet::Notification::CustomNPlusOneQuery)
      Bullet::Notification.const_set('UnusedEagerLoading', Bullet::Notification::CustomUnusedEagerLoading)
    end
  end

  # In case you wish to view logs in CI for the entire test suite, you can use the below job and check the debug logs checkbox
  # https://freshservice-lts.runwayci.com/job/FRESHSERVICE/job/freshservice-unitTest-DEV-RAILS4/
  unless EnvHelper.rpsec_debug_mode?
    # In CI environment, we use only minial logs to reduce the overhead of writing to the logs    
    ActiveRecord::Base.logger = nil
    config.logger = ActiveSupport::TaggedLogging.new(Logger.new(nil))
    config.log_level = :fatal
  end
end

if defined?(PhusionPassenger)
  PhusionPassenger.on_event(:starting_worker_process) do |forked|
    if forked
      $organisation_client = Freshworks::Organisation::V2::OrganisationService::Client.new
      $account_client = Freshworks::Account::V2::AccountService::Client.new
      $user_client = Freshworks::User::V2::UserService::Client.new
      $user_hash_client = Freshworks::User::V2::UserHashService::Client.new
      $useralias_client = Freshworks::Useralias::V2::UserAliasService::Client.new
      $workspace_client = Freshworks::Workspace::V2::WorkspaceService::Client.new
      $productgroup_client = Freshworks::Productgroup::V2::ProductGroupService::Client.new
      $bundle_client = Freshworks::Bundle::V2::BundleService::Client.new
    end
  end
end

# Loads all test environment overrides before the config/initializers are loaded
Dir[Rails.root.join('spec/initializers/*.rb')].each { |spec_initializer| require spec_initializer }
