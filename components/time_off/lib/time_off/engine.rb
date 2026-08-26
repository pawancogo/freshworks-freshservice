# frozen_string_literal: true

module TimeOff
  class Engine < ::Rails::Engine
    isolate_namespace TimeOff
    # I18n.load_path += Dir[config.root.join('config', 'locales', '*.yml')]

    # need to set load paths in advance
    initializer 'TimeOff Engine', before: :set_load_path do
      require "#{TimeOff::Engine.root}/config/privileges.rb"
      Rails.application.attach_(self)
    end

    initializer :append_migrations do |app|
      app.config.paths['db/migrate'].concat(config.paths['db/migrate'].expanded)
    end

    # initializer 'time_off.factories', after: 'factory_bot.set_factory_paths' do
    #   FactoryBot.definition_file_paths << File.expand_path('../../../spec/factories', __FILE__) if defined?(FactoryBot)
    # end
  end
end
