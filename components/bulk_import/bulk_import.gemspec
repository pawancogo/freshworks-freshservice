Gem::Specification.new do |spec|
  spec.name        = "bulk_import"
  spec.version     = "0.1.0"
  spec.authors     = ["FreshService Team"]
  spec.email       = ["engineering@freshservice.com"]
  spec.summary     = "Bulk import functionality across FreshService components"
  spec.description = "Bulk import concerns, utilities and helpers for FreshService components"
  spec.files = Dir["{app,config,lib}/**/*", "README.md"]
  spec.add_dependency "rails", ">= 6.1.7.8"
end