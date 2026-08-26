# frozen_string_literal: true

Ocs::Engine.routes.draw do
  ocs_routes = proc do
    namespace :users do
      get 'export-agents'
      get 'export-requesters'
      put 'bulk-update'
    end
  end

  internal_channel_routes = proc do
    # need to move to cleaner channel/ocs paths to remove the route hack.
    namespace :channel, path: 'channel/internal/ocs' do
      resources :tickets, only: [] do
        member do
          put :acknowledge
          put :resolve
          post :'notify-slack'
          put :'process-slack'
          put :'assign-agent'
          post :'notify-teams'
          put :'process-teams'
        end
      end
      scope 'ws/:workspace_id', constraints: { workspace_id: /[0-9]+/ } do
        resources :email_templates, only: [:show], constraints: { notification_type: /[0-9]+/ }, path: 'email-templates', param: :notification_type
      end

      get '/users/:user_id/claims', to: 'authorization#show', constraints: { user_id: /\d+/ }, as: 'user_claims'
    end
  end

  # internal_private_routes_for uses namespace as scope
  internal_private_routes_for(internal_channel_routes)

  # if we namespace these to ocs, calls will go directly to oncall microservice
  private_routes_for(ocs_routes, {
    scope: '/ocs'
  })
end
