# frozen_string_literal: true

ServiceBot::Engine.routes.draw do
  service_bot_message_routes = proc do
    resources :channel, only: [] do
      member do
        post :message, controller: 'channel/message', constraints: { id: /slack|msteams|zoom/ }
      end
      collection do
        post :message, to: 'channel/message#message'
        post 'service_bot/:id/experience', to: 'channel/experience#create', constraints: { id: /slack|msteams|gchat/ }
      end
    end
  end

  portal_routes = proc do
    scope 'va' do
      post 'message', to: 'portal#message'
      post 'experience', to: 'portal#experience'
      post 'rts-config', to: 'portal#rts_config'
    end
  end
  private_routes_for(portal_routes)

  msteams_routes = proc do
    resource :msteams, only: [:update, :show], controller: 'msteams', path: 'msteams'
  end
  private_routes_for(msteams_routes)

  service_bot_routes = proc do
    resource :slack, only: [:update, :show, :destroy], controller: 'slack', path: 'slack' do
      collection do
        get :workspaces
      end
    end
    resource :gchat, only: [:update, :show, :destroy], controller: 'gchat', path: 'gchat'
  end
  private_routes_for(service_bot_routes)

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

  intent_route = proc do
    post 'service_bot/freddy/intent' => 'channel/freddy/intents#create'
  end

  a3_user_fields_route = proc do
    get 'service_bot/ai-agent/user-fields' => 'channel/a3/user_fields#index'
  end

  ai_agents_routes = proc do
    namespace :ai_agents, path: 'ai-agents' do
      scope ':resource_scope/:resource_name',
        constraints: { resource_scope: /solutions|service/, resource_name: /categories/ },
        defaults: { resource_name: 'categories' } do
          get '', action: :index, controller: 'ai_agent', as: nil
        end
    end
  end

  ai_agent_callback_route = proc do
    post 'service_bot/ai-agent/callback' => 'channel/a3/intents#create'
  end

  ai_agent_deploy_routes = proc do
    scope 'ai-agent' do
      scope 'deploy/chat' do
        get 'channels', to: 'channel/ai_agent/base#channels'
        get 'channels/users', to: 'channel/ai_agent/base#users'
        get 'channels/:channel_type', to: 'channel/ai_agent/base#channel_instances'
        get 'agents/:agent_id/deployment-state', to: 'channel/ai_agent/base#deployment_state'

        post 'channels/slack/authorize', to: 'channel/ai_agent/slack#authorize'
        post 'channels/ms_teams/authorize', to: 'channel/ai_agent/msteams#oauth_url'

        post 'channels/slack/:instance_id/testing-channel', to: 'channel/ai_agent/slack#create_testing_channel'
        post 'channels/ms_teams/:instance_id/testing-channel', to: 'channel/ai_agent/msteams#create_testing_channel'

        get 'channels/ms_teams/:instance_id/teams', to: 'channel/ai_agent/msteams#teams'

        get 'channels/slack/:instance_id/whitelist', to: 'channel/ai_agent/slack#whitelist_channels'
        post 'channels/slack/:instance_id/whitelist', to: 'channel/ai_agent/slack#update_whitelist'
        get 'channels/slack/:instance_id/whitelist/search', to: 'channel/ai_agent/slack#search_whitelist'
        get 'channels/ms_teams/:instance_id/whitelist', to: 'channel/ai_agent/msteams#whitelist_channels'
        post 'channels/ms_teams/:instance_id/whitelist', to: 'channel/ai_agent/msteams#update_whitelist'
        get 'channels/ms_teams/:instance_id/whitelist/search', to: 'channel/ai_agent/msteams#search_whitelist'
        get 'channels/ms_teams/:instance_id/whitelisted-groups', to: 'channel/ai_agent/msteams#whitelisted_groups'
      end

      scope ':agent_id' do
        draft_path = ':instance_id/draft'

        scope 'support_portal' do
          put draft_path, to: 'channel/ai_agent/support_portal#save_draft'
          post 'deploy', to: 'channel/ai_agent/support_portal#deploy'
          put 'deploy', to: 'channel/ai_agent/support_portal#update_deploy'
          put 'undeploy', to: 'channel/ai_agent/support_portal#undeploy'
        end
        scope 'slack', defaults: { channel: 'SLACK' } do
          put draft_path, to: 'channel/ai_agent/base#save_draft'
          post 'deploy', to: 'channel/ai_agent/base#deploy'
          put 'deploy', to: 'channel/ai_agent/base#update_deploy'
          put 'undeploy', to: 'channel/ai_agent/base#undeploy'
        end
        scope 'ms_teams', defaults: { channel: 'MS_TEAMS' } do
          put draft_path, to: 'channel/ai_agent/base#save_draft'
          post 'deploy', to: 'channel/ai_agent/base#deploy'
          put 'deploy', to: 'channel/ai_agent/base#update_deploy'
          put 'undeploy', to: 'channel/ai_agent/base#undeploy'
        end
      end
    end
  end

  private_routes_for(freshchannel_routes, scope: 'channel')
  internal_private_routes_for(service_bot_routes, namespace: 'channel', version: 'channel')
  internal_private_routes_for(service_bot_message_routes, version: 'channel')
  internal_private_routes_for(show_catalog_item_route, namespace: 'channel', version: 'channel')
  internal_private_routes_for(intent_route, namespace: 'channel', version: 'channel')
  private_routes_for(ai_agents_routes)
  internal_private_routes_for(ai_agent_callback_route, namespace: 'channel', version: 'channel')
  internal_private_routes_for(a3_user_fields_route, namespace: 'channel', version: 'channel')
  internal_private_routes_for(ai_agent_deploy_routes, namespace: 'channel', version: 'channel')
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
      put 'gchat' => 'gchat#update'
      namespace :gchat do
        get :oauth
        get :callback
      end
    end
  end
end
