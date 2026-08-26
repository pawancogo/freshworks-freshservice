Helpkit::Application.routes.draw do
  api_routes = proc do
    resources :jobs, controller: 'async_api_jobs', only: :show
  end

  d42_channel_routes = proc do
    resources :jobs, controller: 'channel/device42/api_jobs', only: :show
  end

  internal_private_routes_for(d42_channel_routes, namespace: 'channel/device42')

  scope '/api', defaults: { version: 'v2', format: 'json' }, constraints: { format: /(json|$^)/ } do
    scope '/v2', &api_routes # "/api/v2/.."
    scope '/_', defaults: { version: 'private', format: 'json' }, constraints: { format: /(json|$^)/ } , &api_routes # "/api/_/.."
    constraints ApiConstraints.new(version: 2), &api_routes # "/api/.." with Accept Header
    scope '', &api_routes
  end
end
