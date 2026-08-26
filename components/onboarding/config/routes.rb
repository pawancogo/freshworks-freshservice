# frozen_string_literal: true

Onboarding::Engine.routes.draw do

  private_onboarding_routes = proc do
    resources :onboarding_requests, path: '/onboarding_requests', controller: :requests, only: [:index] do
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
    get 'onboarding_request_form_fields' => 'requests#api_form_fields'
  end

  private_onboarding_header_routes = proc do
    resources :onboarding_requests, only: [] do
      collection do
        post :headers, to: 'personalised_columns_views#save'
        get :headers, to: 'personalised_columns_views#show'
      end
    end
  end

  private_onboarding_filter_routes = proc do
    resources :onboarding_requests, path: '/onboarding_request_filters', controller: 'request_filters', only: [:create, :show, :index, :destroy] do
      member do
        put :update
        patch :update
        put :star
        put :unstar
      end
    end
  end

  private_routes_for(private_onboarding_routes)
  private_routes_for(private_onboarding_header_routes)
  private_routes_for(private_onboarding_filter_routes)
end
