# frozen_string_literal: true

XlaScore::Engine.routes.draw do
  xla_routes = proc do
    get  'xla-score-level', to: 'xla_score#score_level'
    put  'xla-score-level', to: 'xla_score#update_score_level'
  end
  private_routes_for(xla_routes)
end
