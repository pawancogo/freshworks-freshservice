# frozen_string_literal: true

Dashboard::Engine.routes.draw do

  dashboard_routes = proc do
    namespace :dashboard, path: 'dashboards' do
      resources controller: 'board',
                only: [:index, :create, :show, :destroy] do
        collection do
          put '/default', action: :update
          get '/default', action: :show
          post '/default/clone', action: :clone
          get '/default/widgets_data', action: :widgets_data
          get '/default/widget_data_preview', action: :widget_data_preview
          get '/default/fetch_filter_data', action: :fetch_filter_data
          get '/default/fetch_task_parent_module_data', action: :fetch_task_parent_module_data
        end

        member do
          put :update
          post :clone
          get :widgets_data
          get :widget_data_preview
          get :fetch_filter_data
          get :fetch_task_parent_module_data
          get :more_info
        end
      end
    end
  end

  private_routes_for(dashboard_routes, {
  })
end
