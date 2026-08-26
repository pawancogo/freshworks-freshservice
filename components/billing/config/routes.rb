# frozen_string_literal: true

Billing::Engine.routes.draw do

  billing_routes = proc do
    scope :channel do
      resources :ubx, controller: 'billing/ubx', only: :none, param: :fid_account_id do
        collection do
          post :process_event, constraints: billing_subdomain
          post :create_subscription_failure, controller: 'billing/ubx', constraints: route_constraints
          post :notify_invoice_migrated, constraints: route_constraints
          # Roles and permissions API
          get '/users/:freshid_user_id/access', controller: Ubx::Constants::UBX_VALIDATION, action: 'access', constraints: route_constraints
        end

        # UBX Validation API routes
        member do
          post :valid_subscription_change, controller: Ubx::Constants::UBX_VALIDATION, constraints: route_constraints
          post 'compute-plan-details', controller: Ubx::Constants::UBX_VALIDATION, to: 'compute_plan_details', constraints: route_constraints
          post 'addon/auto_recharge', controller: Ubx::Constants::UBX_VALIDATION, action: 'auto_recharge', constraints: route_constraints
          get :usage, controller: Ubx::Constants::UBX_VALIDATION, constraints: route_constraints
        end
      end
      post 'ubx/billing/authorize_purchase' => 'billing/ubx_validation#valid_non_recurring_addon', as: 'valid_non_recurring_addon', constraints: route_constraints
    end
  end

  subscription_trials_routes = proc do
    resources :subscription_trials, path: 'subscription-trial', controller: 'trial/subscriptions', only: [:create] do
      collection do
        put :cancel
        put 'remove-feature', to: 'trial/subscriptions#remove_feature'
        put 'dismiss-banner', to: 'trial/subscriptions#dismiss_banner'
        post 'contact-support', to: 'trial/subscriptions#contact_support'
      end
    end
  end

  def route_constraints
    Rails.env.staging? ? {} : billing_subdomain
  end

  def billing_subdomain
    { subdomain: AppConfig[:billing_subdomain][PodConfig['CURRENT_POD']] }
  end

  # public_routes_for(billing_routes)
  internal_private_routes_for(billing_routes)
  private_routes_for(subscription_trials_routes)
end
