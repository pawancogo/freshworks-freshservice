# Describe your gem and declare its dependencies:
Gem::Specification.new do |s|
  s.name        = "instance_management"
  s.version     = '0.0.1'
  s.authors     = ["AnupamaKumari"]
  s.email       = ["anupama.kumari@freshworks.com"]
  s.homepage    = "https://github.com/freshdesk/itildesk/components/instance_management"
  s.summary     = "Cloned instances feature"
  s.description = "Get clone account to test debug sync configurations."
  s.license     = "MIT"

  s.files = Dir["{app,config,lib}/**/*"]
  s.test_files = Dir["{test,spec}/**/*"]

  s.add_dependency "rails", ">= 5.2.7.1"
end
