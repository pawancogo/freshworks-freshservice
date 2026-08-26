# frozen_string_literal: true

ReferenceForm::Engine.routes.draw do

  reference_form_routes = proc do
    # resources :reference_forms
  end

  public_routes_for(reference_form_routes, {
    scope: '/reference_forms'
  })
  private_routes_for(reference_form_routes, {
    scope: '/reference_forms'
  })

end
