# frozen_string_literal: true

module MultiLingual
  class Engine < ::Rails::Engine
    isolate_namespace MultiLingual
    # I18n.load_path += Dir[config.root.join('config', 'locales', '*.yml')]

    # need to set load paths in advance
    initializer 'MultiLingual Engine', before: :set_load_path do
      require "#{MultiLingual::Engine.root}/config/privileges.rb"
      Rails.application.attach_(self)
    end

    initializer :append_migrations do |app|
      app.config.paths['db/migrate'].concat(config.paths['db/migrate'].expanded)
    end

    # initializer 'multi_lingual.factories', after: 'factory_girl.set_factory_paths' do
    #   FactoryGirl.definition_file_paths << File.expand_path('../../../spec/factories', __FILE__) if defined?(FactoryGirl)
    # end
  end
end
