# frozen_string_literal: true

module XlaScore
  class Engine < ::Rails::Engine
    isolate_namespace XlaScore

    initializer 'XlaScore Engine', before: :set_load_path do
      require "#{XlaScore::Engine.root}/config/privileges.rb"
      Rails.application.attach_(self)
    end
  end
end
