# frozen_string_literal: true

module Sla
  class Engine < ::Rails::Engine
    # need to set load paths in advance
    initializer 'SLA Engine', before: :set_load_path do
      require "#{Sla::Engine.root}/config/privileges.rb"
      Rails.application.attach_(self)
    end
  end
end
