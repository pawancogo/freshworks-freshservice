# frozen_string_literal: true

Cmdb::Engine.routes.draw do

  get '/api/_/products/list' => 'cmdb/api_products#list', defaults: { format: :json }
  get '/api/_/vendors/list' => 'cmdb/api_vendors#list', defaults: { format: :json }

  cmdb_routes = proc do
    resources :locations, controller: 'cmdb/api_locations' do
      collection do
        get :search, action: :search_autocomplete
        get :hierarchy_list
        get :es_search
        post :export
        get :configure_export
      end
    end

    resources :products, controller: 'cmdb/api_products' do
      collection do
        get :search
      end
    end

    resources :vendors, controller: 'cmdb/api_vendors' do
      collection do
        get :search
      end
    end

    resources :product_vendors, controller: 'cmdb/api_product_vendors', only: :index

    resources :relationship_types, controller: 'cmdb/api_relationship_types', only: :index
  end

  scope '/api', defaults: { version: 'v2', format: 'json' }, constraints: { format: /(json|$^)/ } do
    scope '/v2', &cmdb_routes # "/api/v2/.."
    scope '/_', defaults: { version: 'private', format: 'json' }, constraints: { format: /(json|$^)/ } , &cmdb_routes # "/api/_/.."
    constraints ApiConstraints.new(version: 2), &cmdb_routes # "/api/.." with Accept Header
    scope '', &cmdb_routes
  end

  api_routes = proc do
    resources :vendor_fields, controller: 'cmdb/vendor_fields', only: :index do
      collection do
        put :update
      end
    end
  end

  discovery_hub_routes = proc do
    get 'admin/discovery-hub/meta-data', controller: 'cmdb/admin/discovery_hub', action: 'meta'
  end

  d42_proxy_routes = proc do
    get '/cmdb/device42/proxy/download', controller: 'cmdb/device42/proxy', action: 'download'
    post '/cmdb/device42/proxy/get-in-touch', controller: 'cmdb/device42/proxy', action: 'get_in_touch'
  end

  ember_routes = proc do
    resources :locations, controller: 'cmdb/api_locations', only: [] do
      member do
        get :meta
      end
    end
  end

  asset_association_routes = proc do
    get 'asset-associations/my-assets-preview', controller: 'cmdb/asset_associations', action: 'my_assets_preview'
    get 'asset-associations/search-preview', controller: 'cmdb/asset_associations', action: 'search_preview'
    put '/asset-associations/personalise-columns', controller: 'cmdb/asset_associations', action: 'personalise_columns'
    get '/assets-to-associate', controller: 'cmdb/asset_associations', action: 'assets_to_associate'
  end

  d42_channel_routes = proc do
    get '/relationship-types', controller: 'cmdb/channel/device42/api_relationship_types', action: 'index'
    post '/oauth2/apps', controller: 'cmdb/channel/device42/freshid_proxy', action: 'create'
    patch '/oauth2/apps/:app_id', controller: 'cmdb/channel/device42/freshid_proxy', action: 'update'
    delete '/oauth2/apps/:app_id', controller: 'cmdb/channel/device42/freshid_proxy', action: 'delete'
    get '/organization', controller: 'cmdb/channel/device42/freshid_proxy', action: 'get_org_url'
    resources :products, controller: 'cmdb/channel/device42/api_products', only: [:index, :create, :update]
    resources :vendors, controller: 'cmdb/channel/device42/api_vendors', only: [:index, :create]
  end

  internal_channel_routes = proc do
    resources :locations, controller: 'channel/internal/locations', only: [:index, :show]
  end

  internal_private_routes_for(internal_channel_routes, namespace: 'channel/internal')

  internal_private_routes_for(d42_channel_routes, namespace: 'channel/device42')
  public_routes_for(api_routes)
  private_routes_for(api_routes)
  private_routes_for(ember_routes)
  private_routes_for(discovery_hub_routes)
  private_routes_for(d42_proxy_routes)
  private_routes_for(asset_association_routes)
end

