# frozen_string_literal: true

Release::Engine.routes.draw do

  release_routes_esm = proc do
    get 'release_form_fields' => 'release/releases#api_form_fields', type: 'release'
  end

  release_fields_channel = proc do
    get 'release-form-fields' => 'release/channel/release_form_fields#api_form_fields', type: 'release'
  end

  release_routes = proc do
    get "release_form_fields" => 'release/releases#api_form_fields', type: 'release'

    namespace :release, path: '' do
      resources :releases, only: [:index, :create, :show, :update, :destroy], type: "RELEASE" do
        collection do
          get :fetch_drop_down_values
          put :quick_assign
          post :filtered_index
          put :set_view_preference
        end
        resources :notes, controller: 'release_notes', only: [:index, :show, :create, :update, :destroy], type: "itil_releases"
        member do
          get :tabs
          put :move_workspace
          put :restore
        end
        resources :assets, controller: 'assets', only: [:index], type: 'itil_releases' do
          collection do
            put :associate
            put :detach
          end
        end
        resources :changes, controller: 'changes', only: [:index, :destroy], type: 'itil_releases' do
          collection do
            put :associate
          end
        end
      end
    end

    resources :releases, controller: 'release/releases', only: [], type: 'RELEASE' do
      resources :time_entries, controller: 'release/time_entries', only: [:index, :show, :create, :update, :destroy], type: 'itil_releases'
    end
  end

  personalised_column_views = proc do
    namespace :release, path: '' do
      resources :personalised_columns_views, path: 'release_personalised_columns_views',
                except: [:index, :new, :create, :edit, :update, :show, :destroy] do
        collection do
          post :save, type: "RELEASE"
          patch :save, action: :save_frozen_columns, type: "RELEASE"
        end
      end
    end
  end

  private_release_header_routes = proc do
    namespace :release, path: '' do
      resources :releases, only: [] do
        collection do
          post :headers, to: 'personalised_columns_views#save', type: 'RELEASE'
          get :headers, to: 'personalised_columns_views#show', type: 'RELEASE'
        end
      end
    end
  end

  release_private_routes = proc do
    resources :releases, controller: 'release/releases', only:[], type: 'RELEASE' do
      collection do
        post :export
        put 'assign-multiple'
        put 'move-workspace', to: 'release/releases#move_ws'
        put 'pick-up'
        put 'quick-action'
        put 'restore-multiple'
        delete 'empty-trash'
        delete 'delete-forever'
        delete 'delete-multiple'
      end
    end

    resources :release_filters, controller: 'release/release_filters', path: 'release-filters', except: [:new, :edit, :update] do
      member do
        put :update
        put :star
        put :unstar
      end
    end
    
    namespace :release, path: '' do
      resources :releases, controller: 'releases', only: [], type: 'RELEASE' do
        resources :'planning_fields', path: 'planning-fields', controller: 'planning_fields', only: [:index, :create, :destroy], type: 'itil_releases' do
          member do
            put :update
          end
        end
        member do
          get :activities
          get :'adjacent-items'
        end
        collection do
          put 'unwatch-multiple', to: 'watchers#unwatch_multiple'
        end
        resources :time_entries, controller: 'time_entries', only: [], type: 'itil_releases' do
          member do
            put :'toggle-timer'
          end
        end
        resources :watchers, controller: 'watchers', only: [:index, :create], type: 'itil_releases'
      end
      delete 'releases/:release_id/unwatch' => 'watchers#destroy', type: 'itil_releases'
      get 'releases/changes/search' => 'changes#api_search'
    end
  end

  private_routes_for(release_private_routes)
  private_routes_for(private_release_header_routes)
  public_routes_for(release_routes)
  private_routes_for(release_routes)
  private_routes_for(personalised_column_views)

  constraints Workspace::Path::WebPath.new do
    private_routes_for(release_routes_esm, { scope: '/ws/:workspace_id' })
    public_routes_for(release_routes_esm, { scope: '/ws/:workspace_id' })
    internal_private_routes_for(release_fields_channel, version: 'channel', namespace: 'channel/internal/ws/:workspace_id')
  end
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
        patch :apply_workspace
        get :refresh_filter_fields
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
        put :move_workspace
      end
      resources :notes, as: :itil_notes
      resources :time_sheets do
        member do
          put :toggle_timer
        end
      end
    end

    get '/releases/view/:filter_key' => 'releases#index', as: :release_filter_view_custom
    get '/new_release/:id' => 'releases#new_release', as: :link_new_release
    get '/releases/filter/:filter_name' => 'releases#index', as: :release_filter_default
  end
end
