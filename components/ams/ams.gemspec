# Describe your gem and declare its dependencies:
Gem::Specification.new do |s|
  s.name        = "ams"
  s.version     = '0.0.1'
  s.authors     = ["Ritikesh G"]
  s.email       = ["ritikesh.ganpathraj@freshworks.com"]
  s.homepage    = "https://github.com/freshdesk/itildesk/ams"
  s.summary     = "Alert Management Component"
  s.description = "Alert Management Component"
  s.license     = "NA"

  s.files = Dir["{app,config,lib}/**/*"]
  s.test_files = Dir["{test,spec}/**/*"]

  s.add_dependency "rails", ">= 4.2.11.3"
end