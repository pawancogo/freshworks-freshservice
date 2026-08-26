# Describe your gem and declare its dependencies:
Gem::Specification.new do |s|
  s.name        = "multi_lingual"
  s.version     = '0.0.1'
  s.authors     = ["Francis Moses"]
  s.email       = ["francis.moses@freshworks.com"]
  s.homepage    = "https://github.com/freshdesk/itildesk/components/multi_lingual"
  s.summary     = "Multi Lingual"
  s.description = "To support multi language support for FS modules"
  s.license     = "MIT"

  s.files = Dir["{app,config,lib}/**/*"]
  s.test_files = Dir["{test,spec}/**/*"]

  s.add_dependency "rails", ">= 5.2.7.1"
end
