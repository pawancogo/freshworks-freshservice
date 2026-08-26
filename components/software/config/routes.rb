# frozen_string_literal: true

Software::Engine.routes.draw do

  software_private_only_routes = proc do
    resources :applications, controller: 'software/applications', only: [] do
      collection do
        get :'saas-app-stats', action: :saas_app_stats
      end
    end
    resources :application_sync_statuses, path: 'application-sync-statuses', controller: 'software/application_sync_statuses', only: [:index, :show]
  end

  software_routes = proc do
    resources :applications, controller: 'software/applications', only: [:index, :show, :create, :update, :destroy] do
      member do
        get :installations
        get :licenses
        get :summary
        put :move_workspace
      end
      collection do
        get :check_saas_feature
      end
      resources :installations, controller: 'software/application_installations', only: [:create]
      resources :spends, controller: 'software/application_spends', only: [:index, :create, :destroy, :update, :show]
      resources :users, controller: 'software/application_users', only: [:index, :show, :create]
    end

    resources :application_categories, controller: 'software/application_categories', only: [] do
      collection do
        get :suggest
      end
    end

    resources :application_insights, controller: 'software/application_insights', only: [:index, :update]

    get '/assets/:asset_id/applications' => 'software/application_installations#applications'
    get '/users/:user_id/applications' => 'software/application_users#applications'
    put '/applications/:application_id/users' => 'software/application_users#update'
    delete '/applications/:application_id/users' => 'software/application_users#destroy'
    delete '/applications/:application_id/installations' => 'software/application_installations#destroy'
    delete '/applications' => 'software/applications#bulk_destroy'
  end

  scope '/api', defaults: { version: 'v2', format: 'json' }, constraints: { format: /(json|$^)/ } do
    scope '/v2', &software_routes # "/api/v2/.."
    scope '/_', defaults: { version: 'private', format: 'json' }, constraints: { format: /(json|$^)/ } , &software_private_only_routes # "/api/_/.."
    scope '/_', defaults: { version: 'private', format: 'json' }, constraints: { format: /(json|$^)/ } , &software_routes # "/api/_/.."
    constraints ApiConstraints.new(version: 2), &software_routes # "/api/.." with Accept Header
    scope '', &software_routes
  end

  ember_routes = proc do
    resources :softwares, controller: 'software/softwares', only: [:index]
    resources :saas_actions, controller: 'software/saas_actions', except: [:new, :create, :show, :edit, :update, :index, :destroy] do
      collection do
        get :status
        post :create_service_item
        post :trigger_action
      end
    end
    get '/saas_action_fields' => 'software/saas_actions#fields'
    post '/applications/move-discovered-apps-to-in-review', controller: 'software/applications', action: 'move_discovered_apps_to_in_review'
  end

  # common channel namespace for routing internal channel APIs to /api/_/channel/
  channel_routes = proc do
    post 'channel/applications/:application_id/users' => 'software/channel/application_users#create'
    post 'channel/applications/find_or_create' => 'software/channel/applications#find_or_create'
    delete 'channel/applications/:application_id/users' => 'software/channel/application_users#destroy'
    delete 'channel/applications/config/:config_id' => 'software/channel/applications#bulk_destroy_by_config_id'
  end

  export_routes = proc do
    post '/software/export' => 'software_export#export'
  end

  application_field_routes = proc do
    resources :application_fields, controller: 'software/application_fields', only: :index do
      collection do
        put :update
      end
    end
  end

  saas_management_routes = proc do
    resources :saas_management, controller: 'software/saas_management', only: [] do
      collection do
        post :add_trial_addon
      end
    end
  end

  saas_discovery_routes = proc do
    resources :saas_discovery, path: 'saas-discovery', controller: 'software/saas_discovery', only: [:index] do
      collection do
        post :'sync-now', action: :sync_now
        get :overview
      end
    end
  end

  device42_channel_routes = proc do
    resources :applications, controller: 'software/channel/device42/applications', only: [:index, :create, :update] do
      member do
        get :installations
      end
      resources :installations, controller: 'software/channel/device42/application_installations', only: [:create, :update]
    end
    delete '/applications/:application_id/installations', controller: 'software/channel/device42/application_installations', action: 'destroy'
    post '/applications/:application_id/upsert-installations', controller: 'software/channel/device42/application_installations', action: 'upsert_installations'
  end

  private_routes_for(ember_routes)
  private_routes_for(channel_routes)
  private_routes_for(export_routes)
  public_routes_for(application_field_routes)
  private_routes_for(application_field_routes)
  private_routes_for(saas_management_routes)
  private_routes_for(saas_discovery_routes)
  internal_private_routes_for(device42_channel_routes, { namespace: 'channel/device42', version: 'channel' })
end
