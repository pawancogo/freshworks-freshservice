require 'spec_helper'

RSpec.describe Integrations::UserCredentialsController do
  include IntegrationsHelper

  setup :activate_authlogic

	before do
		#@account = create_test_account
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_create).and_return(:true)
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_update).and_return(:true)
  	@user = add_test_agent(@account, {role: @account.roles.find_by(name: 'Admin')&.id})
  	@app_name = 'google_calendar'
  	create_installed_applications({ :configs => { :inputs => {} }, :account_id => @account.id, :application_name => @app_name})
  end

  before(:each) do
    log_in(@user)
  end

	it "should oauth install" do 
    config_params = "{\"app_name\":\"google_calendar\",\"refresh_token\":\"dummytoken\",\"oauth_token\":\"dummytoken\"}"
    key_options = { :account_id => @account.id, :provider => 'google_calendar'}
    key_spec = Redis::KeySpec.new(Redis::RedisKeys::APPS_AUTH_REDIRECT_OAUTH, key_options)
    kv_store = Redis::KeyValueStore.new(key_spec, config_params, {:group => :integration}).set_key
		post :oauth_install, params: {'id' => "google_calendar"}
    response.should redirect_to '/integrations/google_calendar/edit'
	end

	it "should create user credentials" do
		post :create, params: {"id" => "google_calendar", "app_name" => "google_calendar", "username" => "freshdesk", "password" => "freshdesk"}
    response.status.should eql 201
	end
end