# frozen_string_literal: true

InstanceManagement::Engine.routes.draw do

  instance_management_routes = proc do
    resources :cloned_instances, path: '/instance-management/cloned-instances', controller: :cloned_instance, only: [:index, :create, :show, :update, :destroy] do
      collection do
        put :'update-scheduled-instances', action: :update_scheduled_instances
      end
    end

    resources :internal_im_config, path: '/instance-management', controller: :internal_instance_config, only: [] do
      collection do
        post :'instance-config', action: :instance_config
        post :'instance-config-dependency', action: :instance_config_dependency
        post :'instance-config-bulk', action: :bulk_instance_config
        post :'instance-config-dependency-bulk', action: :bulk_instance_config_dependency
        post :'export-complete', action: :export_complete
      end
    end
  end

  instance_management_data_diff_routes = proc do
    resources :data_validator, path: '/instance-management/data-validator', controller: :data_validator, only: [] do
      collection do
        get :'data-diff', action: :data_diff
        get :'api-name-diff', action: :api_name_diff
        get :'configuration-diff', action: :configuration_diff
      end
    end
  end

  instance_management_esm_routes = proc do
    resources :config_sets, path: '/instance-management/config-sets', controller: :config_set,  only: [:index, :create, :show, :update, :destroy] do
      member do
        get :'config-items-meta', action: :config_items_meta
        get :'config-set-items',  action: :config_set_items
        post :'selective-sync', action: :selective_sync
      end

      collection do
        delete :'delete-multiple', action: :delete_multiple
        get :'sync-history', action: :sync_history
      end
    end

    resources :instance_configurations, path: '/instance-management/instance-configurations', controller: :instance_configuration, only: [:index] do
      collection do
        get :'configuration-types', action: :configuration_types
      end

      collection do
        delete :'delete-multiple', action: :delete_multiple
      end
    end
  end

  # instance_management_test_routes = proc do
  #   resources :instance_configurations, path: '/instance-management/instance-configurations', controller: :instance_configuration, only: [] do
  #     collection do
  #       get :'test-dependencies', action: :test_dependencies
  #     end
  #   end
  # end

  instance_management_private_routes = proc do
    resources :config_sets, path: '/instance-management/config-sets', controller: :config_set,  only: [] do
      member do
        put :'calculate-dependencies', action: :calculate_dependencies
        get :'missing-dependency-response', action: :missing_dependency_response
        get :'view-references', action: :view_references
        put :'calculate-action-status', action: :calculate_action_status
        get :'calculate-action-status-response', action: :calculate_action_status_response
      end
    end
  end

  # private_routes_for(instance_management_test_routes)

  private_routes_for(instance_management_private_routes, scope: '/ws/:workspace_id')

  public_routes_for(instance_management_routes)
  private_routes_for(instance_management_routes)

  private_routes_for(instance_management_esm_routes, scope: '/ws/:workspace_id')
  public_routes_for(instance_management_esm_routes, scope: '/ws/:workspace_id')

  private_routes_for(instance_management_data_diff_routes)
end
