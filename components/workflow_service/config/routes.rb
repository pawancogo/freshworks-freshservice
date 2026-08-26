# frozen_string_literal: true

WorkflowService::Engine.routes.draw do
  scope 'ws/:workspace_id/admin', as: 'workspaces' do
    resources :alert_automators, controller: :alert_automator, only: [:show, :edit]
    resources :itam_automators, controller: :itam_automator, only: [:show, :edit]
  end

  workflow_api_routes = proc do
    scope 'automation/ws/:workspace_id/module/:module_id', as: :workspace_with_module do
      resources :workflows, controller: :api_automator, only: [:index, :update] do
        member do
          post :clone
          put :restore
          delete 'delete-forever'
        end
      end
    end

    scope 'automation/ws/:workspace_id', as: :workspaces do
      resources :workflows, controller: :api_automator, only: :none do
        collection do
          get :filtered_index
          get '/', to: 'api_automator#trash_index'
          put 'bulk-delete-forever'
          put 'bulk-restore'
          delete 'empty-trash'
        end
      end
    end

    scope 'automation', as: :settings do
      resources :workflows, controller: :api_automator, only: :none do
        collection do
          get :settings
          put 'update-settings'
        end
      end
    end

    scope 'automation/ws/:workspace_id/module/:module_id', as: :workspace_with_module do
      resources :subflows, controller: :api_automator, only: :none do
        member do
          get 'referenced-workflows'
        end
      end
    end
  end

  private_routes_for(workflow_api_routes)
end
