# frozen_string_literal: true

module ServiceCatalog
  class Engine < ::Rails::Engine
    isolate_namespace ServiceCatalog
    # I18n.load_path += Dir[config.root.join('config', 'locales', '*.yml')]

    # need to set load paths in advance
    initializer 'ServiceCatalog Engine', before: :set_load_path do
      require "#{ServiceCatalog::Engine.root}/config/privileges.rb"
      Rails.application.attach_(self)
    end
  end
end
