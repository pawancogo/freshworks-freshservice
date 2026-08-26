# Describe your gem and declare its dependencies:
Gem::Specification.new do |s|
  s.name        = "document_generator"
  s.version     = '0.0.1'
  s.authors     = ["Manovasanth Balasankar"]
  s.email       = ["manovasanth.b@freshworks.com"]
  s.homepage    = "https://github.com/freshdesk/itildesk/components/document_generator"
  s.summary     = "Document Generator component is initialized for document generation and can be used for other modules as well"
  s.description = "Document Generator component is added as new admin module in freshservice"
  s.license     = "NA"

  s.files = Dir["{app,config,lib}/**/*"]
  s.test_files = Dir["{test,spec}/**/*"]

  s.add_dependency "rails", ">= 5.2.7.1"
end
