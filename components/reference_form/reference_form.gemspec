# Describe your gem and declare its dependencies:
Gem::Specification.new do |s|
  s.name        = "reference_form"
  s.version     = '0.0.1'
  s.authors     = ["Midhun Thimmapuram"]
  s.email       = ["midhun.thimmapuram@freshworks.com"]
  s.homepage    = "https://github.com/freshdesk/itildesk/components/reference_form"
  s.summary     = "Reference Form"
  s.description = "To support reference forms (shared fields) for different modules"
  s.license     = "MIT"

  s.files = Dir["{app,config,lib}/**/*"]
  s.test_files = Dir["{test,spec}/**/*"]

  s.add_dependency "rails", ">= 6.1.7.8"
end
