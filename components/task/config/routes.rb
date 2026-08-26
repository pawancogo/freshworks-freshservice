# frozen_string_literal: true

Task::Engine.routes.draw do

  it_task_private_routes = proc do
    resources :tasks, controller: 'itil/it_tasks', only: [] do
      collection do
        post 'filtered-index'
      end
    end

    resources :problem_task_fields, controller: 'itil/problem_task_fields', only: [] do
      collection do
        put :update
      end
    end

    resources :change_task_fields, controller: 'itil/change_task_fields', only: [] do
      collection do
        put :update
      end
    end

    resources :release_task_fields, controller: 'itil/release_task_fields', only: [] do
      collection do
        put :update
      end
    end

    resources :ticket_task_fields, controller: 'itil/ticket_task_fields', only: [] do
      collection do
        put :update
      end
    end

    resources :tasks, only: [] do
      collection do
        post :headers, to: 'task/personalised_column_views#save'
        get :headers, to: 'task/personalised_column_views#show'
      end
    end

    resources :tasks, controller: 'task/task_lists', only: [:index] do
      collection do
        put :set_view_preference
        patch :quick_action
        get '/freshrelease_project_task/:id', action: :show_project_task
      end
    end

    resources :tasks, controller: 'task/task_bulk_actions', only: [] do
      collection do
        put :update_multiple
        delete :delete_multiple
      end
    end

    resources :task_filters, controller: 'task/task_filters', only: [:create, :show, :index, :destroy] do
      member do
        put :update
        put :star
        put :unstar
      end
    end

    namespace :ticket, path: '' do
      resources :tickets, only: [] do
        resources :tasks, only: [], type: 'helpdesk_tickets' do
          collection do
            put 'update-dependency'
            put 'update', to: 'tasks#update_tasks'
          end
        end
      end
    end

    namespace :problem, path: '' do
      resources :problems, only: [] do
        resources :"tasks", controller: 'problem_tasks', only: [], type: 'itil_problems' do
          collection do
            put 'update-dependency'
            put 'update', to: 'problem_tasks#update_tasks'
          end
        end
      end
    end

    namespace :change, path: '' do
      resources :changes, only: [] do
        resources :"tasks", controller: 'change_tasks', only: [], type: 'itil_changes' do
          collection do
            put 'update-dependency'
            put 'update', to: 'change_tasks#update_tasks'
          end
        end
      end
    end

    namespace :release, path: '' do
      resources :releases, only: [] do
        resources :tasks, controller: 'release_tasks', only: [], type: 'itil_releases' do
          collection do
            put 'update-dependency'
            put 'update', to: 'release_tasks#update_tasks'
          end
        end
      end
    end
  end

  task_v2_routes = proc do
    namespace :ticket, path: '' do
      resources :tickets, only: [] do
        resources :tasks, only: [:index, :show, :create, :update, :destroy], type: 'helpdesk_tickets'
        end
    end
    namespace :problem, path: '' do
      resources :problems, only: [] do
        resources :"tasks", controller: 'problem_tasks', only: [:index, :show, :create, :update, :destroy], type: 'itil_problems'
      end
    end
    namespace :change, path: '' do
      resources :changes, only: [] do
        resources :tasks, controller: 'change_tasks', only: [:create, :index, :show, :update, :destroy], type: 'itil_changes'
      end
    end
    namespace :release, path: '' do
      resources :releases, only: [] do
        resources :tasks, controller: 'release_tasks', only: [:index, :show, :create, :update, :destroy], type: 'itil_releases'
      end
    end
    namespace :journey, path: 'employee_journeys' do
      resources :tasks, only: [:show, :update, :index], defaults: { format: :json } do
        member do
          get :form
        end
      end
    end
  end

  it_task_public_routes = proc do
    resources :ticket_task_fields, controller: 'itil/ticket_task_fields', only: :index
    resources :problem_task_fields, controller: 'itil/problem_task_fields', only: :index
    resources :change_task_fields, controller: 'itil/change_task_fields', only: :index
    resources :release_task_fields, controller: 'itil/release_task_fields', only: :index
  end
  internal_channel_routes = proc do
    namespace :journey, path: 'employee_journeys' do
      resources :tasks, controller: '/channel/journey/tasks', only: [:index, :show, :create, :update], defaults: { format: :json }
    end
  end
  namespace :support do
    namespace :guests do
      resources :locations, only: [], defaults: { format: :json } do
        collection do
          get :hierarchy
        end
      end
      resources :catalog_items, only: [:show], defaults: { format: :json } do
        collection do
          get :business_rules
        end
      end
      resources :users, only: [], defaults: { format: :json } do
        collection do
          post :evaluate_br_conditions
        end
      end
      resources :attachments, only: [:create, :destroy], defaults: { format: :json }
      resources :lookups, only: [], defaults: { format: :json } do
        collection do
          get :choices
        end
      end
      namespace :journey, path: 'employee_journeys' do
        get 'tasks/:task_id/catalog_items/:id', to: 'task_catalog_items#show',
                                                constraints: { task_id: /[0-9]+/, id: /[0-9]+/ },
                                                defaults: { format: :json }
        resources :tasks, only: [:show, :update, :index], defaults: { format: :json } do
          member do
            get :form
          end
        end
      end
    end
  end
  private_routes_for(it_task_private_routes)
  public_routes_for(it_task_public_routes)
  private_routes_for(it_task_public_routes)
  public_routes_for(task_v2_routes)
  private_routes_for(task_v2_routes)
  internal_private_routes_for(internal_channel_routes, namespace: 'channel')

end

Helpkit::Application.routes.draw do

  # For mobile apps backward compatibility
  match '/tasks/filter/:filter_name' => 'itil/it_tasks#filter', via: [:get, :post]
  get '/itil/it_tasks/group_agents/(:id)' => 'itil/it_tasks#group_agents'
  get '/tasks/dashboard' => 'itil/it_tasks#task_dashboard'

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
    resources :tickets, only: [] do
      resources :it_tasks
    end
    resources :problems, only: [] do
      resources :it_tasks
    end
    resources :changes, only: [] do
      resources :it_tasks
    end
    resources :releases, only: [] do
      resources :it_tasks
    end
    get '/load_my_tasks/:task_type' => 'it_tasks#view_my_tasks', as: :load_my_tasks
    get '/my_tasks/:task_type' => 'it_tasks#my_tasks', as: :my_tasks
  end

  resources :projects, only: [] do
    resources :tasks, controller: 'project/tasks' do
      member do
        get :view_tab
        post :add_dependency
        delete :remove_dependency
        post :attach_file
        delete :remove_file
        put :mark_as_completed
        put :my_task_completed
        post :add_watcher
        delete :unwatch
        get :fetch_time_sheets
      end
      collection do
        post :bulk_update_tasks
      end
      resources :comments, controller: 'project/task_comments', only: [:create, :destroy]
    end
  end
end
