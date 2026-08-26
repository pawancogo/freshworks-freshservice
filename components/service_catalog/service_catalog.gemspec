# Describe your gem and declare its dependencies:
Gem::Specification.new do |s|
  s.name        = "service_catalog"
  s.version     = '0.0.1'
  s.authors     = ["vaishali"]
  s.email       = ["vaishali.srinivasan@freshworks.com"]
  s.homepage    = "https://github.com/freshdesk/itildesk/components/service_catalog"
  s.summary     = "dummy"
  s.description = "dummy"
  s.license     = "MIT"

  s.files = Dir["{app,config,lib}/**/*"]
  s.test_files = Dir["{test,spec}/**/*"]

  s.add_dependency "rails", ">= 4.2.11.3"
end
