# frozen_string_literal: true

ItilWebhook::Engine.routes.draw do

  webhook_routes = proc do
    resources :webhooks, controller: 'webhooks',
              only: [:create, :show, :index, :destroy] do
    end
  end

  public_routes_for(webhook_routes)
end
