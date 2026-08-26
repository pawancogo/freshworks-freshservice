# frozen_string_literal: true
# Describe your gem and declare its dependencies:

Gem::Specification.new do |s|
	s.name        = "onboarding"
	s.version     = '0.0.1'
	s.authors     = ["SuprajaDinakaran"]
	s.email       = ["supraja.dinakaran@freshworks.com"]
	s.homepage    = "https://github.com/freshdesk/itildesk/components/onboarding"
	s.summary     = "Employee Onboarding"
	s.description = "Employee Onboarding"
	s.license     = "MIT"

	s.files = Dir["{app,config,lib}/**/*"]
	s.test_files = Dir["{test,spec}/**/*"]

	s.add_dependency "rails", ">= 5.2.7.1"
end
