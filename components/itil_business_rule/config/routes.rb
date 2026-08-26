# frozen_string_literal: true

ItilBusinessRule::Engine.routes.draw do

  business_rule_routes = proc do
    scope ':module_type' do
      resources :configs, only: [:index, :create, :show, :update, :destroy] do
        member do
          post :update_state
        end
        collection do
          get :filter_component_source_data
          get :"executor-configs", action: 'executor_configs'
          put :reorder
        end
      end
    end
  end

  esm_private_common_routes = proc do
    constraints Workspace::Path::WebPath.new do
      scope 'ws/:workspace_id', as: 'workspaces', &business_rule_routes
    end
  end

  private_routes_for(business_rule_routes, { scope: 'itil-business-rule/' })
  private_routes_for(esm_private_common_routes, { scope: 'itil-business-rule/' })
end
