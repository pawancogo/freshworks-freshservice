# Describe your gem and declare its dependencies:
Gem::Specification.new do |s|
  s.name        = "workato"
  s.version     = '0.0.1'
  s.authors     = ["narasimhan srinivasan"]
  s.email       = ["narasimhan.srinivasan@freshworks.com"]
  s.homepage    = "https://github.com/freshdesk/itildesk/components/workato"
  s.summary     = "Workato Integration"
  s.description = "Workato Integration"
  s.license     = "MIT"

  s.files = Dir["{app,config,lib}/**/*"]
  s.test_files = Dir["{test,spec}/**/*"]

  s.add_dependency "rails", ">= 5.2.7.1"
end
