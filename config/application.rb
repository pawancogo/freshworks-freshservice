require_relative 'boot'

require "rails"

%w(
  active_record/railtie
  action_controller/railtie
  action_view/railtie
  action_mailer/railtie
  sprockets/railtie
).each do |railtie|
  require railtie
end

require 'rack/throttle'
require 'gapps_openid'
require "rack/ssl"

# Rack gem tries to write temp files for splitting large payloads into multipart.
# It uses ruby Tempfile class to choose a temp directory, which will return /tmp
# if below ENV is not set. In old setup /tmp will have sticky bit set and that
# will be mounted from instance into application container and it used to work.
# In k8s that's not possible, we can only mount /tmp as an empty directory. As
# /tmp is world writable and doesn't have sticky bit set, /tmp will not be chosen
# and Tempfile will fallback to Rails.root which is in a read only filesystem.
# We cannot set sticky bit in /tmp from app as app is run in deploy user context.
# Hence by setting below ENV variable, Tempfile would return /tmp/tmpfile, a 
# directory created at runtime by deploy user, who owns it and is the only user
# who can write to it, solving all above problems.
ENV['TMP'] = "/tmp/tmpfile" if Rails.env.staging? || Rails.env.production?

#In Rack gem, if we are not setting mutipart limit explicitly, it is taking 128 as multipart limit.
# Because of this, there are some multipart limit reached errors which leads to 502 in email layer.
# So setting rack multi part limit to 512
Rack::Utils.multipart_part_limit = 512

if defined?(Bundler)
  # If you precompile assets before deploying to production, use this line
  # Bundler.require(*Rails.groups(:assets => %w(development test)))
  # If you want your assets lazily compiled in production, use this line
  Bundler.require(*Rails.groups)
end

