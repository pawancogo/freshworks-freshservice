# frozen_string_literal: true
# Describe your gem and declare its dependencies:
Gem::Specification.new do |s|
  s.name        = "time_off"
  s.version     = '0.0.1'
  s.authors     = ["Narendran Kannan"]
  s.email       = ["narendran.kannan@freshworks.com"]
  s.homepage    = "https://github.com/freshdesk/itildesk/components/time_off"
  s.summary     = "To add time off for users"
  s.description = "This gem is used to add time off for users"
  s.license     = "MIT"

  s.files = Dir["{app,config,lib}/**/*"]
  s.test_files = Dir["{test,spec}/**/*"]

  s.add_dependency "rails", ">= 6.1.7.8"
end
