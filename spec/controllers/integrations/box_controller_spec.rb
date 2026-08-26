require 'spec_helper'

RSpec.describe Integrations::BoxController do
  setup :activate_authlogic

  before(:each) do
    log_in(@agent)
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_create).and_return(:true)
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_update).and_return(:true)
    application = Integrations::Application.find_by(name: 'box')
    @box_app = @account.installed_applications.with_name('box').first || FactoryBot.build(:installed_application, 
      "application_id" => application.id,
      "account_id" => @account.id, 
      "configs" => {}
    )
    @box_app.save(validate: false)
    credentials = {:username=>"test",:password=>"test"}
    Integrations::UserCredential.add_or_update(@box_app, @agent.id, credentials)     
  end

  describe "GET #choose" do

    it "should load box application" do
      get :choose
      assigns(:installed_app).should be_an_instance_of(Integrations::InstalledApplication)
    end

    it "should load custom auth status" do
      get :choose, params: { auth_status: "CUSTOM_AUTH_STATUS" }
      assigns(:auth_status).should eql "CUSTOM_AUTH_STATUS"
    end

    it "should load user credentials for the app" do
      get :choose
      assigns(:user_credential).should be_an_instance_of(Integrations::UserCredential)
    end

    it "should load correct page title" do
      get :choose
      assigns(:page_title).should eql I18n.t('integrations.box.chooser_title')
    end
  end
end
