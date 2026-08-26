# frozen_string_literal: true

module Pom
  class Engine < ::Rails::Engine

    # need to set load paths in advance
    initializer 'Pom Engine', before: :set_load_path do
      require "#{Pom::Engine.root}/config/privileges.rb"
      Rails.application.attach_(self)
    end
  end
end
