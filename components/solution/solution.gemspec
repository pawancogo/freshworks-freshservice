# Describe your gem and declare its dependencies:
Gem::Specification.new do |s|
  s.name        = "solution"
  s.version     = '0.0.1'
  s.authors     = ["Ritikesh G"]
  s.email       = ["ritikesh@freshworks.com"]
  s.homepage    = "https://github.com/freshdesk/itildesk/solution"
  s.summary     = "dummy"
  s.description = "dummy"
  s.license     = "MIT"

  s.files = Dir["{app,config,lib}/**/*"]
  s.test_files = Dir["test/**/*"]

  s.add_dependency "rails", ">= 4.2.11.3"
end
