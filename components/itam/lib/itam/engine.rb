# frozen_string_literal: true
module Itam
  class Engine < ::Rails::Engine
    isolate_namespace Itam

    # Add lib to autoload/eager load

    initializer 'Itam Engine', before: :set_load_path do
      require "#{Itam::Engine.root}/config/privileges.rb"
      Rails.application.attach_(self)
    end
  end
end
