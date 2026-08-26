Helpkit::Application.routes.draw do
  get '/projects/filter/:filter_name' => 'projects#index'
  get '/projects/:id/tasks/filter/:filter_name' => 'projects#task_filters'

  get '/projects/new_project/:type/:id' => 'projects#new_project', as: :link_new_project, constraints: { type: /ticket|change/ }

  resources :projects, except: :new do
    member do
      get :view_tab
      get :get_project
      post :clone_project
      post :attach_file
      delete :remove_file
      post :attach_ci
      post :add_members
      delete :remove_member
      put :restore
      delete :delete_forever      
      get :list_incidents
      put :link_incident
      put :unlink_incident
      get :list_changes
      put :link_change
      put :unlink_change
      get :export_time_entries
      get :get_timeline_tasks
      get :get_project_card_info
    end
    collection do
      get :load_project_timeline
      put :remove_data
      get :get_projects
      post :timeline_feedback
    end
    resources :time_sheets, controller: "project/time_sheets", only: [:create, :update, :destroy] do
      member do
        get :toggle_timer
      end
    end
  end
end
