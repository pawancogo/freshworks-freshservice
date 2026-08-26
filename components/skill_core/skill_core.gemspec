Gem::Specification.new do |s|
  s.name        = "skill_core"
  s.version     = '0.0.1'
  s.authors     = ["Himanshu Negi"]
  s.email       = ["himanshu.negi@freshworks.com"]
  s.homepage    = "https://github.com/freshdesk/itildesk/components/skill_core"
  s.summary     = "Skill Core"
  s.description = "Skill Core component for managing skills in the application."
  s.license     = "MIT"

  s.files = Dir["{app,config,lib}/**/*"]
  s.test_files = Dir["{test,spec}/**/*"]

  s.add_dependency "rails", ">= 6.1.7.8"
end
