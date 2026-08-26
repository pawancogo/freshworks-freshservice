# frozen_string_literal: true

module Itil
  class Engine < ::Rails::Engine
    # I18n.load_path += Dir[config.root.join('config', 'locales', '*.yml')]

    # need to set load paths in advance
    initializer 'Itil Engine', before: :set_load_path do
      require "#{Itil::Engine.root}/config/privileges.rb"
      Rails.application.attach_(self)
    end

    initializer :append_migrations do |app|
      unless app.root.to_s.match(root.to_s + File::SEPARATOR)
        app.config.paths['db/migrate'].concat(config.paths['db/migrate'].expanded)
      end
    end
  end
end
