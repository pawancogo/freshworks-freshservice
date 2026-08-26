# frozen_string_literal: true

Offboarding::Engine.routes.draw do

  offboarding_routes = proc do
  end

  offboarding_private_routes = proc do
    # resources :offboardings
    resource :initiator_form, only: [:show, :update] do
      resources :actors, controller: 'initiator_forms/actors', only: [:index, :show, :create, :update, :destroy]
    end

    resource :asset_form, only: [] do
      resources :actors, controller: 'asset_forms/actors', only: [:index, :show, :create, :update, :destroy]
    end

    resource :software_form, only: [] do
      resources :actors, controller: 'software_forms/actors', only: [:index, :show, :create, :update, :destroy]
    end

    resources :"templates", only: [:index, :create, :new, :update, :destroy, :edit]

    resource :approvals, only: [:show, :update]
  end

  private_routes_for(offboarding_private_routes, {
    scope: '/offboarding'
  })

end

Offboarding::Engine.routes.draw do

  support_private_routes = proc do
    get 'offboarding/softwares' => '/support/offboarding#softwares'
    post 'offboarding/assets' => '/support/offboarding#assets'
  end

  private_offboarding_requests_routes = proc do
    resources :offboarding_requests, path: '/offboarding_requests', controller: :requests, only: [:index] do
      collection do
        put :set_view_preference
        post :'cancel_multiple'
        post :'close_multiple'
      end
      member do
        post :send_reminder
        put :cancel
        put :close
      end
    end
    get 'offboarding_request_form_fields' => 'requests#api_form_fields'
  end

  private_offboarding_header_routes = proc do
    resources :offboarding_requests, only: [] do
      collection do
        post :headers, to: 'personalised_columns_views#save'
        get :headers, to: 'personalised_columns_views#show'
      end
    end
  end

  private_offboarding_filter_routes = proc do
    resources :offboarding_requests, path: '/offboarding_request_filters', controller: 'request_filters', only: [:create, :show, :index, :destroy] do
      member do
        put :update
        patch :update
        put :star
        put :unstar
      end
    end
  end

  public_offboarding_requests_routes = proc do
    scope :offboarding_requests, defaults: { version: 'v2', format: 'json' }, constraints: { format: /(json|$^)/ } do
      resources :requests, only: [:index, :create, :show] , path: '', controller: 'api/requests' do
        collection do
          get :form
        end
        member do
          get :tickets
        end
      end
    end
  end

  private_routes_for(private_offboarding_header_routes)
  private_routes_for(private_offboarding_requests_routes)
  private_routes_for(private_offboarding_filter_routes)
  public_routes_for(public_offboarding_requests_routes)

  private_routes_for(support_private_routes, {
    scope: '/support'
  })
end

Helpkit::Application.routes.draw do
  namespace :support do
    resources :offboarding, path: 'employee_offboarding', only: [:index, :new, :create, :show, :update] do
      collection do
        get :fetch_requests
      end
      member do
        get :get_details
        put :submit_response
        put :cancel
        put :send_reminder
      end
    end
  end
end
