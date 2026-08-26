# frozen_string_literal: true

module Journeys
  class Engine < ::Rails::Engine
    isolate_namespace Journeys

    initializer 'Journeys Engine', before: :set_load_path do
      require "#{Journeys::Engine.root}/config/privileges.rb"
      Rails.application.attach_(self)
    end
  end
end
