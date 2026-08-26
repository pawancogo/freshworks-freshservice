# frozen_string_literal: true
# Describe your gem and declare its dependencies:
Gem::Specification.new do |s|
  s.name        = 'user_feedback'
  s.version     = '0.0.1'
  s.authors     = ['ShireeshaKallamadi']
  s.email       = ['shireesha.kallamadi@freshworks.com']
  s.homepage    = 'https://github.com/freshdesk/itildesk/components/user_feedback'
  s.summary     = 'User Feedback'
  s.description = 'User Feedback'
  s.license     = 'MIT'

  s.files = Dir['{app,config,lib}/**/*']
  s.test_files = Dir['{test,spec}/**/*']

  s.add_dependency 'rails', '>= 6.1.7.8'
end
