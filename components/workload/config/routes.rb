# frozen_string_literal: true

Workload::Engine.routes.draw do

  workload_routes = proc do
    resources :workload, controller: 'workload', only: [] do
      collection do
        get :allocations
        post 'event-callback'
        get :tickets
        get :changes
        get :problems
        get :releases
        get :tasks
        get 'entity-metrics'
        get 'project-tasks'
        post 'import-fr-planning-data'
        delete 'fr-planning-data'
      end
    end

    resources :users, path: 'workload/users', only: [] do
      member do
        get 'assignment-metrics'
      end
    end

    resources :settings, path: 'workload/settings', only: [] do
      collection do
        get :show
        put :update
      end
    end

    resources :work_schedules, path: 'work-schedules', only: [] do
      collection do
        get :index
        post :create
      end
      member do
        get :show
        put :update
        delete :destroy
        get :members
      end
    end
  end

  private_routes_for(workload_routes)

end
