# frozen_string_literal: true

DevopsPlatform::Engine.routes.draw do

  devops_platform_routes = proc do
    # resources :devops_platforms
  end

  public_routes_for(devops_platform_routes, {
    scope: '/devops_platforms'
  })
  private_routes_for(devops_platform_routes, {
    scope: '/devops_platforms'
  })

end
