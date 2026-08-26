# frozen_string_literal: true
# Describe your gem and declare its dependencies:
Gem::Specification.new do |s|
  s.name        = "journeys"
  s.version     = '0.0.1'
  s.authors     = ["Arvind kumar rao"]
  s.email       = ["arvindkumar.rao@freshworks.com"]
  s.homepage    = "https://github.com/freshdesk/itildesk/journeys"
  s.summary     = "Journey Service"
  s.description = "Journey Service"
  s.license     = "NA"

  s.files = Dir["{app,config,lib}/**/*"]
  s.test_files = Dir["{test,spec}/**/*"]

  s.add_dependency "rails", ">= 4.2.11.3"
end
