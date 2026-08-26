# Describe your gem and declare its dependencies:
Gem::Specification.new do |s|
  s.name        = "dynamic_ui"
  s.version     = '0.0.1'
  s.authors     = ["Sandeep Kumar"]
  s.email       = ["naga.sandeepkumar@freshworks.com"]
  s.homepage    = "https://github.com/freshdesk/itildesk/components/dynamic_ui"
  s.summary     = "Dynamic UI"
  s.description = "Dynamic UI"
  s.license     = "MIT"

  s.files = Dir["{app,config,lib}/**/*"]
  s.test_files = Dir["{test,spec}/**/*"]

  s.add_dependency "rails", ">= 7.0.10"
end
