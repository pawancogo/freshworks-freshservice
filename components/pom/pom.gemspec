# Describe your gem and declare its dependencies:
Gem::Specification.new do |s|
  s.name        = "pom"
  s.version     = '0.0.1'
  s.authors     = ["Hydra"]
  s.email       = ["hydra@freshworks.com"]
  s.homepage    = "https://github.com/freshdesk/itildesk/pom"
  s.summary     = "dummy"
  s.description = "dummy"
  s.license     = "MIT"

  s.files = Dir["{app,config,lib}/**/*"]
  s.test_files = Dir["test/**/*"]

  s.add_dependency "rails", ">= 4.2.11.3"
end
