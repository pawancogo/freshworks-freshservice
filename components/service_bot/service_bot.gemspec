# Describe your gem and declare its dependencies:
Gem::Specification.new do |s|
  s.name        = "service_bot"
  s.version     = '0.0.1'
  s.authors     = ["Rehaan Haider"]
  s.email       = ["rehaan.haider@freshworks.com"]
  s.homepage    = "https://github.com/freshdesk/itildesk/components/service_bot"
  s.summary     = "dummy"
  s.description = "dummy"
  s.license     = "MIT"

  s.files = Dir["{app,config,lib}/**/*"]
  s.test_files = Dir["{test,spec}/**/*"]

  s.add_dependency "rails", ">= 5.2.7.1"
end
