# frozen_string_literal: true

Gem::Specification.new do |s|
  s.name        = "workflow_service"
  s.version     = '0.0.1'
  s.authors     = ["Narendran"]
  s.email       = ["narendran.velmurugan@freshworks.com"]
  s.homepage    = "https://github.com/freshdesk/itildesk/components/workflow_service"
  s.summary     = "Workflow Service Component"
  s.description = "Workflow Service Component"
  s.license     = "NA"

  s.files = Dir["{app,config,lib}/**/*"]
  s.test_files = Dir["{test,spec}/**/*"]

  s.add_dependency "rails", ">= 5.2.7.1"
end
