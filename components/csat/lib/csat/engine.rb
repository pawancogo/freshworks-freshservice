# frozen_string_literal: true

module Csat
  class Engine < ::Rails::Engine
    isolate_namespace Csat

    initializer 'Survey Serv Engine', before: :set_load_path do
      require "#{Csat::Engine.root}/config/privileges.rb"
      Rails.application.attach_(self)
    end
  end
end
