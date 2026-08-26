# frozen_string_literal: true

Release::Engine.routes.draw do

  release_routes = proc do
    get "release_form_fields" => 'release/releases#api_form_fields', type: 'release'

    namespace :release, path: '' do
      resources :releases, only:[:index, :create, :show, :update, :destroy], type: "RELEASE" do
        collection do
          get :fetch_drop_down_values
          put :quick_assign
          post :filtered_index
          put :set_view_preference
        end
        resources :notes, controller: 'release_notes', only: [:index, :show, :create, :update, :destroy], type: "itil_releases"
        resources :tasks, controller: 'release_tasks', only: [:index, :show, :create, :update, :destroy], type: "itil_releases"
        member do
          put :restore
        end
      end
    end

    resources :releases, controller: 'release/releases', only:[], type: "RELEASE" do
      resources :time_entries, controller: 'itil/time_entries', only: [:index, :show, :create, :update, :destroy], type: "itil_releases"
    end
  end

  personalised_column_views = proc do
    namespace :release, path: '' do
      resources :personalised_columns_views, path: 'release_personalised_columns_views',
                except: [:index, :new, :create, :edit, :update, :show, :destroy]  do
        collection do
          post :save, type: "RELEASE"
          patch :save, action: :save_frozen_columns, type: "RELEASE"
        end
      end
    end
  end

  public_routes_for(release_routes)
  private_routes_for(release_routes)
  private_routes_for(personalised_column_views)

end

Helpkit::Application.routes.draw do

  patch '/itil/releases/quick_assign/:id' => "itil/releases#quick_assign", as: :quick_assign_itil_releases

  namespace :itil do
    resources :releases do
      collection do
        get :full_paginate
        get :configure_export
        get :export_csv
        get :common_filter_options
        get :custom_view_save
        post :custom_search
        post :assign_to_agent
        delete :empty_trash
      end
      member do
        get :view_tab
        get :show_close_form
        put :pick_releases
        put :assign
        post :close
        put :restore
        put :attach_ci
        put :detach_ci
        get :list_changes
        put :link_change
        put :unlink_change
        get :release_summary
        get :completed_check
        delete :delete_forever
      end
      resources :notes, as: :itil_notes
      resources :time_sheets do
        member do
          put :toggle_timer
        end
      end
      resources :it_tasks
    end

    get '/releases/view/:filter_key' => 'releases#index', as: :release_filter_view_custom
    get '/new_release/:id' => 'releases#new_release', as: :link_new_release
    get '/releases/filter/:filter_name' => 'releases#index', as: :release_filter_default
  end
end