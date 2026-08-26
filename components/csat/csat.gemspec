# Describe your gem and declare its dependencies:
Gem::Specification.new do |s|
  s.name        = 'csat'
  s.version     = '0.0.1'
  s.authors     = ['Manish Kumar']
  s.email       = ['manish.kumar@freshworks.com']
  s.homepage    = 'https://github.com/freshdesk/itildesk/components/survey_serv'
  s.summary     = 'SurveyServ Integration Gem'
  s.description = "SurveyServ Integration Gem provides a seamless connection between Ruby application and the SurveyServ platform. This gem simplifies the process of interacting with SurveyServ's API, enabling you to easily manage surveys, collect responses, and analyze data directly from your application"
  s.license     = 'MIT'

  s.files = Dir["{app,config,lib}/**/*"]
  s.test_files = Dir["{test,spec}/**/*"]

  s.add_dependency "rails", ">= 5.2.7.1"
end
