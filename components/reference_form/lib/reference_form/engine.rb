# frozen_string_literal: true

module ReferenceForm
  class Engine < ::Rails::Engine
    isolate_namespace ReferenceForm

    # need to set load paths in advance
    initializer 'ReferenceForm Engine', before: :set_load_path do
      require "#{ReferenceForm::Engine.root}/config/privileges.rb"
      Rails.application.attach_(self)
    end
  end
end
