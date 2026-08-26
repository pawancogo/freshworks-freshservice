# frozen_string_literal: true

DocumentGenerator::Engine.routes.draw do

  document_generator_routes = proc do
    get 'document_templates/auto_suggest', to: 'templates#auto_suggest'
    get 'document_templates/:id/fields', to: 'templates#fields'
    get 'document_templates/e_sign_consumption', to: 'templates#e_sign_consumption'
    get 'document_templates/fetch_usage_widget', to: 'templates#fetch_usage_widget'
    patch 'workspaces/:workspace_id/esign_settings', to: 'templates#esign_settings'
    get 'workspaces/:workspace_id/esign_settings', to: 'templates#get_esign_settings'
    scope 'ws/:workspace_id/admin', as: :workspaces do
      resources :document_templates, controller: :templates, only: [:index, :create, :show, :update, :destroy] do
        collection do
          get 'extract-placeholders/:attachment_id', action: :extract_placeholders
          get 'download-sample-file', action: :download_sample_file
          post 'preview', action: :preview
          get 'preview_progress', action: :preview_progress
          get 'storage-app-placeholder', action: :storage_app_placeholder
        end
        member do
          get 'catalog_items', action: :fetch_catalog_items
        end
      end
    end
  end

  document_generator_public_routes = proc do
    get 'esign_provider_stats', to: 'templates#esign_provider_stats'
  end

  requested_document_routes = proc do
    resources :requested_documents, only: [:show, :update, :destroy], controller: :requested_documents do
      collection do
        post :filter
        post :bulk_download
        delete :bulk_destroy
      end
      member do
        get :signature_requests
        put :cancel
      end
    end
  end

  public_requested_document_routes = proc do
    get 'documents', to: 'requested_documents#index'
    resources :requested_documents, only: [], controller: :requested_documents do
      member do
        patch :update_status
        patch :storage_status, action: :update_storage_status
      end
    end
  end

  sign_request_routes = proc do
    scope 'catalog/requested_items/:requested_item_id', as: :requested_items do
      resources :signature_requests, only: [:create], path: 'signature-requests', controller: '/e_signature/signature_requests' do
        member do
          post :remind
        end
      end
    end
  end

  sign_callback_routes = proc do
    resources :signature_callback, only: [], path: 'signature-callback', controller: '/e_signature/signature_callback' do
      collection do
        post :"dropbox-callback", action: 'dropbox_callback'
      end
    end
  end

  private_esign_routes = proc do
    resources :esign_apps, controller: '/e_signature/esign_apps', only: [:index]
  end

  public_esign_routes = proc do
    # Routes for new query parameter format:
    # GET /esign_apps/stats?esign_provider=...
    # DELETE /esign_apps?esign_provider=...
    resources :esign_apps, controller: '/e_signature/esign_apps', only: [] do
      collection do
        get :stats
        delete :destroy
      end
    end

    # Routes for old path parameter format:
    # GET /esign_apps/:esign_provider/stats
    # DELETE /esign_apps/:esign_provider
    resources :esign_apps, controller: '/e_signature/esign_apps', only: [:destroy], param: :esign_provider do
      member do
        get :stats
      end
    end
  end

  public_storage_routes = proc do
    resources :storage_apps, controller: '/document_generator/storage_apps', only: [] do
      collection do
        get :stats
        delete :destroy
      end
    end
  end

  private_storage_routes = proc do
    resources :storage_apps, controller: '/document_generator/storage_apps', only: [:index]
  end

  private_routes_for(document_generator_routes)
  private_routes_for(sign_callback_routes)
  private_routes_for(sign_request_routes)
  private_routes_for(requested_document_routes)
  public_routes_for(public_requested_document_routes)
  public_routes_for(document_generator_public_routes)
  private_routes_for(private_esign_routes)
  public_routes_for(public_esign_routes)
  public_routes_for(public_storage_routes)
  private_routes_for(private_storage_routes)
end