# HACK: Adding V1 controller routes directly to Main application
Helpkit::Application.routes.draw do

  # For mobile apps backward compatibility
  get 'itil/products/fetch_vendor_details/:id(.:format)'  => 'itil/products#fetch_vendor_details'
  get 'itil/products/fetch_product_vendor_info/:id'=> 'itil/products#fetch_product_vendor_info'

  post 'itil/vendors_export/export_csv' => 'itil/vendors_export#export_csv'
  get 'itil/vendors_export/configure_export/:id' => 'itil/vendors_export#configure_export', as: :vendors_export_configure_export
  post 'itil/products_export/export_csv' => 'itil/products_export#export_csv'
  get 'itil/products_export/populate_fields' => 'itil/products_export#populate_fields'
  get 'itil/products_export/configure_export/:id' => 'itil/products_export#configure_export', as: :products_export_configure_export

  namespace :itil do
    resources :products do
      collection do
        post :create_product
        post :fetch_vendor_details
        post :fetch_product_vendor_info
      end
      member do
        get :edit_vendor_form
        post :add_vendor
        post :update_vendor
        delete :remove_vendor
        delete :delete_attachment
        post :add_product_asset
        get :paginate
        get :load_asset_fields
        get :vendors
        get :assets
      end
    end

    resources :vendors_import, only: [:create] do
      collection do
        get :show_import
        get :status_message
        get :match_records_by
        get :download_csv
      end
    end

    resources :products_import, only: [:create] do
      collection do
        get :show_import
        get :status_message
        get :match_records_by
        get :download_csv
      end
    end

    resources :vendors do
      member do
        post :add_product
        post :update_product
        delete :remove_product
        get :edit_product_form
        get :vendor_form
      end
    end

    resources :probe_settings, only: :index do
      collection do
        get :user_sync_settings
        put :toggle_ad_user_delete_sync
        put :toggle_ad_user_disable_sync
        put :delete_admin_user
        put :add_admin_user
        put :toggle_discovery_auto_update
      end
    end
    resources :probes do
      collection do
        post :register
        post :add_user
        post :add_config_items
        post :asset_audit, path: '/asset-audit'
        post :update_probe
        post :remove_probe
        get  :ad_user_fields_mapping
        post :synchoronize
        post :log_crash
        get :refresh_token
        get  :check_for_update
        get  :download_latest
        post :log_health_report
        get  :fetch_oids
        get  :report_urls
        get :log_errors, path: '/log-errors'
        get :discovery_configurations
        post :sccm_error_report
      end
    end
    resources :probes_ui, :only =>[:index, :destroy, :update] do
      member do
        put :activate
        put :deactivate
        put :update_location
        put :update_user_field_mapping
        put :update_managed_by
      end
      collection do
        get :installer_exist
        get :download_probe
        get :prep_probe_installer
        get :registration_token
        put :regenerate_registration_token
      end
    end
    resources :scan_agents do
      collection do
        post :register
        post :add_device
        post :update_status
        post :update_version
        # get :get_manifest_probe
        # get :get_manifest_windows_probe
        # get :get_manifest_mac_probe
        # get :get_manifest_linux_probe
        get :get_manifest_agent
        get :get_manifest_mac_agent
        get :get_manifest_linux_agent
        post :log_crash
        get :refresh_token
        get  :check_for_update
        get  :download_latest
        post :add_usage_data
      end
    end
    resources :scan_agents_ui , :only => [:index] do
      collection do
        post :filter_scan_agents
        post :uninstall
        get :registration_token
        put :regenerate_registration_token
      end
    end

    get 'discovery/agent_exist/:os_type' => 'scan_agents_ui#agent_exist'
    get 'discovery/dload_agent/:os_type' => 'scan_agents_ui#dload_agent'
    get 'discovery/start_dload/:os_type' => 'scan_agents_ui#start_dload'
  end

  namespace :cmdb do
    get '/locations/hierarchy' => 'locations#hierarchy', as: :locations_hierarchy

    resources :locations, except: [:show], constraints: FreshserviceSdk::Msp::RoutingConstraint.new(mode: :itsm)
    resources :locations_import, only: [:create] do
      collection do
        get :show_import
        get :status_message
      end
    end

    resources :relationship_types, except: :show do
      collection do
        get :list
      end
    end

    resources :finance, only: :index
    namespace :finance do
      resources :depreciations
    end
    resources :ad_user_field_mappings, except: :show
  end
end
