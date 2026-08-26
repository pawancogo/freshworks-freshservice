# frozen_string_literal: true
class Integrations::ApplicationBlueprint < ApplicationBlueprint
  view :app_widget_data do
    fields :id, :name
  end
end
