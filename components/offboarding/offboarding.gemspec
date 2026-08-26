# Describe your gem and declare its dependencies:
Gem::Specification.new do |s|
  s.name        = "offboarding"
  s.version     = '0.0.1'
  s.authors     = ["Niranjanan Harimohan"]
  s.email       = ["niranjanan.harimohan@freshworks.com"]
  s.homepage    = "https://github.com/freshdesk/itildesk/components/offboarding"
  s.summary     = "Offboarding is initialized as a component is initialized for employee offboarding and can be leveraged for other offboarding cases in future eg: vendor offboarding...etc"
  s.description = "Employee Offboarding component is onboarded as new admin module in freshservice"
  s.license     = "MIT"

  s.files = Dir["{app,config,lib}/**/*"]
  s.test_files = Dir["{test,spec}/**/*"]

  s.add_dependency "rails", ">= 4.2.11.3"
end