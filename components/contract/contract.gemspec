# Describe your gem and declare its dependencies:
Gem::Specification.new do |s|
  s.name        = "contract"
  s.version     = '0.0.1'
  s.authors     = ["Midhun Thimmapuram"]
  s.email       = ["midhun.thimmapuram@freshworks.com"]
  s.homepage    = "https://github.com/freshdesk/itildesk/tree/prestaging/components/contract"
  s.summary     = "dummy"
  s.description = "dummy"
  s.license     = "MIT"

  s.files = Dir["{app,config,lib}/**/*"]
  s.test_files = Dir["{test,spec}/**/*"]

  s.add_dependency "rails", ">= 4.2.11.3"
end
