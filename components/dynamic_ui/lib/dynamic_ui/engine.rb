# frozen_string_literal: true

module DynamicUi
  class Engine < ::Rails::Engine
    isolate_namespace DynamicUi
    # I18n.load_path += Dir[config.root.join('config', 'locales', '*.yml')]

    # need to set load paths in advance
    initializer 'DynamicUi Engine', before: :set_load_path do
      require "#{DynamicUi::Engine.root}/config/privileges.rb"
      Rails.application.attach_(self)
    end

    initializer :append_migrations do |app|
      app.config.paths['db/migrate'].concat(config.paths['db/migrate'].expanded) unless app.root.to_s.match(root.to_s + File::SEPARATOR)
    end
  end
end
