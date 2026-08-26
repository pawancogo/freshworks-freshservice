# frozen_string_literal: true

Workato::Engine.routes.draw do

  workato_routes = proc do
    resource :tenant, only:[:create, :show] do
      collection do
        get :jwt_token, path: 'jwt-token'
        get :api_endpoints, path: 'api-endpoints'
        put :configure_api_endpoints, path: 'configure-api-endpoints'
        get :task_usage, path: 'task-usage'
        get :fetch_tenant_alert_config, path: 'alerts'
        put :configure_tenant_alerts, path: 'alerts'
      end
      member do
        resources :connections, only: [:index, :update]
        resources :recipes, only: [:index, :create] do
          member do
            put :start
            put :stop
            post :clone
          end
        end
      end
    end
  end

  internal_channel_workato_routes = proc do
    resources :tenant, controller: '/workato/channel/tenants', path: '/channel/internal/workato/tenants', only: [:create]
  end

  workato_callback_routes = proc do
    resources :workato_callback, only: [], controller: '/workato/callback' do
      collection do
        post :send_alerts, path: 'send-alerts'
      end
    end
  end

  private_routes_for(workato_routes, {
    scope: '/workato'
  })

  internal_private_routes_for(internal_channel_workato_routes)

  private_routes_for(workato_callback_routes)
end
