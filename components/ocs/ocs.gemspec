# Describe your gem and declare its dependencies:
Gem::Specification.new do |s|
  s.name        = "ocs"
  s.version     = '0.0.1'
  s.authors     = ["Ritikesh G"]
  s.email       = ["ritikesh.ganpathraj@freshworks.com"]
  s.homepage    = "https://github.com/freshdesk/itildesk/components/ocs"
  s.summary     = "oncall module"
  s.description = "oncall module"
  s.license     = "MIT"

  s.files = Dir["{app,config,lib}/**/*"]
  s.test_files = Dir["{test,spec}/**/*"]

  s.add_dependency "rails", ">= 4.2.11.3"
  s.add_dependency "oncall"
end
