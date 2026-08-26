# frozen_string_literal: true

SkillCore::Engine.routes.draw do
  skillsets_routes = proc do
    resources :skillsets, controller: 'skillsets', only: [:index, :show, :create, :update, :destroy], defaults: { format: :json }, constraints: FreshserviceSdk::Msp::RoutingConstraint.new(mode: :itsm) do
      member do
        patch :archive
        patch :restore
      end
      collection do
        get :presets
        post :discard
        post :publish
        get :changes
      end
    end
  end

  skillset_config_routes = proc do
    resource :skillset_config, path: 'skillset-configs', controller: 'skillset_configs', only: [:show], defaults: { format: :json }
  end

  agent_skills_routes = proc do
    resources :agent_skills, controller: 'agent_skills', path: 'skills/agent-skills', only: [], defaults: { format: :json } do
      collection do
        put :associate, path: '/associate'
        put :dissociate, path: '/dissociate'
        put :disable, path: '/disable'
        put :enable, path: '/enable'
        put :update, path: '/update'
        get :index, path: '/'
      end
    end
  end

  skills_routes = proc do
    resources :skills, only: [], defaults: { format: :json } do
      collection do
        get :index, path: '/'
      end
    end
  end

  private_routes_for(skillsets_routes, { scope: '/ws/:workspace_id' })
  private_routes_for(skillset_config_routes, { scope: '/ws/:workspace_id' })
  private_routes_for(agent_skills_routes)
  private_routes_for(skills_routes)
end
