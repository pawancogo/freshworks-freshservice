# Describe your gem and declare its dependencies:
Gem::Specification.new do |s|
  s.name        = "billing"
  s.version     = '0.0.1'
  s.authors     = ["AuthorName"]
  s.email       = ["bhooshiek.narendiran@freshworks.com"]
  s.homepage    = "https://github.com/freshdesk/itildesk/components/billing"
  s.summary     = "dummy"
  s.description = "dummy"
  s.license     = "MIT"

  s.files = Dir["{app,config,lib}/**/*"]
  s.test_files = Dir["{test,spec}/**/*"]

  s.add_dependency "rails", ">= 4.2.11.1"
end