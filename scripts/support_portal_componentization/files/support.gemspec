# Describe your gem and declare its dependencies:
Gem::Specification.new do |s|
  s.name        = "support"
  s.version     = '0.0.1'
  s.authors     = ["Surya"]
  s.email       = ["gnanasuriyan.gnanaoli@freshworks.com"]
  s.homepage    = "https://github.com/freshdesk/itildesk/components/support"
  s.summary     = "Support portal"
  s.description = "Support Portal V1, V2, Conversational portal"
  s.license     = "MIT"

  s.files = Dir["{app,config,lib}/**/*"]
  s.test_files = Dir["{spec}/**/*"]

  s.add_dependency "rails", ">= 5.2.7.1"
end