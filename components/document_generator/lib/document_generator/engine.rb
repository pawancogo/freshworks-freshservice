# frozen_string_literal: true

module DocumentGenerator
  class Engine < ::Rails::Engine
    isolate_namespace DocumentGenerator
    # I18n.load_path += Dir[config.root.join('config', 'locales', '*.yml')]

    # need to set load paths in advance
    initializer 'DocumentGenerator Engine', before: :set_load_path do
      require "#{DocumentGenerator::Engine.root}/config/privileges.rb"
      Rails.application.attach_(self)
    end

    initializer :append_migrations do |app|
      app.config.paths['db/migrate'].concat(config.paths['db/migrate'].expanded) unless app.root.to_s.match(root.to_s + File::SEPARATOR)
    end

    # initializer 'document_generator.factories', after: 'factory_bot.set_factory_paths' do
    #   FactoryBot.definition_file_paths << File.expand_path('../../../spec/factories', __FILE__) if defined?(FactoryBot)
    # end
  end
end
