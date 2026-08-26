require 'spec_helper'
RSpec.describe Integrations::PagerdutyController do
  include UsersHelper
  include HashUtil

  setup :activate_authlogic

  before do
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_create).and_return(:true)
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_update).and_return(:true)
    @application = FactoryBot.build(:application, :name => "pagerduty",
                                    :display_name => "pagerduty",
                                    :listing_order => 28,
                                    :options => {},
                                    :application_type => "pagerduty")
    @application.save(validate: false)
    auth_key = digest_hash("karthick-fresh#{Time.now.to_s}")
    @installed_application = FactoryBot.build(:installed_application,
      "application_id" => @application.id,
      "account_id" => @account.id, 
      "configs" => { :inputs => {
        :auth_key => "#{auth_key}",
        :api_key => "-YSyrYRK6vLEAsYe41Vz1"
      }}
    )
    @installed_application.save
  end

  before(:each) do
    # UserSession#active_status calls Account.current.signup_via_aloha? during login; Account.current is nil until account context is loaded
    allow_any_instance_of(UserSession).to receive(:active_status).and_return(true)
    login_admin
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_create).and_return(:true)
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_update).and_return(:true)
  end

  def redirect_to_portal(url)
    Account.current.freshid_org_v2_enabled? ? "https://#{@account.host}/a/admin/marketplace/gallery/rd#{url}" : "https://#{@account.host}#{url}"
  end

  it "should save and render pagerduty settings page xxx" do
    params = 
    {
      "account"=>"karthick-fresh", "service_key"=>"3e1d8922b0ac4529bd95b536ed82d57e", "service_name"=>"FS"
    }
    get :connect_to_pagerduty, params: params
    @account.user_credentials.last.auth_info[:service_key].should eql params['service_key']
    response.should redirect_to(redirect_to_portal('/integrations/pagerduty/edit'))
  end

  it "should redirect to app index page" do
    params = 
    {
      "error" => "Service error"
    }
    get :connect_to_pagerduty, params: params
    response.body.should =~ %r{integrations\/applications}
  end

  it "should save and render pagerduty settings page" do 
    get :edit_configuration
    assigns(:webhook_url).should_not be nil
    installed_application = @account.installed_applications.with_name('pagerduty').last
    assigns(:api_key).should eql installed_application.configs[:inputs][:api_key]
    response.should render_template 'integrations/pagerduty/configure'
  end

  it "should redirect to app index page" do
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_update).and_return(:true)
    params = {:configs=>{:api_key => "-YSyrYRK6vLEAsYe41Vz1"}}
    post :configure, params: params
    installed_app = @account.installed_applications.with_name('pagerduty').last
    installed_app.configs[:inputs][:api_key].should eql params[:configs][:api_key]
    response.should redirect_to(integrations_applications_path)
  end

  context "#fetch_account_details" do
    it "sets acc_id, user_id, and version for v2 params" do
      params = { "account_params" => "123!!456" }
      controller.params = params
      controller.send(:fetch_account_details)
      expect(controller.instance_variable_get(:@acc_id)).to eq(123)
      expect(controller.instance_variable_get(:@user_id)).to eq("456")
      expect(controller.instance_variable_get(:@version)).to eq("v2")
    end

    it "sets acc_id, user_id, and version for v1 params" do
      allow(controller).to receive(:current_account).and_return(@account)
      allow(controller).to receive(:current_user_session).and_return(double(user: double(id: 789)))
      controller.params = {}
      controller.send(:fetch_account_details)
      expect(controller.instance_variable_get(:@acc_id)).to eq(@account.id)
      expect(controller.instance_variable_get(:@user_id)).to eq(789)
      expect(controller.instance_variable_get(:@version)).to eq("v1")
    end

    it "rescues and logs error" do
      allow(controller).to receive(:params).and_raise(StandardError.new("fail"))
      expect(Rails.logger).to receive(:error)
      expect { controller.send(:fetch_account_details) }.not_to raise_error
    end
  end

  context "#construct_params_for_pagerduty" do
    it "sets installed_params for v2 version" do
      controller.instance_variable_set(:@version, 'v2')
      config = {
        'account' => { 'subdomain' => 'testsub' },
        'integration_keys' => [{ 'integration_key' => 'key123', 'name' => 'svc', 'id' => 'id123' }]
      }
      controller.params = { 'config' => config.to_json }
      controller.send(:construct_params_for_pagerduty)
      installed_params = controller.instance_variable_get(:@installed_params)
      expect(installed_params[:auth_key]).to be_present
      expect(installed_params[:pd_domain]).to eq('testsub')
      expect(installed_params[:default_service]).to eq('id123')
      expect(installed_params[:integration_keys]).to eq(config['integration_keys'])
      expect(installed_params[:webhook_v2]).to eq('true')
    end

    it "sets installed_params for v1 version" do
      controller.instance_variable_set(:@version, 'v1')
      controller.params = { 'account' => 'acc', 'service_name' => 'svc', 'service_key' => 'key' }
      expect(controller).to receive(:digest_hash).and_return('digest')
      controller.send(:construct_params_for_pagerduty)
      installed_params = controller.instance_variable_get(:@installed_params)
      expect(installed_params[:auth_key]).to eq('digest')
      expect(installed_params[:webhook_v2]).to eq('true')
    end
  end

  context "#save_user_credential" do
    it "sets service_key and service_name and calls add_or_update_service_key_hash" do
      installed_app = double('InstalledApplication', id: 1, configs: { inputs: { integration_keys: [{ 'id' => 'svc_id', 'integration_key' => 'svc_key', 'name' => 'svc_name'}], pd_domain: 'pd_domain' } })
      service_key_id = 'svc_id'
      user_cred = double('UserCredential', user_id: 42)
      allow(Integrations::UserCredential).to receive(:find_by).with(installed_application_id: installed_app.id).and_return(user_cred)
      expect(controller).to receive(:add_or_update_service_key_hash).with(installed_app, 'svc_key', 'svc_name', 42, 'pd_domain')
      controller.send(:save_user_credential, installed_app, service_key_id)
      expect(controller.instance_variable_get(:@service_key)).to eq('svc_key')
      expect(controller.instance_variable_get(:@service_name)).to eq('svc_name')
    end
  end
end
