# frozen_string_literal: true

module Ams
  class Engine < ::Rails::Engine
    isolate_namespace Ams

    # I18n.load_path += Dir[config.root.join('config', 'locales', '*.yml')]

    initializer 'Ams Engine', before: :set_load_path do
      require "#{Ams::Engine.root}/config/privileges.rb"
      Rails.application.attach_(self)
    end
  end
end