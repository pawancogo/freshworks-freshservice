# frozen_string_literal: true
# Describe your gem and declare its dependencies:
Gem::Specification.new do |s|
  s.name        = 'communication'
  s.version     = '0.0.1'
  s.authors     = ['Vimal Kumar S']
  s.email       = ['vimalkumar.selvapathy@freshworks.com']
  s.homepage    = 'https://github.com/freshdesk/itildesk/components/communication'
  s.summary     = 'Send Communication across channels.'
  s.description = 'Send Communication across channels.'
  s.license     = 'MIT'

  s.files = Dir['{app,config,lib}/**/*']
  s.test_files = Dir['{test,spec}/**/*']

  s.add_dependency 'rails', '>= 4.2.11.3'
end
