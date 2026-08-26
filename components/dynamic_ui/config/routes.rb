# frozen_string_literal: true

DynamicUi::Engine.routes.draw do

  dynamic_ui_routes = proc do
    resources :preferences, param: :module_type, only: [:show, :update, :destroy]
  end

  private_routes_for(dynamic_ui_routes, {
    scope: '/dynamic_ui'
  })
end
