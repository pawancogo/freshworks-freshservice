Gem::Specification.new do |spec|
  spec.name        = "itam"
  spec.version     = '0.1.1'
  spec.authors     = ["Rajat Purwar"]
  spec.email       = ["rajat.purwar@freshworks.com"]
  spec.homepage    = "https://github.com/freshdesk/itildesk/components/itam"
  spec.summary     = "Itam."
  spec.description = "Itam CI Integration Gem provides a seamless connection between the Freshservice Ruby application and the Device42 platform. This gem simplifies interacting with Device42's API, enabling you to easily manage devices, collect responses, and analyze data directly from your application."
  spec.license     = "MIT"
  spec.files = Dir["{app,config,lib}/**/*"]
  spec.test_files = Dir['{test,spec}/**/*']
  spec.add_dependency "rails", ">= 6.1.7.8"
end
