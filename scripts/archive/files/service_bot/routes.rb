# frozen_string_literal: true

ServiceBot::Engine.routes.draw do
  service_bot_message_routes = proc do
    resources :channel, only: [] do
      member do
        # TODO - To be removed once we fully migrate to new endpoint
        post :message, controller: 'channel/message', constraints: { id: /slack|msteams|zoom/ }
      end
      collection do
        post :message, to: 'channel/message#message'
        post 'service_bot/:id/experience', to: 'channel/experience#create', constraints: { id: /slack|msteams|gchat/ }
      end
    end
  end

  service_bot_routes = proc do
    resources :approvals, controller: 'channel/approvals', only: [:index, :update, :show]
    resources :departments, controller: 'channel/departments', only: [:index]
    resources :agents, controller: 'channel/agents', only: [:index, :show]
    delete ':application', action: :destroy, controller: 'channel/service_bot'
    resources :users, controller: 'channel/users', only: [] do
      collection do
        get :me
      end
    end
    resources :groups, controller: 'channel/groups', only: [:index, :show] do
      collection do
        post :channel_association
      end
    end
  end

  freshchannel_routes = proc do
    resources :freshchannel, controller: 'channel/freshchannel', only: [] do
      collection do
        post :sync
      end
    end
  end

  show_catalog_item_route = proc do
    scope :service_catalog do
      resources :items, controller: 'channel/service_catalog/items', only: [:show]
    end
  end

  private_routes_for(freshchannel_routes, scope: 'channel')
  internal_private_routes_for(service_bot_routes, namespace: 'channel', version: 'channel')
  internal_private_routes_for(service_bot_message_routes, version: 'channel')
  internal_private_routes_for(show_catalog_item_route, namespace: 'channel', version: 'channel')
end

Helpkit::Application.routes.draw do
  constraints(subdomain: AppConfig[:freshchannel][PodConfig['CURRENT_POD']]) do
    scope :answer_bot do
      post '/channel/message' => 'service_bot/channel#message'
    end
  end

  scope :service_bot do
    post '/freddy/intent' => 'freddy/intents#create'
  end

  namespace :integrations do
    namespace :service_bot do
      put 'slack' => 'slack#update'
      namespace :slack do
        get :edit
        get :oauth
        get :callback
      end
      namespace :msteams do
        get :oauth
        get :edit
      end
    end
  end
end
