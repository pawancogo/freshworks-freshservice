# frozen_string_literal: true

Problem::Engine.routes.draw do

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
        resources :"tasks", controller: 'problem_tasks', only: [:index, :show, :create, :update, :destroy], type: "itil_problems"
        member do
          put :restore
        end
      end
    end

    resources :problems, controller: 'problem/problems', only:[], type: "PROBLEM" do
      resources :time_entries, controller: 'itil/time_entries', only: [:index, :show, :create, :update, :destroy], type: "itil_problems"
    end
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

  public_routes_for(problem_routes)
  private_routes_for(problem_routes)
  private_routes_for(personalised_column_views)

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
      end
      resources :notes, as: :itil_notes
      resources :time_sheets do
        member do
          put :toggle_timer
        end
      end
      resources :it_tasks
    end

    get '/new_problem/:id' => 'problems#new_problem', as: :link_new_problem
    get '/problems/filter/:filter_name' => 'problems#index', as: :problem_filter_default
    get '/problems/view/:filter_key' => 'problems#index', as: :problem_filter_view_custom
  end

end
