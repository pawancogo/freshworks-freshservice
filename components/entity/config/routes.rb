# frozen_string_literal: true

Entity::Engine.routes.draw do
  entities_routes = proc do
    resources :entities, only: [:index, :show, :create, :update, :destroy], defaults: { format: :json }
  end

  entity_form_fields_routes = proc do
    resources :entity_fields, path: 'entity-fields', controller: :entity_fields, only: :index, defaults: { format: :json }
  end

  entity_views_routes = proc do
    resources :entity_views, path: 'entity-views', controller: :entity_views, only: [], defaults: { format: :json } do
      collection do
        get :headers
      end
    end
  end

  private_routes_for(entities_routes)
  private_routes_for(entity_form_fields_routes)
  private_routes_for(entity_views_routes)
end