module Helpkit
  MAX_LOG_CHARACHTER = 15000

  class Application < Rails::Application
    # Settings in config/environments/* take precedence over those specified here.
    # Application configuration should go into files in config/initializers
    # -- all .rb files in that directory are automatically loaded.
    config.active_record.use_yaml_unsafe_load = true

    # Use legacy connection handling to support Rails 6.1
    config.active_record.legacy_connection_handling = true
    config.active_record.belongs_to_required_by_default = false

    # do not use /**/* as api/routes.rb is also under routes folder which is appended only for v2.
    config.paths["config/routes.rb"].concat(Dir[Rails.root.join('config', 'routes', '*.rb')])
    $infra = YAML.load_file(File.join(Rails.root, 'config', 'infra_layer.yml'))

    # to start API server in the same repo
    $infra['API_LAYER'] ||= ENV["API_LAYER"]

    config.custom_engines = []

    #we can load the api routes with-out condition after renaming the actions change_url in accounts_controller.rb and subscription_admin/accounts_controller.rb
    if $infra['API_LAYER']
        config.paths["config/routes.rb"] << "config/routes/api/routes.rb"
    end
    config.paths["app/views"] << "api/app/views"
    config.paths["app/controllers"] << "api/app/controllers"

    config.eager_load_paths += Dir["#{config.root}/{lib,api/{app/*,lib,app/controllers/concerns}}"]

    def attach_(engine)
        config.custom_engines << engine

        engine.config.eager_load_paths << "#{engine.config.root}/lib"
    end

    # Set Time.zone default to the specified zone and make Active Record auto-convert to this zone.
    # Run "rake -D time" for a list of tasks for finding time zone names. Default is UTC.
    # config.time_zone = 'Central Time (US & Canada)'
    config.time_zone = 'Chennai'
    # config.exceptions_app = ->(env) { ExceptionsController.action(:show).call(env) }

    # The default locale is :en and all translations from config/locales/*.rb,yml are auto loaded.
    config.i18n.load_path += Dir[Rails.root.join('config', 'locales', '**', '*.{rb,yml}').to_s]
    # config.i18n.default_locale = :de

    # Configure the default encoding used in templates for Ruby 1.9.
    config.encoding = "utf-8"

    # Configure sensitive parameters which will be filtered from the log file.
    # config.filter_parameters += [:password]

    # Enable escaping HTML in JSON.
    config.active_support.escape_html_entities_in_json = true

    # Use SQL instead of Active Record's schema dumper when creating the database.
    # This is necessary if your schema can't be completely dumped by the schema dumper,
    # like if you have constraints or database-specific column types
    # config.active_record.schema_format = :sql

    # Enforce whitelist mode for mass assignment.
    # This will create an empty whitelist of attributes available for mass-assignment for all models
    # in your app. As such, your models will need to explicitly whitelist or blacklist accessible
    # parameters by using an attr_accessible or attr_protected declaration.
    # NOTE: Deprecated - removed protected_attributes gem, using strong parameters instead
    # config.active_record.whitelist_attributes = false
    config.active_record.include_root_in_json = true
    config.active_record.store_full_sti_class = true

    # Enable the asset pipeline
    config.assets.enabled = true

    # Version of your assets, change this if you want to expire all your assets
    config.assets.version = '1.0'

    config.action_controller.include_all_helpers = false
    # Raising an Exception if unpermitter parameters are used in API layer and Sidekiq layer
    config.action_controller.action_on_unpermitted_parameters = ($infra['API_LAYER'] || ::Sidekiq.server?) ? :raise : :log

    config.action_controller.allow_forgery_protection = true

    log_path = Rails.root.join("log", "#{Rails.env}.log")
    raw_logger = ActiveSupport::Logger.new(log_path)
    # Capture the original formatter (SimpleFormatter)
    original_formatter = ActiveSupport::Logger::SimpleFormatter.new
    raw_logger.formatter = proc do |severity, time, progname, msg|
      truncated_msg = (String === msg) ? msg[0..MAX_LOG_CHARACHTER] : msg.inspect[0..MAX_LOG_CHARACHTER]
      original_formatter.call(severity, time, progname, truncated_msg)
    end
    config.logger = ActiveSupport::TaggedLogging.new(raw_logger)

    require 'openid/store/filesystem'
    require 'omniauth'
    Dir[Rails.root.join('lib/omni_auth/strategies/*')].each do |file|
      require file
    end

    require Rails.root.join('lib/auth/builder')
    require Rails.root.join('lib/integrations')

    config.middleware.use Auth::Builder do
      oauth_keys = Integrations::OauthHelper::get_oauth_keys
      oauth_keys.map { |oauth_provider, key_hash|
        next if ['quickbooks','slack','salesforce','office365','msteams','gmail','outlook','box','freshbooks','workflow_max'].include?(oauth_provider)
      if key_hash["options"].blank?
        provider oauth_provider, key_hash["consumer_token"], key_hash["consumer_secret"]
      elsif !key_hash["authentication_type"].blank?
        provider key_hash["authentication_type"], key_hash["consumer_token"], key_hash["consumer_secret"], { scope: key_hash["options"]["scope"], name: oauth_provider, prompt: key_hash["options"]["prompt"], provider_ignores_state: true }
      elsif key_hash["options"]["name"].blank?
        provider oauth_provider, key_hash["consumer_token"], key_hash["consumer_secret"], key_hash["options"]
      else
        provider key_hash["provider"], key_hash["consumer_token"], key_hash["consumer_secret"], { scope: key_hash["options"]["scope"], name: key_hash["options"]["name"] }
        if key_hash["options"]["name"] == "google_login" # Since google_calendar uses the same tokens as that of google_login and uses the provider as "google_oauth2"
          key_hash["options"].delete "name"
          provider oauth_provider, key_hash["consumer_token"], key_hash["consumer_secret"], key_hash["options"]
        end
      end
      }

      # OmniAuth.origin on failure callback; so get it via params
      # https://github.com/intridea/omniauth/issues/569
      on_failure do |env|
        message_key = env['omniauth.error.type']
        origin = env['omniauth.origin']
        new_path = "#{env['SCRIPT_NAME']}#{OmniAuth.config.path_prefix}/failure?message=#{message_key}"
        unless origin.blank?
          origin = origin.split('?').last
          new_path += "&origin=#{URI::DEFAULT_PARSER.escape(origin)}"
        end
        [302, {'Location' => new_path, 'Content-Type'=> 'text/html'}, []]
      end

      provider :open_id,  :store => OpenID::Store::Filesystem.new('./omnitmp')
      Auth::Authenticator.authenticators.values.each do |authenticator|
        authenticator.new.register_middleware(self)
      end
    end

    config.filter_parameters += [:password, :password_confirmation, :crypted_password, :password_salt, :creditcard, :card_number, :card_expiration, :api_token, :client_id, :secret_key, :private_key_identifier, :private_key]

    dirs = %w( hbs-templates javascripts polyfills images widget sound swf src)
    dirs.each do |dir|
        config.assets.paths += Dir["#{Rails.root}/public/#{dir}/"]
    end

    config.assets.digest = true
    config.assets.manifest = "#{Rails.root}/public/assets/manifest.json"

    config.assets.handle_expiration = true
    config.assets.expire_after= 2.months
      # Configure static asset server for tests with Cache-Control for performance
    config.public_file_server.enabled = true
    # Rails 5 form submit button will be disabled automatically when mandaroty fields missing and wont get enabled even after filling
    # Need to enable manually using JS
    # So disabling that behaviour, this can be disbaled at form submit button level using data: { disable_with: false } as well
    config.action_view.automatically_disable_submit_tag = false

    config.secret_key_base = $infra['secret_key_base']

    config.session_store :cookie_store, key: '_itildesk_session', httponly: true

    def load_console(...)
      ENV['IRBRC'] = Rails.root.join('.irbrc').to_s
      super(...)
    end
  end
end

require 'active_record/connection_adapters/abstract_mysql_adapter'
#Overridding datatype for primary key
ActiveRecord::ConnectionAdapters::AbstractMysqlAdapter::NATIVE_DATABASE_TYPES[:primary_key] = "BIGINT UNSIGNED NOT NULL auto_increment PRIMARY KEY"

GC::Profiler.enable if defined?(GC) && defined?(GC::Profiler) && GC::Profiler.respond_to?(:enable)
