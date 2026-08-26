# frozen_string_literal: true
class Integrations::IntegratedResourceBlueprint < ApplicationBlueprint
  view :app_widget_data do
    fields :id, :remote_integratable_id, :local_integratable_id, :local_integratable_type, :installed_application_id
  end
end
