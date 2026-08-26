# frozen_string_literal: true

require_relative 'freshdesk_spec'

class FreshserviceSpec < FreshdeskSpec

		ProblemTests = ["spec/controllers/itil/problem*_spec.rb"]
		ChangeTests = ["spec/controllers/itil/change*_spec.rb"]
		ReleaseTests = ["spec/controllers/itil/release*_spec.rb"]
		ItilOtherTests = ["spec/controllers/itil/departments_controller_spec.rb"]
		AssetTests = []

		ItilTests = [ProblemTests, ChangeTests, ReleaseTests, ItilOtherTests]
		ItilTests.flatten!.uniq!

		CmdbOtherTests = [ "spec/controllers/cmdb/**/*.rb" ]

		CmdbTests = [AssetTests, CmdbOtherTests]
		CmdbTests.flatten!.uniq!

		UnitTests = [ APITests, BillingTests, EmailTests, FunctionalTests,
              HelpdeskTests, IntegrationTests, MiddlewareSpecs, MobileAppTests, ModelTests,
              XssTests, ItilTests, CmdbTests]
		UnitTests.flatten!.uniq!

		AllTests = [ UnitTests,ModelTests,EmailTests, IntegrationTests, ItilTests, CmdbTests]

		AllTests.flatten!.uniq!

	  def self.namespace_tasks
	  	super.merge( {
	  			:cmdb => { :tasks => [
	        		{ :assets => { :description => "Running all asset tests", :files => AssetTests} },
	        		{ :others => { :description => "Running all other cmdb tests",  :files => CmdbOtherTests} },
	        		{ :all => { :description => "Running all cmdb tests", :files => CmdbTests } } ] },
	        	:itil => { :tasks => [
	        		{ :problem => { :description => "Running all problem tests", :files => ProblemTests} },
	        		{ :change => { :description => "Running all change tests",  :files => ChangeTests} },
	        		{ :release => { :description => "Running all release tests", :files => ReleaseTests} },
	        		{ :itil_others => { :description => "Running all other itil tests", :files => ItilOtherTests} },
	        		{ :all => { :description => "Running all itil tests", :files => ItilTests } } ] }
	  		} )
	  end

	  def self.tasks
	  	super
	  end
end
