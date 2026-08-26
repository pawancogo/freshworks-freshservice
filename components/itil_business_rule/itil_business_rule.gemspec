# frozen_string_literal: true
# Describe your gem and declare its dependencies:
Gem::Specification.new do |s|
  s.name        = 'itil_business_rule'
  s.version     = '0.0.1'
  s.authors     = ['Sriram T.M']
  s.email       = ['sriram.muralishankar@freshworks.com']
  s.homepage    = 'https://github.com/freshdesk/itildesk/components/itil_business_rule'
  s.summary     = 'dummy'
  s.description = 'dummy'
  s.license     = 'MIT'

  s.files = Dir['{app,config,lib}/**/*']
  s.test_files = Dir['{test,spec}/**/*']

  s.add_dependency 'rails', '>= 6.1.7.8'
end
