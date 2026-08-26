# frozen_string_literal: true

UserFeedback::Engine.routes.draw do

  private_routes_for(proc {
    get '/feedback', to: 'feedback#show'
    post '/feedback', to: 'feedback#create'
    post '/freddy-feedback', to: 'freddy_feedback#create'
  }, {
    scope: '/'
  })

end
