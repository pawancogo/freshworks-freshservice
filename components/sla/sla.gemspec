$:.push File.expand_path("../lib", __FILE__)

Gem::Specification.new do |spec|
  spec.name = "sla"
  spec.version = '0.1.0'
  spec.authors = ["Narendran"]
  spec.email = ["narendran.kannan@freshworks.com"]
  spec.summary = "Summary of SLA"
  spec.description = "Description of SLA."
  spec.test_files = Dir["{spec}/**/*"]
  spec.files = Dir["{app,config,db,lib}/**/*", "README.md"]
  spec.add_dependency "rails", ">= 5.2.7.1"
end
