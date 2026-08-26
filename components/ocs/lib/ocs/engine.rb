# frozen_string_literal: true

module Ocs
  class Engine < ::Rails::Engine
    isolate_namespace Ocs
    # I18n.load_path += Dir[config.root.join('config', 'locales', '*.yml')]

    # need to set load paths in advance
    initializer 'Ocs Engine', before: :set_load_path do
      require "#{Ocs::Engine.root}/config/privileges.rb"
      Rails.application.attach_(self)
    end

    initializer :append_migrations do |app|
      unless app.root.to_s.match(root.to_s + File::SEPARATOR)
        app.config.paths['db/migrate'].concat(config.paths['db/migrate'].expanded)
      end
    end

    # check this in upgrades
    initializer :ocs_setup, after: :load_config_initializers do
      require 'http_proxy/constants'

      ocs_config = YAML.load_file(Engine.root.join('config', 'fs_oncall.yml'))[Rails.env]
      Oncall::Config.configure do |oncall_config|
        oncall_config.url = ocs_config['fs_oncall_url']
        oncall_config.port = ocs_config['port']
        oncall_config.token = ocs_config['api_token']
        oncall_config.open_connection_timeout = HttpProxy::Constants.get_config[:open_timeout]
        oncall_config.timeout = HttpProxy::Constants.get_config[:read_timeout]
        oncall_config.product_name = ocs_config['app_name']
      end
    end

    # initializer 'ocs.factories', after: 'factory_bot.set_factory_paths' do
    #   FactoryBot.definition_file_paths << File.expand_path('../../../spec/factories', __FILE__) if defined?(FactoryBot)
    # end
  end
end
