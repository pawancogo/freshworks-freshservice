# Describe your gem and declare its dependencies:
Gem::Specification.new do |s|
  s.name        = "devops_platform"
  s.version     = '0.0.1'
  s.authors     = ["Francis Moses"]
  s.email       = ["francis.moses@freshworks.com"]
  s.homepage    = "https://github.com/freshdesk/itildesk/components/devops_platform"
  s.summary     = "Devops Platform"
  s.description = "Devops Platform"
  s.license     = "MIT"

  s.files = Dir["{app,config,lib}/**/*"]
  s.test_files = Dir["{test,spec}/**/*"]

  s.add_dependency "rails", ">= 5.2.7.1"
end
