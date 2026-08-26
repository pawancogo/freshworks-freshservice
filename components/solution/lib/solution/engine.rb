# frozen_string_literal: true

module Solution
  class Engine < ::Rails::Engine
    # isolate_namespace Solution

    # I18n.load_path += Dir[config.root.join('config', 'locales', '*.yml')]

    # need to set load paths in advance
    initializer 'Solution Engine', before: :set_load_path do
      require "#{Solution::Engine.root}/config/privileges.rb"
      Rails.application.attach_(self)
    end
  end
end
