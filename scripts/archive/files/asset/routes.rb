# frozen_string_literal: true

Asset::Engine.routes.draw do
  asset_api_routes = proc do
    resources :assets, controller: 'asset/assets', as: :api_assets, only: [:index, :destroy, :show, :create, :update] do
      member do
        get :requests
        get :components
        get :contracts
        put :restore
        put :delete_forever
      end
      collection do
        get :search
      end
    end

    resources :relationships, controller: 'asset/relationships', only: :show

    delete '/relationships' => 'asset/relationships#bulk_destroy'

    resources :asset_types, controller: 'asset/asset_types', only: [:index, :create, :show, :update, :destroy] do
      member do
        get :fields, to: 'asset/asset_type_fields#fields'
      end
    end

    resources :asset_type_fields, controller: 'asset/asset_type_fields', only: [] do
      collection do
        get :edit_default_fields
        post :update_default_fields
      end
    end
  end

  asset_public_api_only_routes = proc do
    resources :relationships, controller: 'asset/relationships', only: :index
    post '/relationships/bulk-create', controller: 'asset/relationships', action: 'bulk_create'
    get ':module_name/:id/relationships', controller: 'asset/relationships', action: 'node_relationships', constraints: { module_name: /(assets)/ }
  end

  scope '/api', defaults: { version: 'v2', format: 'json' }, constraints: { format: /(json|$^)/ } do
    scope '/v2', &asset_api_routes # "/api/v2/.."
    scope '/v2', &asset_public_api_only_routes
    scope '/_', defaults: { version: 'private', format: 'json' }, constraints: { format: /(json|$^)/ } , &asset_api_routes # "/api/_/.."
    constraints ApiConstraints.new(version: 2), &asset_api_routes # "/api/.." with Accept Header
    scope '', &asset_api_routes
  end

  asset_ember_routes = proc do
    match 'search/assets' => 'cmdb/items#itil_dialog_search', :defaults => { autocomplete: true }, via: :get
    get ':module_name/:id/relationships', controller: 'asset/relationship_maps', action: 'node_relationships', constraints: { module_name: /(assets)|(requesters)|(agents)|(departments)/ }
    get ':module_name/:id/fetch_nodes', controller: 'asset/relationship_maps', action: 'fetch_nodes', constraints: { module_name: /(assets)|(requesters)|(agents)|(departments)/, id: /[0-9]+/ }
    get '/relationships/:module_name/:id', controller: 'asset/relationship_maps', action: 'node_detail', constraints: { module_name: /(assets)|(requesters)|(agents)|(departments)/ }
    post ':module_name/:id/relationships', controller: 'asset/relationship_maps', action: 'bulk_create', constraints: { module_name: /(assets)|(requesters)|(agents)|(departments)/ }
    post '/relationships', controller: 'asset/relationships', action: 'create'
    post '/relationship_maps', controller: 'asset/relationship_maps', action: 'create'
    get '/assets/:id/issues', controller: 'asset/assets', action: 'issues'
  end

  private_routes_for(asset_ember_routes)
end

# HACK: Adding V1 controller routes directly to Main application
Helpkit::Application.routes.draw do
  namespace :cmdb do
    resources :ci_types do
      member do
        put :disable
        put :enable
      end
    end
    resources :ci_type_fields, only: [:update, :edit] do
      member do
        get :edit_ci_types
      end
      collection do
        get :edit_default_fields
      end
    end

    resources :barcode, only: [] do
      collection do
        post :bulk_barcodes
      end
    end

    match 'items/new' => 'items#new', via: [:get, :post]
    resources :items do
      collection do
        get :link_relationship
        get :itil_dialog_search
        post :have_children
        get :fetch_selected_ci_items
        get :get_child_relationship
        get :quick_associate_dialog
        get :more_assets
        get :get_asset_details
        get :fetch_ci_items_data
        get :list_ci_items_for_module
        get :autocomplete
        get :fetch_autocomplete_users
        get :load_filter_options
        get :installed_machines_for_search
        get :fetch_fields
        get :fetch_fields_for_update
        get :load_bulk_update_form
        # post :export_ci
        get :configure_export
        # get :populate_fields
        # get :list_software
        post :filter_cis
        post :bulk_associate
        post :quick_associate
        post :update_multiple
        get :list
        put :unlink_change
        put :unlink_incident
        put :unlink_cmdb_request
      end
      member do
        put :clear_trash
        put :delete_forever
        put :restore
        get :view_tab
        get :activities
        post :associate
        delete :detach_relationship
        delete :detach_item_from_module
        get :map_view
        get :relationships
        put :update_last_audit_date
      end
      resources :components do
        collection do
          get :list_components
          get :get_component_elements
        end
      end

      resources :expenses
    end

    resources :items_import do
      collection do
        get :show_import
        get :status_message
        get :match_records_by
      end
    end

    resources :requests, except: [:new, :create, :show, :edit, :update] do
      collection do
        get :new_ticket
        get :new_change
        get :new_project
        get :new_project_task
        get :list_incidents
        put :link_incident
        get :list_changes
        put :link_change
      end
    end
  end

  post 'ci_export/export_csv' => 'ci_export#export_csv'
  get 'ci_export/populate_fields' => 'ci_export#populate_fields'
  get 'ci_export/configure_export/:id' => 'ci_export#configure_export', as: :ci_export_configure_export
  post 'wf/asset_filter/:action' => 'wf/asset_filter'

  match 'cmdb/asset_personalised_columns_view/:action(.:format)' => 'cmdb/asset_personalised_columns_views', :via => [:post, :get]

  # For Native Mobile, this is how api is used in Native Mobile, can be removed once most users moved to new versions
  get 'mobile/cmdb/items/item_ci_type_fields/:id' => 'mobile/cmdb/items#item_ci_type_fields'

  namespace :mobile do
    namespace :cmdb do
      resources :items do
        collection do
          get :item_properties
          # get :asset_tag
          get :main_properties
          get :asset_tag_search
          get :item_ci_type_fields
          get :ci_types
          get :ci_type_fields
        end
      end
    end
  end
end
