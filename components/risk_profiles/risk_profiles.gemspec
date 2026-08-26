# frozen_string_literal: true

$LOAD_PATH.push File.expand_path('lib', __dir__)

Gem::Specification.new do |s|
  s.name        = 'risk_profiles'
  s.version     = '0.0.1'
  s.authors     = ['Freshworks']
  s.email       = ['support@freshservice.com']
  s.homepage    = ''
  s.summary     = 'Change Risk Assessment module for ITILDesk'
  s.description = 'Provides risk assessment functionality for change management'
  s.license     = 'MIT'

  s.files = Dir['{app,config,db,lib}/**/*', 'Rakefile']

  s.add_dependency 'rails', '>= 7.0'
end
