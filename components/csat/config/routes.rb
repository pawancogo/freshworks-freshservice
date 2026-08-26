# frozen_string_literal: true

WORKSPACE_SCOPE = '/ws/:workspace_id'

Csat::Engine.routes.draw do
  survey_token_routes = proc do
    resources :csat, controller: 'survey_token', only: [] do
      collection do
        get :token
      end
    end
  end

  risk_token_routes = proc do
    resources :risk, controller: 'risk_token', only: [] do
      collection do
        get :token
      end
    end
  end

  survey_serv_private_routes = proc do
    get 'csat/contacts/search' => 'survey_contacts#api_search'
    get 'csat/contacts/:id' => 'survey_contacts#show'
    get 'csat/contacts' => 'survey_contacts#index'
    get 'csat/contacts-count' => 'survey_contacts#count'
    post 'csat/identify-contact' => 'survey_contacts#identify_contact'
    post 'csat/bulk-contacts' => 'survey_contacts#bulk_contacts'
  end

  survey_routes = proc do
    resources :satisfaction_surveys, path: 'satisfaction-surveys', controller: 'surveys', only: [:index, :show] do
      collection do
        get :search
        get :placeholders
        get :count
      end
      member do
        get :'email-embed'
        put :'upload-images'
      end
    end
  end

  private_routes_for(survey_serv_private_routes)

  survey_trigger_routes = proc do
    resources :survey_triggers, path: 'survey-triggers', controller: 'survey_triggers', only: [:index, :create, :show, :update, :destroy] do
      patch 'delete-channels', on: :collection
      patch 'quick-assign', on: :member
      patch 'reorder', on: :collection
      get 'reply-template', on: :collection
    end
  end
  private_routes_for(survey_trigger_routes, scope: WORKSPACE_SCOPE)

  constraints Workspace::Path::WebPath.new do
    private_routes_for(survey_routes, { scope: WORKSPACE_SCOPE })
  end

  constraints Workspace::Path::WebPath.new do
    private_routes_for(survey_token_routes, { scope: WORKSPACE_SCOPE })
  end

  constraints Workspace::Path::WebPath.new do
    private_routes_for(risk_token_routes, { scope: WORKSPACE_SCOPE })
  end
end
