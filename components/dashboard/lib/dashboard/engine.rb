# frozen_string_literal: true

module Dashboard
  class Engine < ::Rails::Engine
    initializer 'Dashboard Engine', before: :set_load_path do
      require "#{Dashboard::Engine.root}/config/privileges.rb"
      Rails.application.attach_(self)
    end

    initializer :append_migrations do |app|
      app.config.paths['db/migrate'].concat(config.paths['db/migrate'].expanded) unless app.root.to_s.match(root.to_s + File::SEPARATOR)
    end
  end
end
