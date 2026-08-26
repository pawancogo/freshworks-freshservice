# frozen_string_literal: true
IntelligentAssignment::Engine.routes.draw do

  intelligent_assignment_routes = proc do
    resources :assignment_policies, controller: 'policies', path: 'assignment-policies', only: [:index, :create, :update, :show, :destroy] do
      member do
        put :toggle
      end

      collection do
        post :preview
        put :reorder_policies
        get :filter_component_source_data
      end
    end
  end

  private_routes_for(intelligent_assignment_routes, { scope: '/ws/:workspace_id' })
end
