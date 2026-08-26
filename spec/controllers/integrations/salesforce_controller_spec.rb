require 'spec_helper'
require 'support/salesforce_helper'

RSpec.describe Integrations::SalesforceController do
  include SalesforceHelper
  include Redis::RedisKeys
  include Redis::IntegrationsRedis
  include IntegrationsHelper

  setup :activate_authlogic

  before_all do
    @agent = add_test_agent(@account, {role: @account.roles.find_by(name: 'Admin')&.id})
    key_options = { :account_id => @account.id, :provider => "salesforce"}
    @key_spec = Redis::KeySpec.new(Redis::RedisKeys::APPS_AUTH_REDIRECT_OAUTH, key_options)
  end

  before(:each) do
    log_in(@agent)
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_create).and_return(:true)
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_delete).and_return(:true)
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_update).and_return(:true)
    stub_request(:get, "https://ap2.salesforce.com/services/data/v35.0/sobjects/Contact/describe").to_return(body: contact_fields_response.to_json, status: 200)
    stub_request(:get, "https://ap2.salesforce.com/services/data/v35.0/sobjects/Account/describe").to_return(body: account_fields_response.to_json, status: 200)
    stub_request(:get, "https://ap2.salesforce.com/services/data/v35.0/sobjects/Lead/describe").to_return(body: lead_fields_response.to_json, status: 200)
    stub_request(:get, "https://ap2.salesforce.com/services/data/v35.0/sobjects/Opportunity/describe").to_return(body: opportunity_fields_response.to_json, status: 200)
    Account.current.installed_applications.where(application_id: Integrations::Application.find_by(name: :salesforce))&.destroy_all
  end

  describe "on installation" do
    before(:each) do
      Redis::KeyValueStore.new(@key_spec, app_configs.to_json, {:group => :integration, :expire => 300}).set_key
    end

    it "should render the fields selection page" do
      get :new
      expect(response).to render_template("integrations/applications/salesforce_fields")
      expect(response.body).to include("install")
    end

    it "should render flash message exception occurs on install" do
      allow(controller).to receive(:get_metadata_fields).and_raise(StandardError)
      post :install, params: default_inst_app_params
      expect(response).to redirect_to("/integrations/applications")
      expect(flash[:error]).to eql I18n.t(:'flash.application.install.error')
    end

    it "should install the app on clicking install button in fields selection page" do
      post :install, params: default_inst_app_params.merge({ :salesforce_sync_option => { :value => "1" } })
      log_install_response
      expect(response).to redirect_to("/integrations/applications")
      expect(flash[:notice]).to eql I18n.t(:'flash.application.install.success')
      installed_app = @account.installed_applications.with_name("salesforce").first
      expect(installed_app).to be_present
    ensure
      installed_app.destroy
    end

    it "with feature enabled, should install the app and also populate the tables app_business_rules and va_rules with update & create triggers" do
      enable_sync_feature(Account.current)
      post :install, params: default_inst_app_params.merge({ :salesforce_sync_option => { :value => "1" } })
      installed_app = @account.installed_applications.with_name("salesforce").first
      log_install_response
      expect(installed_app).to be_present
      expect(installed_app.configs_salesforce_sync_option.to_s.to_bool).to eq true
      expect(installed_app.app_business_rules).to be_present
      expect(installed_app.va_rules).to be_present
    ensure
      disable_sync_feature(Account.current)
      installed_app&.destroy
    end
  end

  describe "on update" do
    before(:each) do
      Account.current.va_rules.where(name: 'salesforce_ticket_create_sync')&.destroy_all
      Account.current.va_rules.where(name: 'salesforce_ticket_update_sync')&.destroy_all
      @installed_app = create_installed_applications({:account_id => @account.id, :application_name => "salesforce", :configs => { :inputs => app_configs.merge(default_inst_app_configs) } })
    end

    it "should render the fields selection page on edit" do
      get :edit
      expect(response).to render_template("integrations/applications/salesforce_fields")
      expect(response.body).to include("update")
    end

    it "should render flash message if exception occurs on edit" do
      allow(controller).to receive(:fetch_metadata_fields).and_raise(StandardError)
      get :edit
      expect(response).to redirect_to("/integrations/applications")
      expect(flash[:error]).to eql I18n.t(:'flash.application.install.error')
    end

    it "should deactivate the va_rules on disabling the sync option in fields selection page" do
      enable_sync_feature(Account.current)
      @installed_app.configs[:inputs]["salesforce_sync_option"] = "1"
      @installed_app.save!
      create_va_rules(@installed_app)
      put :update, params: default_inst_app_params.merge({ :salesforce_sync_option => { :value => "0" }, :id => @installed_app.id })
      expect(response).to redirect_to("/integrations/applications")
      flash = I18n.t('flash.application.update.success')
      request.flash[:notice] =~ /#{flash}/
      installed_app = @account.installed_applications.with_name("salesforce").first
      va_rules_status = installed_app.va_rules.map do |va_rule| va_rule.active end
      expect(va_rules_status).to eq [ false, false ]
    ensure
      disable_sync_feature(Account.current)
    end

    it "should update the installed application on enabling the sync feature post installation" do
      enable_sync_feature(Account.current)
      put :update, params: default_inst_app_params.merge({ :salesforce_sync_option => { :value => "1" }, :id => @installed_app.id })
      installed_app = @account.installed_applications.with_name("salesforce").first
      expect(installed_app.app_business_rules).to be_present
      expect(installed_app.va_rules).to be_present
    ensure
      disable_sync_feature(Account.current)
    end

    it "should deactivate the va_rules on update when the feature is disabled from the backend" do
      enable_sync_feature(Account.current)
      @installed_app.configs[:inputs]["salesforce_sync_option"] = "1"
      @installed_app.save!
      create_va_rules(@installed_app)
      disable_sync_feature(Account.current)
      put :update, params: default_inst_app_params.merge({ :opportunity_view => { :value => "0" }, :id => @installed_app.id })
      installed_app = @account.installed_applications.with_name("salesforce").first
      va_rules_status = installed_app.va_rules.map do |va_rule| va_rule.active end
      expect(va_rules_status).to eq [ false, false ]
    end

    it "should render flash message if exception occurs on update" do
      allow(controller).to receive(:get_metadata_fields).and_raise(StandardError)
      put :update, params: default_inst_app_params.merge({ :salesforce_sync_option => { :value => "1" }, :id => @installed_app.id })
      expect(response).to redirect_to("/integrations/applications")
      expect(flash[:error]).to eql I18n.t(:'flash.application.update.error')
    end

  end

  describe "hitting the controller actions without installing the app" do
    it "should redirect to applications/index page on hitting edit action explicitly" do
      get :edit
      expect(response).to redirect_to '/integrations/applications'
      expect(flash[:error]).to eql I18n.t(:'flash.application.not_installed')
    end

    it "should redirect to applications/index page on hitting new action explicitly" do
      get :new
      expect(response).to redirect_to '/integrations/applications'
      expect(flash[:error]).to eql I18n.t(:'flash.application.install.error')
    end
  end

  private

  def log_install_response
    flash_notice = "Salesforce App Install with Sync option - Flash Notice - #{flash[:notice]}"
    flash_error = "Salesforce App Install with Sync option - Flash Error - #{flash[:error]}"
    if flash[:notice]
      Rails.logger.info flash_notice
      puts flash_notice
    end
    if flash[:error]
      Rails.logger.info flash_error
      puts flash_error
    end
  end

end
