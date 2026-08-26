# frozen_string_literal: true

Contract::Engine.routes.draw do
  contract_api_routes = proc do
    resources :contracts, as: :api_contracts, controller: 'contract/contracts', only: [:index, :show, :create, :update] do
      member do
        get 'associated-assets', action: 'associated_assets'
        get :attachments
        get :renewals, to:'contract/contract_renewals#list_renewals'
      end
    end

    resources :contract_types, as: :api_contract_types, controller: 'contract/contract_types', only: [:index] do
      member do
        get :fields, to: 'contract/contract_type_fields#fields'
      end
    end
  end

  contract_private_only_api_routes = proc do
    resources :contracts, as: :api_contracts, controller: 'contract/contracts', only: [] do
      collection do
        get :search
      end
    end
  end

  scope '/api', defaults: { version: 'v2', format: 'json' }, constraints: { format: /(json|$^)/ } do
    scope '/v2', &contract_api_routes # "/api/v2/.."
    scope '/_', defaults: { version: 'private', format: 'json' }, constraints: { format: /(json|$^)/ } do
      contract_private_only_api_routes.call
      contract_api_routes.call
    end

    constraints ApiConstraints.new(version: 2), &contract_api_routes # "/api/.." with Accept Header
    scope '', &contract_api_routes
  end

  contract_public_api_routes = proc do
    resources :contracts, as: :api_contracts, controller: 'contract/contracts', only: [] do
      member do
        put :move_workspace
      end
    end
  end

  public_routes_for(contract_public_api_routes)

  # channel routes
  d42_channel_routes = proc do
    resources :contract_types, controller: 'contract/channel/device42/contract_types', only: [:index] do
      member do
        get :fields, to: 'contract/channel/device42/contract_type_fields#fields'
      end
    end

    resources :contracts, controller: 'contract/channel/device42/contracts', only: [:index, :show, :create, :update] do
      member do
        get 'associated-assets', action: 'associated_assets'
      end
    end
  end

  internal_private_routes_for(d42_channel_routes, namespace: 'channel/device42')
end

# HACK: Adding V1 controller routes directly to Main application
Helpkit::Application.routes.draw do
  namespace :cmdb do
    get '/contracts/filter/:filter_name' => 'contracts#index', as: :contract_filter_default

    resources :contracts do
      collection do
        get :filterable_fields
        post :render_dynamic_fields
        delete :remove_resource_data
      end
      member do
        get :renew, action: :renew_contract
        get :extend, action: :extend_contract
        get :docusign_loader
        post :edit_envelope
        post :void_esign
        post :initiate_esign
        put :submit_for_approval
        put :approve
        put :reject
        put :cancel
        get :list_activities
        get :list_assets
        put :attach_ci
        get :reject_comments
        delete :detach_item_from_module
        patch :attach_file
        get :list_history
        put :approve_renewal
        post :submit_for_renewal
        put :reject_renewal
        get :reject_renewal_comments
      end
    end

    resources :contract_types, only: [:index, :destroy] do
      get :check_name_availability, on: :collection
    end

    resources :contract_type_fields, only: [:new, :edit, :update]
  end

  #contract export
  post 'contract_export/export_csv' => 'contract_export#export_csv'
end
