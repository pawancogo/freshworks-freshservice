require 'spec_helper'

RSpec.describe Helpdesk::CloudFilesController do
	setup :activate_authlogic

	before(:each) do
		log_in(@agent)
	end

	it "should create a cloud attachment" do
		application_id = Integrations::Application.find_by(name: 'dropbox').id
		post :create, params: { :helpdesk_cloud_file => { url: "Test URL",
					                            account_id: @account.id,
					                            application_id:  application_id}}
		response.should be_redirect
		@account.cloud_files.where(url: "Test URL", application_id: application_id).last.should_not be_nil
		response.body.should =~ /You are being/
		response.body.should =~ /redirected/
	end
end