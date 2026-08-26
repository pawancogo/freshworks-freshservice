# Describe your gem and declare its dependencies:
Gem::Specification.new do |s|
  s.name        = "entity"
  s.version     = '0.0.1'
  s.authors     = ["Freshworks"]
  s.email       = ["support@freshworks.com"]
  s.homepage    = "https://github.com/freshdesk/itildesk/components/entity"
  s.summary     = "Entity management for ITILDesk"
  s.description = "Entity (multi-entity) management for ITILDesk"
  s.license     = "MIT"

  s.files = Dir["{app,config,lib}/**/*"]
  s.test_files = Dir["{test,spec}/**/*"]

  s.add_dependency "rails", ">= 4.2.11.3"
end
