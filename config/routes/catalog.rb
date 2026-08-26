Helpkit::Application.routes.draw do

  catalog_item_routes = Proc.new do
    namespace :catalog do
      resources :categories, except: :show do
        collection do 
          put :reorder
          put :categories_reorder
          get :parent_path
          put :move_categories
          get :view_categories
        end

        member do
          get :items
          get :children
          put :child_categories_reorder
          get :view_child_categories
        end
      end

      resources :items do
        collection do
          get :fetch_catalog_items
          get :view_categories
          get :search_additionals
          get :autocomplete
          get :fetch_products
          get :fetch_asset_types
          get :fetch_product_types
          get :fetch_paginated_items
          post :validate_catalog_item_name
          post :bulk_delete
          put :bulk_update
        end
        member do
          post :add_additional_item
          post :detach_item
          get :clone
          get :locations
          put :reorder_additional_items
        end
      end
    end
  end

  catalog_item_routes.call

  channel_fields = proc do
    get '/catalog/items/:id', to: 'channel/internal/catalog_items#show'
  end

  constraints Workspace::Path::WebPath.new do
    scope "ws/:workspace_id", as: 'workspaces', &catalog_item_routes
    internal_private_routes_for(channel_fields, version: 'channel', namespace: 'channel/internal/ws/:workspace_id')
  end

  resources :catalog_item_uploaded_images, controller: 'itil/uploaded_images', only: :create

  api_routes = proc do
    get '/catalog/items/:id/fields', to: 'catalog/items#catalog_item_fields'
    get '/catalog/categories/move_category_status', to: 'catalog/categories#move_category_status'
  end

  scope '/api', defaults: {version: 'v2', format: 'json'}, constraints: {format: /(json|$^)/} do
    # /api/_/..
    scope '/_', as: 'private_api_catalog_item_fields', defaults: {version: 'private', format: 'json'}, constraints: {format: /(json|$^)/}, &api_routes

    constraints Workspace::Path::WebPath.new do
      # /api/_/workspaces/:id/..
      scope '/_/ws/:workspace_id', as: 'private_api_workspaces_catalog_item_fields', defaults: {version: 'private', format: 'json'}, constraints: {format: /(json|$^)/}, &api_routes
    end
  end
end
