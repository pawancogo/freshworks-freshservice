# frozen_string_literal: true
module IntegratedResourceConcern
  extend ActiveSupport::Concern

  def create_integrated_resources(installed_app, current_account, model_object, class_name)
    integration_data = {
        integrated_resource: {
        installed_application_id: installed_app.id,
        account: current_account,
        local_integratable_id: model_object.id,
        local_integratable_type: class_name
        },
      'application_id' => installed_app.application.id
    }
    Integrations::IntegratedResource.createResource(integration_data)
  end
end
