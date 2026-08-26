require 'spec_helper'
describe Support::Integrations::UserCredentialsController do
  include IntegrationsHelper

  setup :activate_authlogic

  before do
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_create).and_return(:true)
    @account = create_test_account
    @user = add_new_user(@account, active: 1)
    @app_name = 'google_calendar'
    create_installed_applications({ :configs => { :inputs => {} }, :account_id => @account.id, :application_name => @app_name})
  end

  before(:each) do
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_create).and_return(:true)
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_update).and_return(:true)
    log_in(@user)
  end

  describe "GET #oauth_install" do
    it "should oauth install" do 
      config_params = '{"app_name":"google_calendar","refresh_token":"dummytoken","oauth_token":"dummytoken"}'
      key_options = { :account_id => @account.id, :provider => 'google_calendar'}
      key_spec = Redis::KeySpec.new(Redis::RedisKeys::APPS_AUTH_REDIRECT_OAUTH, key_options)
      kv_store = Redis::KeyValueStore.new(key_spec, config_params, {:group => :integration}).set_key
      post :oauth_install, params: {app_name: "google_calendar"}
      response.should redirect_to root_path
    end

    it "should handle exeception" do
      allow_any_instance_of(Redis::KeyValueStore).to receive(:get_key).and_raise('Exception')
      post :oauth_install, params: {app_name: "invalid"}
      response.should redirect_to root_path
    end
  end

  describe "GET #refresh_access_token" do
    it "should refresh access token" do
      allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_delete).and_return(:true)
      allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_create).and_return(:true)
      @account.installed_applications.with_name("box").destroy_all
      old_token = Faker::Lorem.words(number: 4).join("-")
      user_credential = create_user_credentials({user_id: @user.id, auth_info: { 'refresh_token' => 'dummytoken',
                        'oauth_token' => old_token,
                        email: @user.email}, account_id: @account.id, application_name: 'box', configs: { inputs: {} }, application_name: 'box'})
      new_token = Faker::Lorem.words(number: 4).join("-")
      allow_any_instance_of(Support::Integrations::UserCredentialsController).to receive(:get_oauth2_access_token).and_return(OAuth2::AccessToken.new({}, new_token))
      get :refresh_access_token, params: {app_name: "box"}
      user_credential.reload
      user_credential.auth_info["oauth_token"].should eql new_token
      expect(response).to be_successful
      JSON.parse(response.body)["access_token"].should eql new_token
    end

    it "should handle exeception" do
      allow_any_instance_of(Integrations::Application).to receive(:find_by_name).and_raise('Exception')
      get :refresh_access_token, params: {app_name: "invalid"}
      JSON.parse(response.body)["error"] =~ /Error getting access token/
    end
  end

end
