# Describe your gem and declare its dependencies:
Gem::Specification.new do |s|
  s.name        = "intelligent_assignment"
  s.version     = '0.0.1'
  s.authors     = ["Sreenidhi"]
  s.email       = ["sreenidhi.mn@freshworks.com"]
  s.homepage    = "https://github.com/freshdesk/itildesk/components/intelligent_assignment"
  s.summary     = "Intelligent Assignment"
  s.description = "Intelligent Assignment"
  s.license     = "MIT"

  s.files = Dir["{app,config,lib}/**/*"]
  s.test_files = Dir["{test,spec}/**/*"]

  s.add_dependency "rails", ">= 6.1.7.8"
end
