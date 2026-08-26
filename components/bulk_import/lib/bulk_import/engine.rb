# frozen_string_literal: true

module BulkImport
  class Engine < ::Rails::Engine
    isolate_namespace BulkImport

    # need to set load paths in advance
    initializer 'BulkImport Engine', before: :set_load_path do
      require "#{BulkImport::Engine.root}/config/privileges.rb"
      Rails.application.attach_(self)
    end

    initializer :append_migrations do |app|
      app.config.paths['db/migrate'].concat(config.paths['db/migrate'].expanded) unless app.root.to_s.match(root.to_s + File::SEPARATOR)
    end
  end
end
