require 'spec_helper'
RSpec.describe Integrations::CtiAdminController do
	setup :activate_authlogic

	before(:each) do
		allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_create).and_return(:true)
		allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_update).and_return(:true)
		login_admin
	    @application = FactoryBot.build(:application, :name => "cti",
	                                    :display_name => "cti",
	                                    :listing_order => 28,
	                                    :options => {},
	                                    :application_type => "cti")
	    @application.save(validate: false)
	    @installed_application = FactoryBot.build(:installed_application,
	      "application_id" => @application.id,
	      "account_id" => @account.id, 
	      "configs" => { :inputs => {
	        "softfone_enabled" => "1","click_to_dial" => "1" 
	      }}
	    )
	    allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_create).and_return(:true)
	    @installed_application.save
  	end

  	it "should install cti app and redirect to app index page" do
  		params = {
            configs: { cti_iframe_height: '400', cti_iframe_width: '400', cti_iframe_url: 'https://freshworks.com/freshservice/',
                        softfone_enabled: '1'}
  		}
  		put :install_or_update, params: params
  		assigns(:installed_app).configs[:inputs]["cti_iframe_height"].should eql "400"
  		response.should redirect_to "/integrations/applications"
  		flash[:notice].should =~ /App updated successfully./
  	end

  	it "should install cti app and redirect to app index page" do
  		params = {
            configs: { cti_iframe_height: '400', cti_iframe_width: '400', cti_iframe_url: 'freshworks.com/freshservice/',
                        softfone_enabled: '1'}
  		}
  		put :install_or_update, params: params
  		flash[:error].should =~ /Error while updating the app./
  	end

  	it "should render cti settings page" do
  		params = {:configs => { "softfone_enabled" => "1" ,"click_to_dial" => "1" }}
  		get :edit, params: params
  		response.should render_template "integrations/applications/cti_admin_settings"
  	end
end