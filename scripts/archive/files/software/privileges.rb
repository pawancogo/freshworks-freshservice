# frozen_string_literal: true

Authority::Authorization::PrivilegeList.build do
  # ************** ACCOUNT **************************
  manage_configuration_settings do
    resource :"software/application_field"
  end

  manage_cost do
    resource :"software/application_spend", only: [:index, :show, :create, :update, :destroy]
  end

  admin_tasks do
    resource :"software/application", only: [:check_saas_feature] # TODO: Should be removed after referring the existing usage by Orchestrator service to features/filter
    resource :"software/saas_management", only: [:add_trial_addon]
  end

  # ************** software **************************
  view_ci do
    resource :"software/application", only: [:index, :show, :summary]
    resource :"software/application_installation", only: [:applications]
    resource :"software/application_user", only: [:index, :show, :applications]
    resource :"software/application_insight", only: [:index]
    resource :"software/application_spend", only: [:index, :show]
    resource :"software/application_category", only: [:suggest]
    resource :"software/software", only: [:index]
    resource :"software/application_field", only: [:index]
    resource :software_export
  end

  manage_ci do
    resource :"software/application", only: [:installations, :licenses, :update, :create, :move_discovered_apps_to_in_review]
    resource :"software/application_installation", only: [:create, :destroy]
    resource :"software/application_user", only: [:create, :update, :destroy]
    resource :"software/application_insight", only: [:update]
    resource :"software/saas_action", only: [:create_service_item, :fields, :trigger_action, :status]
    resource :sample_data_loader, only: [:load_sample_data]
  end

  delete_ci do
    resource :"software/application", only: [:destroy, :bulk_destroy]
  end

  manage_contracts do
    resource :"software/application", only: [:index]
  end

  create_and_edit_purchase_orders do
    resource :"software/application", only: [:index, :show]
    resource :sample_data_loader, only: [:load_sample_data]
  end
end
