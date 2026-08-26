# frozen_string_literal: true

Problem::Engine.routes.draw do

  problem_routes_esm = proc do
    get 'problem_form_fields' => 'problem/problems#api_form_fields', type: 'problem'
  end

  problem_fields_channel = proc do
    get 'problem-form-fields' => 'problem/channel/problem_form_fields#api_form_fields', type: 'problem'
  end

  problem_routes = proc do
    get "problem_form_fields" => 'problem/problems#api_form_fields', type: 'problem'

    namespace :problem, path: '' do
      resources :problems, only:[:index, :create, :show, :update, :destroy], type: "PROBLEM" do
        collection do
          get :fetch_drop_down_values
          put :quick_assign
          post :filtered_index
          put :set_view_preference
        end
        resources :"notes", controller: 'problem_notes', only: [:index, :show, :create, :update, :destroy], type: "itil_problems"
        member do
          put :move_workspace
          put :restore
        end
      end
    end

    resources :problems, controller: 'problem/problems', only:[], type: 'PROBLEM' do
      resources :time_entries, controller: 'problem/time_entries', only: [:index, :show, :create, :update, :destroy], type: 'itil_problems'
    end
  end

  problem_private_routes = proc do
    resources :problems, controller: 'problem/problems', only:[], type: 'PROBLEM' do
      collection do
        get :search, action: :itil_search
        delete 'delete-forever'
        put 'quick-action'
        put 'pick-up'
        put 'assign-multiple'
        delete 'delete-multiple'
        put 'restore-multiple'
        delete 'empty-trash'
        put 'move-workspace', to: 'problem/problems#move_ws'
        post :export
        put 'unwatch-multiple', to: 'problem/watchers#unwatch_multiple'
      end
      member do
        get :tabs
        get :activities
        get :'export-activities'
        get :'adjacent-items'
      end
      resources :tickets, controller: 'problem/tickets', only: [:index, :destroy], type: 'itil_problems' do
        collection do
          put :associate
        end
      end
      resources :changes, controller: 'problem/changes', only: [:index, :destroy], type: 'itil_problems' do
        collection do
          put :associate
        end
      end
      resources :assets, controller: 'problem/assets', only: [:index], type: 'itil_problems' do
        collection do
          put :associate
          put :detach
        end
      end
      resources :watchers, controller: 'problem/watchers', only: [:index, :create], type: 'itil_problems'
      resources :time_entries, controller: 'problem/time_entries', only: [], type: 'itil_problems' do
        member do
          put :'toggle-timer'
        end
      end
      resources :'planning_fields', path: 'planning-fields', controller: 'problem/planning_fields', only: [:index, :create, :destroy], type: 'itil_problems' do
        member do
          put :update
        end
      end
      resources :'solutions', controller: 'problem/solutions', only: [:index], type: 'itil_problems' do
        member do
          put :update
        end
        collection do
          get :search, action: :search_solution
        end
      end
    end

    resources :problem_filters, controller: 'problem/problem_filters', path: 'problem-filters', except: [:new, :edit, :update] do
      member do
        put :update
        put :star
        put :unstar
      end
    end

    get '/problems/tickets/search' => 'problem/tickets#api_search'
    delete 'problems/:problem_id/unwatch' => 'problem/watchers#destroy', type: 'itil_problems'
  end

  personalised_column_views = proc do
    namespace :problem, path: '' do
      resources :personalised_columns_views, path: 'problem_personalised_columns_views',
                except: [:index, :new, :create, :edit, :update, :show, :destroy] do
        collection do
          post :save, type: "PROBLEM"
          patch :save, action: :save_frozen_columns, type: "PROBLEM"
        end
      end
    end
  end

  private_problem_header_routes = proc do
    namespace :problem, path: '' do
      resources :problems, only: [] do
        collection do
          post :headers, to: 'personalised_columns_views#save', type: 'PROBLEM'
          get :headers, to: 'personalised_columns_views#show', type: 'PROBLEM'
        end
      end
    end
  end

  private_routes_for(private_problem_header_routes)
  private_routes_for(problem_private_routes)
  public_routes_for(problem_routes)
  private_routes_for(problem_routes)
  private_routes_for(personalised_column_views)
  constraints Workspace::Path::WebPath.new do
    private_routes_for(problem_routes_esm, { scope: '/ws/:workspace_id' })
    public_routes_for(problem_routes_esm, { scope: '/ws/:workspace_id' })
    internal_private_routes_for(problem_fields_channel, version: 'channel', namespace: 'channel/internal/ws/:workspace_id')
  end
end

Helpkit::Application.routes.draw do

  patch '/itil/problems/quick_assign/:id' => "itil/problems#quick_assign", as: :quick_assign_itil_problems

  namespace :itil do
    resources :problems do
      collection do
        get :full_paginate
        get :configure_export
        get :export_csv
        get :common_filter_options
        get :custom_view_save
        post :custom_search
        post :assign_to_agent
        get :solution_categories
        delete :empty_trash
        patch :apply_workspace
        get :refresh_filter_fields
      end
      member do
        put :restore
        post :known_error
        get :view_tab
        put :pick_problems
        post :create_resolution
        delete :unlink_resolution
        post :close
        put :assign
        put :link_incident
        put :unlink_incident
        put :attach_ci
        put :detach_ci
        get :list_incidents
        get :list_changes
        get :problem_summary
        get :export_activities
        put :link_change
        put :unlink_change
        delete :delete_forever
        get :load_freshrelease_modals
        put :move_workspace
      end
      resources :notes, as: :itil_notes
      resources :time_sheets do
        member do
          put :toggle_timer
        end
      end
    end

    get '/new_problem/:id' => 'problems#new_problem', as: :link_new_problem
    get '/problems/filter/:filter_name' => 'problems#index', as: :problem_filter_default
    get '/problems/view/:filter_key' => 'problems#index', as: :problem_filter_view_custom
  end

end
