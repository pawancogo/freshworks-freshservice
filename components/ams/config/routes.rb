# frozen_string_literal: true

Ams::Engine.routes.draw do

  ams_common_routes = proc do
    resources :sources, controller: 'sources', only: [:index, :show]
    resources :integrations, controller: 'integrations', only: [:create, :index, :update, :show, :destroy] do
      collection do
        get :autocomplete
        get :'validate-regex', action: :regex_validate
      end
    end
    resources :alert_rules, controller: 'alert_rules', only: [:create, :update, :show, :index, :destroy] do
      collection do
        put :reorder
      end
    end

    resources :alert_intelligence, controller: 'alert_intelligence', path: 'alert-intelligence', only: [:index] do
      collection  do
        put :toggle
        get :insights
      end
    end

    resources :alert_automation_settings, controller: 'automation_settings', path: 'alert-automation-settings', only: [:index] do
      collection  do
        put :toggle
      end
    end

    namespace :assets, path: :services do
      resources :service_integrations, path: :integrations, only: %i[create update show index destroy]
    end
  end

  ams_routes = proc do
    # todo: scope it dynamically based on feature check
    scope '/ams' do
      constraints Workspace::Path::WebPath.new do
        scope 'ws/:workspace_id', as: 'workspaces' do
          ams_common_routes.call
        end
      end

      ams_common_routes.call

      resources :integrations, only: [] do
        resources :asset_mappings, controller: 'integration_asset_mappings', path: 'asset-mappings', only: %i[index]
      end

      resources :alerts, controller: 'alerts', only: [:show, :index, :update, :destroy] do
        collection do
          post :ticket
          put :bulk_update
          delete '', action: :bulk_destroy
        end
        member do
          get :logs
          get :activities
          put :attach
          put :detach
          put :unarchive
        end
        resources :notes, controller: 'alert_notes', only: [:create, :index, :update, :destroy]
      end

      scope '/search/filter' do
        get :alerts, controller: 'alerts', action: 'index'
      end
      scope '/search/suggest', controller: 'alerts' do
        get :tags
        get :resource, action: 'alert_resource'
      end
    end

    scope '/alert-management' do
      resources :alerts, only: [] do
        collection do
          post :ticket
        end
      end
      resources :tickets, only: [:index, :create] do
        collection do
          get :search
        end
        member do
          get :alerts
        end
      end
      resources :integrations, only: [] do
        collection do
          get :index, action: :search
        end
      end
      resources :workspaces, controller: 'workspaces', only: [:create]
      resources :accounts, controller: 'accounts', only: [:create]
      resources :services, only: %i[index] do
        member do
          get :integrations
          get :alerts
        end
      end
      scope '/alert-filters' do
        put :set_view_preference, controller: 'alert_views', action: :update_preference
      end
    end

    constraints Workspace::Path::WebPath.new do
      scope 'ws/:workspace_id', as: 'workspaces' do
        scope '/alert-management' do
          resources :workspaces, controller: 'workspaces', only: [:create]
          resources :accounts, controller: 'accounts', only: [:create]
        end
      end
    end
  end

  # public_routes_for(ams_routes, {
  #   scope: '/ams'
  # })

  # need to check for root level namespacing
  private_routes_for(ams_routes)

  channel_routes = proc do
    resources :asset_candidates, path: 'asset-candidates', controller: 'channel/asset_candidates', only: [:create] do
      collection do
        delete :destroy
      end
    end
    resources :alerts, controller: 'channel/alert_asset_mappings', only: [] do
      collection do
        post 'link-impacted-services', action: :associate_impacted_services
      end
    end
    resources :tickets, controller: 'channel/tickets', only: [:create, :update, :show] do
      member do
        get 'associated-services', to: 'channel/associated_services#index', defaults: { type: 'helpdesk_tickets' }
      end
    end
    resources :services, controller: 'channel/services', only: %i[index]
    resources :changes, controller: 'channel/itil_changes', only: [:index] do
      collection do
        get 'open-changes', action: :open_changes
      end
      member do
        get 'associated-services', to: 'channel/associated_services#index', defaults: { type: 'itil_changes' }
      end
    end
    resources :maintenance_windows, path: 'maintenance-windows', only: [] do
      member do
        get 'associated-services', to: 'channel/maintenance_window_associated_services#index'
      end
    end
    resources :configs, controller: 'channel/configs', only: [:create]
  end

  internal_private_routes_for(channel_routes, namespace: 'channel/alert-management')
end
