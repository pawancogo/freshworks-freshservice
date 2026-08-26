# frozen_string_literal: true

ServiceCatalog::Engine.routes.draw do

  catalog_item_routes = proc do
    resources :service_items, only: [:create, :update, :destroy], controller: 'service_items', path: 'service-catalog/items'
  end

  shared_field_routes = proc do
    resources :shared_fields, only: [:create, :index, :update, :show, :destroy], controller: 'shared_fields', path: 'service-catalog/shared-fields' do
      collection do
        post 'delete-multiple', action: :destroy_multiple
        post 'archive-multiple', action: :archive_multiple
        post 'unarchive-multiple', action: :unarchive_multiple
      end
      member do
        get 'linked-service-items', action: :linked_forms
        # linked + non linked
        get 'service-items', action: :consolidated_forms
        post :link
        post :unlink
        post :archive
        post :unarchive
      end
    end
  end

  shared_field_public_routes = proc do
    resources :shared_fields, only: [:create, :index, :update, :show, :destroy], controller: 'shared_fields', path: 'service-catalog/shared-fields' do
      member do
        post :archive
        post :unarchive
      end
    end
  end

  constraints Workspace::Path::WebPath.new do
    private_routes_for(shared_field_routes, { scope: '/ws/:workspace_id' })
  end

  public_routes_for(shared_field_public_routes)
  public_routes_for(catalog_item_routes)
end
