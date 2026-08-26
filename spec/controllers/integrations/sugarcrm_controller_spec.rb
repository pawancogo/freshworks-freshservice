require 'spec_helper'

RSpec.describe Integrations::SugarcrmController do

	setup :activate_authlogic

before do

    @app_config_options = {"domain" => "https://freshdeskdemo01.demo.sugarcrm.com", "password" => "839ba8d071c895fa34fee16d75c67634",
                             "username" => "admin", "encryptiontype" => "md5","session_id" => "g5fl5dikv2otme2hh3o05taee5"
                          }
    @installed_app_config_options = { :inputs => { 'domain' => "https://freshdeskdemo01.demo.sugarcrm.com",
								                       "username" => "admin",
                                      "password" => "839ba8d071c895fa34fee16d75c67634",
                                      "session_id" => "g5fl5dikv2otme2hh3o05taee5"
                                    } }
    @application = FactoryBot.build(:application, :name => "sugarcrm",
                                    :display_name => "sugarcrm",
                                    :listing_order => 7,
                                    :options => {},
                                    :application_type => "sugarcrm")
      @application.save(validate: false)
    @sugarcrm_installed_app = FactoryBot.build(:installed_application,
        "application_id" => @application.id,
        "account_id" => @account.id,
        "configs" => @installed_app_config_options
      )
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_create).and_return(:true)
    @sugarcrm_installed_app.save!
  end

  before(:each) do
    log_in(@agent)
  end

   it "should return true if session_id is present in DB when check_session_id is called" do
    post :check_session_id, {:controller => "integrations/sugarcrm", :action =>"check_session_id",
                            :app_name => "sugarcrm",
                            :configs => @app_config_options }
    JSON.parse(response.body)["status"].should eql true
  end

   it "should return false if session_id is invalid" do
    post :renew_session_id, {:controller => "integrations/sugarcrm", :action =>"renew_session_id",
                            :app_name => "sugarcrm",
                            :configs => @app_config_options }
    JSON.parse(response.body)["status"].should eql false
  end

  it "should return true if new session_id is created and updated in DB when renew_session_id is called" do
    resp = {}
    resp[:status] = 200
    resp[:text] = {"id" => "1"}.to_json
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_update).and_return(:true)
    allow_any_instance_of(HttpRequestProxy).to receive(:fetch_using_req_params).and_return(resp)
    post :renew_session_id, {:controller => "integrations/sugarcrm", :action =>"renew_session_id",
                            :app_name => "sugarcrm",
                            :configs => @app_config_options }
    updated_app = Integrations::InstalledApplication.find_by(id: @sugarcrm_installed_app.id)
    updated_app.configs[:inputs]["session_id"].should eql "1"
  end


  it "should return error when sugarcrm responded without any session id" do
    resp = {}
    resp[:status] = 200
    allow_any_instance_of(HttpRequestProxy).to receive(:fetch_using_req_params).and_return(resp)
    post :renew_session_id, {:controller => "integrations/sugarcrm", :action =>"renew_session_id",
                            :app_name => "sugarcrm",
                            :configs => @app_config_options }
    JSON.parse(response.body)["status"].should eql false
  end
end
