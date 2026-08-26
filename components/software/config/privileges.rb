# frozen_string_literal: true

Authority::Authorization::PrivilegeList.build do
  # ************** ACCOUNT **************************
  manage_configuration_settings do
    resource :"software/application_field"
  end

  manage_cost do
    resource :"software/application_spend", only: [:index, :show, :create, :update, :destroy], owned_by: {scoper: :cmdb_applications, param_name: :application_id, only_esm: true}
  end

  admin_tasks do
    resource :"software/application", only: [:check_saas_feature] # TODO: Should be removed after referring the existing usage by Orchestrator service to features/filter
    resource :"software/saas_management", only: [:add_trial_addon]
    resource :"software/saas_discovery", only: [:index, :sync_now]
  end

  # ************** software **************************
  view_ci do
    resource :"software/application", only: [:index, :saas_app_stats]
    resource :"software/application", only: [:show, :installations, :summary], owned_by: {scoper: :cmdb_applications, only_esm: true}
    resource :"software/application_installation", only: [:applications]
    resource :"software/application_user", only: [:applications]
    resource :"software/application_user", only: [:index, :show], owned_by: {scoper: :cmdb_applications, param_name: :application_id, only_esm: true}
    resource :"software/application_insight", only: [:index]
    resource :"software/application_spend", only: [:index, :show], owned_by: {scoper: :cmdb_applications, param_name: :application_id, only_esm: true}
    resource :"software/application_category", only: [:suggest]
    resource :"software/software", only: [:index]
    resource :"software/application_field", only: [:index]
    resource :software_export
    resource :"software/saas_discovery", only: [:overview]
    resource :"software/application_sync_status", only: [:index, :show]
  end

  manage_ci do
    resource :"software/application", only: [:create, :move_discovered_apps_to_in_review]
    resource :"software/application", only: [:update, :move_workspace], owned_by: {scoper: :cmdb_applications, only_esm: true}
    resource :"software/application_installation", only: [:create, :destroy], owned_by: {scoper: :cmdb_applications, param_name: :application_id, only_esm: true}
    resource :"software/application_user", only: [:create, :update, :destroy], owned_by: {scoper: :cmdb_applications, param_name: :application_id, only_esm: true}
    resource :"software/application_insight", only: [:update]
    resource :"software/saas_action", only: [:create_service_item, :fields, :status]
    resource :"software/saas_action", only: [:trigger_action], owned_by: {scoper: :cmdb_applications, param_name: :application_id, only_esm: true}
  end

  delete_ci do
    resource :"software/application", only: [:bulk_destroy]
    resource :"software/application", only: [:destroy], owned_by: {scoper: :cmdb_applications, only_esm: true}
  end

  view_contracts do
    resource :"software/application", only: [:licenses], owned_by: {scoper: :cmdb_applications, only_esm: true}
  end

  manage_contracts do
    resource :"software/application", only: [:index]
  end

  create_and_edit_purchase_orders do
    resource :"software/application", only: [:index, :show]
  end
end
