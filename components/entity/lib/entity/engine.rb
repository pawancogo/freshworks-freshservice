# frozen_string_literal: true

module Entity
  class Engine < ::Rails::Engine
    isolate_namespace Entity

    initializer 'entity.engine', before: :set_load_path do
      require "#{Entity::Engine.root}/config/privileges.rb"
      Rails.application.attach_(self)
    end

    # Account has `has_many :entities, class_name: '::Entity::Entity'`. The first
    # touch can be signup (very early). Resolve the constant via autoload here so
    # `reflection.klass` never constantizes an unloaded `::Entity::Entity`, and so
    # development reload stays Zeitwerk-correct (avoid bare `require` of app/models).
    initializer 'entity.active_record_model' do
      Rails.application.config.to_prepare do
        ::Entity::Entity
      end
    end

    initializer :append_migrations do |app|
      app.config.paths['db/migrate'].concat(
        config.paths['db/migrate'].expanded
      ) unless app.root.to_s.match(root.to_s + File::SEPARATOR)
    end

    initializer 'entity.factories', after: 'factory_bot.set_factory_paths' do
      FactoryBot.definition_file_paths << File.expand_path('../../../spec/factories', __FILE__) if defined?(FactoryBot)
    end
  end
end
