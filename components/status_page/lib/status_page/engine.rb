# frozen_string_literal: true

module StatusPage
  class Engine < ::Rails::Engine
    isolate_namespace StatusPage

    # I18n.load_path += Dir[config.root.join('config', 'locales', '*.yml')]

    initializer 'Status Page Engine', before: :set_load_path do
      require "#{StatusPage::Engine.root}/config/privileges.rb"
      Rails.application.attach_(self)
    end
  end
end
