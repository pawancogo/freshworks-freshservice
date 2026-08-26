# frozen_string_literal: true

Gem::Specification.new do |s|
  s.name        = 'xla_score'
  s.version     = '0.0.1'
  s.authors     = ['ITILDesk']
  s.summary     = 'XLA score computation for policy action_data'
  s.description = 'Computes ticket XLA scores from entity metrics and XLA policy action_data'
  s.license     = 'MIT'

  s.files = Dir['{app,lib}/**/*']
  s.require_paths = ['lib']

  s.add_dependency 'rails', '>= 6.1.7.8'
end
