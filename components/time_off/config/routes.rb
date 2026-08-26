# frozen_string_literal: true

TimeOff::Engine.routes.draw do

  time_off_routes = proc do
    resources :requests, only: %i[index show create update destroy]
  end

  private_routes_for(time_off_routes, {
    scope: 'time-off/'
  })

end
