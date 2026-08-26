# frozen_string_literal: true

Change::Engine.routes.draw do
  change_routes = proc do
    get 'change_fields' => 'change/changes#form_fields', type: 'change' # need to revisit after deprecation (change_fields api)
    resources :"changes", controller: 'change/changes', only: [:index, :create, :show, :update, :destroy], type: 'CHANGE' do
      collection do
        get :fetch_drop_down_values
        put :quick_assign
        post :filtered_index
        put :set_view_preference
      end
      member do
        get :fetch_change_status_values
        put :restore
      end

      resources :"notes", controller: 'change/change_notes', only: [:index, :show, :create, :update, :destroy], type: 'itil_changes'
      resources :tasks, controller: 'change/change_tasks', only: [:create, :index, :show, :update, :destroy], type: 'itil_changes'
      resources :time_entries, controller: 'itil/time_entries', only: [:index, :show, :create, :update, :destroy], type: "itil_changes"
    end
    get 'change_form_fields' => 'change/changes#api_form_fields', type: 'change'

    resources :change_windows, controller: 'change/change_windows', only: [:index, :show] do
      collection do
        post :matching_windows
        post :calendar_data
        post :overlapping_windows
      end
    end
    resources :maintenance_windows, controller: 'change/change_windows', only: [:index, :show, :create, :update, :destroy], type: :maintenance_window do
      collection do
        post :map_changes
      end
    end
    resources :blackout_windows, controller: 'change/change_windows', only: [:index, :show, :create, :update, :destroy], type: :blackout_window

    resources :cab_meetings, controller: 'change/cab_meetings', only: [:index, :show, :create, :update, :destroy], type: :cab_meeting do
      member do
        get :associated_changes
        get :get_agenda_comment
        put :save_agenda_comment
        post :save_agenda
        post :send_cab_summary
        get :meeting_summary
      end
    end
  end

  change_private_routes = proc do
    resources :change_filters, controller: 'change/change_filters', only: [:show]
  end

  personalised_column_views = proc do
    namespace :change, path: '' do
      resources :personalised_columns_views, path: 'change_personalised_columns_views',
                except: [:index, :new, :create, :edit, :update, :show, :destroy] do
        collection do
          post :save, type: "CHANGE"
          patch :save, action: :save_frozen_columns, type: "CHANGE"
        end
      end
    end
  end

  public_routes_for(change_routes)
  private_routes_for(change_routes)
  private_routes_for(change_private_routes)
  private_routes_for(personalised_column_views)
end

# HACK: Adding Itil::ChangesController routes directly to Main application
Helpkit::Application.routes.draw do
  # LEGACY ROUTES - START
  patch '/itil/changes/quick_assign/:id' => 'itil/changes#quick_assign', as: :quick_assign_itil_changes

  namespace :itil do
    resources :changes do
      collection do
        get :full_paginate
        get :configure_export
        get :export_csv
        get :custom_search
        get :common_filter_options
        get :custom_view_save
        post :custom_search
        post :assign_to_agent
        post :apply_template
        get :show_removed_state_changes
        get :change_properties
        delete :empty_trash
        get :cab_change_search
        get :detect_collision
      end
      member do
        put :restore
        put :pick_changes
        put :assign
        post :close
        get :new_change
        get :load_analysis
        put :attach_ci
        put :detach_ci
        get :list_incidents
        put :link_incident
        put :unlink_incident
        get :list_problems
        put :link_problem
        put :unlink_problem
        get :list_releases
        put :link_release
        put :unlink_release
        put :link_project
        put :unlink_project
        get :list_projects
        get :view_tab
        get :export_activities
        post :delete_review_attachment
        post :update_review
        post :delete_review
        get :change_summary
        get :rhs_menu
        get :possible_states
        get :print
        delete :delete_forever
        get :load_freshrelease_modals
      end
      resources :notes, as: :itil_notes do
        member do
          get :delete_note
        end
      end
      resources :time_sheets do
        member do
          put :toggle_timer
        end
      end
      resources :it_tasks
    end

    get '/new_change/:type/:id' => 'changes#new_change', as: :link_new_change, constraints: { type: /ticket|problem/ }
    get '/changes/filter/:filter_name' => 'changes#index', as: :change_filter_default
    get '/changes/view/:filter_key' => 'changes#index', as: :change_filter_view_custom
  end
end
