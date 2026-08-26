# frozen_string_literal: true

module Support
  class Engine < ::Rails::Engine
    # isolate_namespace Support
    # I18n.load_path += Dir[config.root.join('config', 'locales', '*.yml')]

    # need to set load paths in advance
    initializer 'Support Engine', before: :set_load_path do
      Rails.application.attach_(self)
    end

    initializer :append_migrations do |app|
      app.config.paths['db/migrate'].concat(config.paths['db/migrate'].expanded) unless app.root.to_s.match(root.to_s + File::SEPARATOR)
    end

    # initializer 'support.factories', after: 'factory_bot.set_factory_paths' do
    #   FactoryBot.definition_file_paths << File.expand_path('../../../spec/factories', __FILE__) if defined?(FactoryBot)
    # end
  end
end
