# Describe your gem and declare its dependencies:
Gem::Specification.new do |s|
  s.name        = "dashboard"
  s.version     = '0.0.1'
  s.authors     = ["Dynamites"]
  s.email       = ["dynamites@freshservice.com"]
  s.homepage    = "https://github.com/freshdesk/itildesk/tree/prestaging/components/dashboard"
  s.summary     = "Dashboard API Component"
  s.description = "Dashboard API Component"
  s.license     = "N/A"

  s.files = Dir["{app,config,db,lib}/**/*"]
  s.test_files = Dir["test/**/*"]

  s.add_dependency "rails", ">= 4.2.11.3"
end
