# frozen_string_literal: true
Gem::Specification.new do |s|
  s.name        = 'itil_webhook'
  s.version     = '0.0.1'
  s.authors     = ['Mohnish Singh']
  s.email       = ['mohnish.singh@freshworks.com']
  s.homepage    = 'https://github.com/freshdesk/itildesk/components/webhook'
  s.summary     = 'Webhook component allows our customer to listen for a event in Freshservice'
  s.description = 'Webhook component allows our customer to listen for a event in Freshservice'
  s.license     = 'MIT'

  s.files = Dir['{app,config,lib}/**/*']
  s.test_files = Dir['{test,spec}/**/*']

  s.add_dependency 'rails', '>= 5.2.7.1'
end
