# frozen_string_literal: true

module UserFeedback
  class Engine < ::Rails::Engine
    isolate_namespace UserFeedback
    # I18n.load_path += Dir[config.root.join('config', 'locales', '*.yml')]

    # need to set load paths in advance
    initializer 'Feedback Engine', before: :set_load_path do
      require "#{UserFeedback::Engine.root}/config/privileges.rb"
      Rails.application.attach_(self)
    end

    initializer :append_migrations do |app|
      app.config.paths['db/migrate'].concat(config.paths['db/migrate'].expanded) unless app.root.to_s.match(root.to_s + File::SEPARATOR)
    end
  end
end
