# frozen_string_literal: true
Helpkit::Application.routes.draw do
  # APP routes
  sla_common_routes = proc do
    resources :sla_policies, controller: 'helpdesk/sla_policies', except: :show do
      collection do
        put :reorder
        get :filter_component_source_data
      end
      member do
        patch :activate
        get :clone
      end
    end
  end

  ola_common_routes = proc do
    resources :ola_policies, controller: 'helpdesk/ola_policies', only: [:new, :edit]
  end

  scope :helpdesk do
    sla_common_routes.call()
    ola_common_routes.call()
  end

  new_admin_namespace_common_routes = proc do
    scope :admin do
      sla_common_routes.call()
      ola_common_routes.call()
    end
  end

  module_sla_admin_routes = proc do
    [:change, :problem].each do |mod| # replace it with sla_policy/constants once ticket is moved to common controller.
      scope :admin do
        resources :"#{mod}_sla_policies", controller: 'sla/admin/sla_policies', only: [:new, :edit], defaults: { mod: mod } do
          collection do
            put :enable_feature
          end
        end
      end
    end
  end
  module_sla_admin_routes.call

  esm_routes_for(new_admin_namespace_common_routes)
  esm_routes_for(module_sla_admin_routes)
end

Sla::Engine.routes.draw do
  # API v2 routes
  sla_api_route = proc do
    [:change, :problem].each do |mod|
      resources :"#{mod}_sla_policies", controller: 'sla/api/sla_policies', only: [:index, :create, :update, :show, :destroy], defaults: { parent_entity: mod } do
        collection do
          put :reorder
          get :filter_component_source_data
        end
      end
    end
  end

  private_routes_for(sla_api_route)
  constraints Workspace::Path::WebPath.new do
    private_routes_for(sla_api_route, { scope: '/ws/:workspace_id' })
  end

  api_routes = proc do
    resources :sla_policies, controller: 'api_sla_policies', only: [:index]
  end

  ola_policies_private_routes = proc do
    resources :ola_policies, controller: :api_ola_policies, path: 'ola-policies', only: [:index, :show, :create, :update, :destroy] do
      collection do
        get :load_meta_data_for_ola, path: 'meta-data'
        get :filter_component_source_data, path: 'fields'
        put :reorder
      end
    end
  end

  esm_common_public_routes = proc do
    constraints Workspace::Path::WebPath.new do
      scope 'ws/:workspace_id', as: 'workspaces' do
        resources :sla_policies, controller: 'api_sla_policies', only: [:index]
        ola_policies_private_routes.call()
      end
    end
  end

  public_routes_for(api_routes)
  private_routes_for(api_routes)
  private_routes_for(ola_policies_private_routes)
  public_routes_for(esm_common_public_routes)
end
