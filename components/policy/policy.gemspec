# Describe your gem and declare its dependencies:
Gem::Specification.new do |s|
  s.name        = "policy"
  s.version     = '0.0.1'
  s.authors     = ["AuthorName"]
  s.email       = ["firstname.lastname@freshworks.com"]
  s.homepage    = "https://github.com/freshdesk/itildesk/components/policy"
  s.summary     = "Rule Engine Policies"
  s.description = "Common Component for Rule Engine Policies"
  s.license     = "MIT"

  s.files = Dir["{app,config,lib}/**/*"]
  s.test_files = Dir["{test,spec}/**/*"]

  s.add_dependency "rails", ">= 6.1.7.8"
end
