# frozen_string_literal: true

Change::Engine.routes.draw do

  devops_platform_routes = proc do
    resources :changes, type: 'itil_changes', only:[]  do
      member do
        DevopsPlatform::Public::Constants::URL_ENTITIES.each do |entity, entity_type|
          post "/#{entity}/associate" => 'change/devops#associate',  defaults: { entity_type: entity_type}
          post "/#{entity}/disassociate" => 'change/devops#disassociate',  defaults: { entity_type: entity_type }
          get  "/#{entity}" => 'change/devops#index', defaults: { entity_type: entity_type }
        end
      end
    end
  end

  devops_platform_associated_urls = proc do
    resources :changes, type: 'itil_changes', only:[]  do
      member do
        # associated urls is not supported for pipeline-runs
        DevopsPlatform::Public::Constants::URL_ENTITIES.except('pipeline-runs').each do |entity, entity_type|
          get "/#{entity}/associated-urls" => 'change/devops#associated_urls', defaults: { entity_type: entity_type }
        end
      end
    end
  end

  change_routes_esm = proc do
    get 'change_form_fields' => 'change/changes#api_form_fields', type: 'change'
  end

  change_fields_channel = proc do
    get 'change-form-fields' => 'change/channel/change_form_fields#api_form_fields', type: 'change'
  end

  change_routes = proc do
    get 'change_fields' => 'change/changes#form_fields', type: 'change' # need to revisit after deprecation (change_fields api)
    resources :"changes", controller: 'change/changes', only: [:index, :create, :show, :update, :destroy], constraints: { id: /\d+/ }, type: 'CHANGE' do
      collection do
        get :fetch_drop_down_values
        put :quick_assign
        post :filtered_index
        put :set_view_preference
      end
      member do
        put :move_workspace
        get :fetch_change_status_values
        put :restore
      end

      resources :"notes", controller: 'change/change_notes', only: [:index, :show, :create, :update, :destroy], type: 'itil_changes'
      resources :time_entries, controller: 'change/time_entries', only: [:index, :show, :create, :update, :destroy], type: 'itil_changes'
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
    resources :change_filters, controller: 'change/change_filters', path: 'change-filters', except: [:new, :edit, :update] do
      member do
        put :update
        put :star
        put :unstar
      end
    end

    resources :changes, controller: 'change/changes', only:[], type: 'CHANGE' do
      collection do
        get :search, action: :itil_search
        put 'pick-up'
        put 'assign-multiple'
        delete 'delete-multiple'
        put 'restore-multiple'
        delete 'empty-trash'
        put 'move-workspace', to: 'change/changes#move_ws'
        delete 'delete-forever'
        put 'quick-action'
        get 'detect-collision'
        post :export
        put 'unwatch-multiple', to: 'change/watchers#unwatch_multiple'
      end
      member do
        get :tabs
        get :activities
        get :'export-activities'
        get :'refresh-impacted-services'
        get :'adjacent-items'
        get :'get-adjacent-items'
        get :'risk-analysis'
        put :'refresh-risk-analysis'
      end
      resources :time_entries, controller: 'change/time_entries', only: [], type: 'itil_changes' do
        member do
          put :'toggle-timer'
        end
      end
      resources :assets, controller: 'change/assets', only: [:index], type: 'itil_changes' do
        collection do
          put :associate
          put :detach
        end
      end
      resources :'planning_fields', path: 'planning-fields', controller: 'change/planning_fields', only: [:index, :create, :destroy], type: 'itil_changes' do
        member do
          put :update
        end
      end
      resources :tickets, controller: 'change/tickets', only: [:index, :destroy], type: 'itil_changes' do
        collection do
          put :associate
        end
      end
      resources :problems, controller: 'change/problems', only: [:index, :destroy], type: 'itil_changes' do
        collection do
          put :associate
        end
      end
      resources :watchers, controller: 'change/watchers', only: [:index, :create], type: 'itil_changes'
      resources :'review', controller: 'change/change_review', only: [:index, :create, :destroy], type: 'itil_changes' do
        member do
          put :update
        end
      end
      resources :releases, controller: 'change/releases', only: [:index], type: 'itil_changes' do
        member do
          put :update
        end
      end
    end

    resources :maintenance_windows, controller: 'change/change_windows', only: [], type: 'maintenance_window' do
      member do
        get 'impacted-services'
      end
    end

    get '/changes/tickets/search' => 'change/tickets#api_search'
    get '/changes/problems/search' => 'change/problems#api_search', type: 'itil_changes'
    delete 'changes/:change_id/unwatch' => 'change/watchers#destroy', type: 'itil_changes'
    get '/changes/releases/search' => 'change/releases#api_search'
    get 'change-association-fields' => 'change/changes#api_association_fields', type: 'change'

  end

  change_approvals = proc do
    resources :changes, only: [] do
      resources :approvals, controller: 'change/change_approvals', only: [:index, :create, :update] do
        member do
          put :cancel
          put :resend
          get :approval_content, path: '/approval-content'
        end
        collection do
          get 'query-approval'
        end
      end
      resources :groups, only: [] do
        get :members, to: 'change/change_approvals#group_members'
      end
      resources :requester_groups, only: [], path: 'requester-groups' do
        get 'members', to: 'change/change_approvals#requester_group_members'
      end
      resources :approval_groups, controller: 'change/change_approval_groups', only: [:create, :update], path: 'approval-groups' do
        member do
          put :cancel
        end
      end
      resources :approval_chains, controller: 'change/change_approval_chains', only: [:index, :update], path: 'approval-chains'
    end
    get 'changes/:change_id/cab-members', to: 'change/change_approvals#cab_members'
    get 'changes/:change_id/service-owners', to: 'change/change_approvals#service_owners'
  end

  change_approvals_public_routes = proc do
    resources :changes, only: [] do
      resources :approval_groups, controller: 'change/change_approval_groups', only: [:index, :create, :update], path: 'approval-groups'
      resource :approval_chains, controller: 'change/change_approval_chains', only: [:update], path: 'approval-chain-rule'
      resources :approvals, controller: 'change/change_approvals', only: [:index, :show, :update] do
        member do
          put :resend, path: '/remind'
        end
      end
    end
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

  private_change_header_routes = proc do
    namespace :change, path: '' do
      resources :changes, only: [] do
        collection do
          post :headers, to: 'personalised_columns_views#save', type: 'CHANGE'
          get :headers, to: 'personalised_columns_views#show', type: 'CHANGE'
        end
      end
    end
  end

  filter_via_devops_association = proc do
    post 'changes/filter-via-devops-associations', to: 'change/change_filter_via_devops_associations#index', type: 'CHANGE'
  end

  private_routes_for(private_change_header_routes)
  private_routes_for(change_private_routes)
  private_routes_for(change_approvals)
  public_routes_for(change_approvals_public_routes)
  public_routes_for(change_routes)
  private_routes_for(change_routes)
  private_routes_for(personalised_column_views)
  constraints Workspace::Path::WebPath.new do
    private_routes_for(change_routes_esm, { scope: '/ws/:workspace_id' })
    public_routes_for(change_routes_esm, { scope: '/ws/:workspace_id' })
    internal_private_routes_for(change_fields_channel, version: 'channel', namespace: 'channel/internal/ws/:workspace_id')
  end
  private_routes_for(devops_platform_routes)
  public_routes_for(devops_platform_routes)
  private_routes_for(devops_platform_associated_urls)
  public_routes_for(filter_via_devops_association)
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
        patch :apply_workspace
        get :refresh_filter_fields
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
        get :component
        post :refresh_impacted_services
        get :rhs_menu
        get :possible_states
        get :print
        delete :delete_forever
        get :load_freshrelease_modals
        put :move_workspace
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
    end

    get '/new_change/:type/:id' => 'changes#new_change', as: :link_new_change, constraints: { type: /ticket|problem/ }
    get '/changes/filter/:filter_name' => 'changes#index', as: :change_filter_default
    get '/changes/view/:filter_key' => 'changes#index', as: :change_filter_view_custom
  end
end
