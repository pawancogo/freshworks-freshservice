# frozen_string_literal: true

Itil::Engine.routes.draw do

  it_task_routes = proc do
    resources :tasks, controller: 'itil/it_tasks', only: [] do
      collection do
        post 'filtered-index'
      end
    end
  end

  private_routes_for(it_task_routes)
end

Helpkit::Application.routes.draw do

  # For mobile apps backward compatibility
  match '/tasks/filter/:filter_name' => 'itil/it_tasks#filter', via: [:get, :post]
  get '/itil/it_tasks/group_agents/(:id)' => 'itil/it_tasks#group_agents'

  namespace :itil do
    resources :it_tasks do
      collection do
        get :view_my_tasks
        post :get_task_agent
      end
      member do
        put :mark_as_completed
        get :my_task_completed
        get :complete_dialog_task
        get :edit_my_task
        get :edit_task
      end
    end

    resources :time_sheets do
      member do
        put :toggle_timer
      end
    end

    resources :link_modules do
      collection do
        get :search_incident
        get :search_change
        get :search_problem
        get :search_release
        get :search_project
        get :search_solution
        get :link_solution
      end
    end

    post '/:mod/update_analysis/:id' => 'planning#update_analysis', as: :update_analysis, constraints: { mod: /changes|problems|releases/ }
    post '/:mod/delete_analysis/:id' => 'planning#delete_analysis', as: :delete_analysis, constraints: { mod: /changes|problems|releases/ }
    get '/:mod/edit_analysis/:id' => 'planning#edit_analysis', as: :edit_analysis, constraints: { mod: /changes|problems|releases/ }
    get '/:mod/delete_attachment/:id' => 'planning#delete_attachment', as: :delete_attachment, constraints: { mod: /changes|problems|releases/ }
  end

end
