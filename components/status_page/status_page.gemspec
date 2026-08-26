# frozen_string_literal: true

Gem::Specification.new do |s|
  s.name        = "status_page"
  s.version     = '0.0.1'
  s.authors     = ["Geophilus Durairaj", "Subramanya-Murugesan"]
  s.email       = ["geophilus.durairaj@freshworks.com", "subramanya.murugesan@freshworks.com"]
  s.homepage    = "https://github.com/freshdesk/itildesk/components/status_page"
  s.summary     = "Status Page Component"
  s.description = "Status Page Component"
  s.license     = "NA"

  s.files = Dir["{app,config,lib}/**/*"]
  s.test_files = Dir["{spec}/**/*"]

  s.add_dependency "rails", ">= 4.2.11.3"
end
