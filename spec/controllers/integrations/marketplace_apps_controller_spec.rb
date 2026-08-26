require 'spec_helper'

describe Integrations::MarketplaceAppsController do
  include HashUtil
  include APIAuthHelper
  include IntegrationsHelper

  setup :activate_authlogic

  def delete_app application
    Integrations::InstalledApplication.find_by(application_id: application.id)&.delete
  end

  before_all do
    @applications = Integrations::Application
  end

  before(:each) do
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_create).and_return(:true)
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_delete).and_return(:true)
    login_admin
  end

  it "should redirect to oauth install page of the app" do #tes
    application = @applications.find_by(name: "salesforce")
    installed_app = FactoryBot.build(:installed_application,
      :application_id => application.id,
      :account_id => @account.id,
      :configs => { "app_name" => "salesforce","oauth_token" => "AR0AQEhLyEAK4YAsYSzCe9KCbnHQMOap_myFasfsRRGMfaMrPQxRZZzytN7JUHQVVOJCaG.S7ohUBRf8ywRnGUuQkB8D6aSr","instance_url"=>"https://eu7.salesforce.com"}
    ).save!
    get :edit, params: { :id => "salesforce" }
    response.should redirect_to "/integrations/salesforce/edit"
  ensure
    delete_app(application)
  end

  it "should redirect to application index page" do #tes
    application = @applications.find_by(name: "google_calendar")
    application.options.delete(:edit_url)
    application.save
    installed_app = FactoryBot.build(:installed_application,
      application_id: application.id,
      account_id: @account.id
    ).save!
    get :edit, params: { :id => "google_calendar" }
    response.should redirect_to "/integrations/applications"
  ensure
    delete_app(application)
  end


  it "should redirect to settings page" do #tes
    application = @applications.find_by(name: "cti")
    installed_app = FactoryBot.build(:installed_application,
      :application_id => application.id,
      :account_id => @account.id,
      :configs => {}
    ).save!
    get :edit, params: { :id => "cti" }
    response.should redirect_to "/integrations/cti_admin/edit"
  ensure
    delete_app(application)
  end

  it "should redirect to settings page" do #tes
    application = @applications.find_by(name: "jira")
    FactoryBot.build(:installed_application,
      :application_id => application.id,
      :account_id => @account.id,
      :configs => {}
    ).save!
    installed_app = Integrations::InstalledApplication.find_by(application_id: application.id)
    get :edit, params: { :id => "jira" }
    response.should redirect_to "/integrations/installed_applications/"+installed_app.id.to_s+"/edit"
  end


  it "should redirect to oauth url endpoint" do
    post :install, params: { :id => "salesforce" }
    response.should redirect_to AppConfig['integrations_url'][Rails.env]+"/auth/salesforce?origin=id%3D" + @account.id.to_s
  end

  it "should redirect to application's auth url" do
    post :install, params: { :id => 'google_calendar'}
    response.should redirect_to  AppConfig['integrations_url'][Rails.env]+"/auth/google_calendar?origin=pid%3D1%26app_name%3Dgoogle_calendar%26id%3D1"
  end

  it "should redirect to applications index page" do
    post :install, params: { :id => 'jira' }
    jira_app = Integrations::Application.find_by(name: "jira").id
    response.should redirect_to "/integrations/applications/#{jira_app}"
  end

  it "should redirect to app's oauth url" do
    post :install, params: { :id => "surveymonkey" }
    # this may look confusing but for some reason RAILS_ENV for rspec in CI is staging
    url = Rails.env.test? ? "http://localhost:3000/auth/surveymonkey?origin=id%3D#{@account.id}" : "http://dev1.freshcmdb.com/auth/surveymonkey?origin=id%3D#{@account.id}"
    response.should redirect_to url
  end

  it "should delete the record from installed applications" do
    create_installed_applications({ configs: { inputs: {} }, account_id: @account.id, application_name: 'jira'})
    delete :uninstall, params: { :id => "jira" }
    expect(response).to be_successful
  end

  it "should delete the record from installed applications to raise 503 server error" do
    create_installed_applications({ configs: { inputs: {} }, account_id: @account.id, application_name: 'jira'})
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:destroy).and_return(:false)
    delete :uninstall, params: { :id => "jira" }
    expect(response).to be_successful
  end

  describe '#remove_app' do
    let(:application) { @applications.find_by(name: 'msteams') }
    let(:tenant_id) { 'c12f95bc-0e41-4484-8c72-cc51098e9730' }
    let!(:installed_app) do
      create_installed_applications({ configs: { inputs: {} }, account_id: @account.id, application_name: 'msteams'})
    end
    let!(:integrated_resource) do
      create_integrated_resource({ installed_application_id: installed_app.id, remote_integratable_id: tenant_id, local_integratable_id: 1, local_integratable_type: 'MSTEAMS', account_id: @account.id, config_data: { inputs: { msteams_setup_completed: true, agent_updated: true, reply_added: true, note_added: true, ml_suggestions: true, version: 'V7' } } })
    end
    after { delete_app(application) }

    context 'when account mode is MSP', account_mode: :msp do
      context 'when multi_msteams_tenant is enabled' do
        before do
          msteam_keys = Integrations::OauthHelper::get_oauth_keys('msteams').symbolize_keys!
          stub_request(:post, "#{msteam_keys[:bot_url]}/fs/uninstall").with(
              body: "{\"tenant_id\":\"#{tenant_id}\"}",
              headers: { 'Accept' => 'application/json', 'Accept-Encoding' => 'gzip;q=1.0,deflate;q=0.6,identity;q=0.3', 'Content-Type' => 'application/json', 'User-Agent' => 'Ruby' }).to_return(status: 200, body: '', headers: {})
        end

        it 'set cache_msteams_tenant_id before installed_app destroy and uninstall the msteams bot successfully' do
          delete :uninstall, params: { id: 'msteams-freshservice', tenant_id: tenant_id }
          expect(response).to be_successful
        end

        it 'does not set cache_msteams_tenant_id before installed_app destroy and destroy the entry successfully' do
          installed_app = create_installed_applications({ configs: { inputs: {} }, account_id: @account.id, application_name: 'service_bot_slack'})
          create_integrated_resource({ installed_application_id: installed_app.id, remote_integratable_id: tenant_id, local_integratable_id: 1, local_integratable_type: 'SLACK', account_id: @account.id, config_data: { inputs: { version: 'V2' } } })
          delete :uninstall, params: { id: 'service_bot_slack-freshservice' }
          expect(response).to be_successful
        end
      end
    end
  end

  it "should redirect to app's auth url" do
    post :install, params: {:id => "slack"}
    response.should redirect_to "/integrations/slack_v2/oauth"
  end

  it "should uninstall pagerduty application" do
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
        :api_key => "-YSyrYRK6vLEAsYe41Vz"
      }}
    )
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_delete).and_return(:true)
    @installed_application.save
    delete :uninstall, params: {:id => "pagerduty"}
    Integrations::InstalledApplication.find_by(id: @installed_application.id).should be nil
  ensure
    @application.destroy
  end

  # test cases for updated API responses with marketplace v2.
  it "should return redirect url and action as auth_form_install for edit of salesforce with marketplace v2" do
    application = @applications.find_by(name: "salesforce")
    config = {"app_name" => "salesforce", "oauth_token" => "AR0AQEhLyEAK4YAsYSzCe9KCbnHQMOap_myFasfsRRGMfaMrPQxRZZzytN7JUHQVVOJCaG.S7ohUBRf8ywRnGUuQkB8D6aSr", "instance_url" => "https://eu7.salesforce.com"}
    _installed_app = FactoryBot.build(:installed_application, application_id: application.id, account_id: @account.id, configs: config).save!
    get :edit, format: "json", params: {id: "salesforce", source: "marketplace_v2"}
    data_json = parse_json(response)
    expect((data_json["url"])).to eql "/integrations/salesforce/edit"
    expect((data_json["action"])).to eql "auth_form_install"
  ensure
    delete_app(application)
  end

  it "should return redirect url for edit of service_bot_slack with marketplace v2" do
    application = @applications.find_by(name: "service_bot_slack")
    config = {"app_name" => "service_bot_slack", "oauth_token" => "AR0AQEhLyEAK4YAsYSzCe9KCbnHQMOap_myFasfsRRGMfaMrPQxRZZzytN7JUHQVVOJCaG.S7ohUBRf8ywRnGUuQkB8D6aSr", "instance_url" => "https://eu7.salesforce.com"}
    _installed_app = FactoryBot.build(:installed_application, application_id: application.id, account_id: @account.id, configs: config).save!
    allow_any_instance_of(Account).to receive(:virtual_agent_enabled?).and_return(:true)
    get :edit, format: "json", params: { id: "service_bot_slack", source: "marketplace_v2"}
    data_json = parse_json(response)
    expect((data_json["url"])).to eql application[:options][:edit_url]
    expect((data_json["action"])).to eql 'oauth_redirect_install'
  ensure
    delete_app(application)
  end

  it "should return redirect url for install with marketplace v2" do
    post :install, format: "json", params: { id: "jira", source: "marketplace_v2"}
    data_json = parse_json(response)
    jira_app = Integrations::Application.find_by(name: "jira").id
    expect((data_json["url"])).to eql "/integrations/applications/#{jira_app}"
    expect((data_json["action"])).to eql "auth_form_install"
  end

  it "should return redirect url for saas app install with marketplace v2" do
    post :install, format: "json", params: { id: "okta", source: "marketplace_v2"}
    data_json = parse_json(response)
    okta_app = Integrations::Application.find_by(name: "okta")
    expect((data_json["url"])).to eql okta_app[:options][:uri]
    expect((data_json["action"])).to eql "oauth_redirect_install"
  end

  context 'when msteams_v2_and_freshid_v2_enabled is true' do
    let(:hash) { { account_id: @account.id, portal_id: '456' } }
    let(:application) { @applications.find_by(name: 'msteams') }

    context 'when account mode is ITSM' do
      before do
        allow(application).to receive(:msteams_v2_and_freshid_v2_enabled).and_return(true)
      end
      it 'returns the correct msteams URL' do
        expect(application.msteams_oauth_url(hash)).to eq('/a/admin/msteams')
      end

      context 'when ms_teams_v2 is disabled' do
        before do
          allow(application).to receive(:msteams_v2_and_freshid_v2_enabled).and_return(false)
        end

        it 'returns the auth url' do
          expect(application.msteams_oauth_url(hash)).to include('/auth/msteams')
        end
      end
    end

    context 'when account mode is MSP', account_mode: :msp do
      before do
        allow(application).to receive(:msteams_v2_and_freshid_v2_enabled).and_return(true)
      end

      it 'returns the correct msteams URL' do
        expect(application.msteams_oauth_url(hash)).to eq("/ws/#{Client::MSP_CLIENT_DISPLAY_ID}/a/admin/msteams")
      end
    end
  end

  describe "Salesforce application" do
    it "should redirect to app oauth install path for edit" do
      application = @applications.find_by(name: "salesforce")
      application.options[:pre_install] = true
      application.save
      FactoryBot.build(:installed_application, application_id: application.id, account_id: @account.id).save!
      get :edit, params: { id: "salesforce" }
      expect(response).to redirect_to integrations_app_oauth_install_path(application.name)
    end

    it "should call integrations_app_oauth_install_path when pre_install is true" do
      application = @applications.find_by(name: "salesforce")

      application.options[:direct_install] = true
      application.options[:configurable] = false
      application.options[:no_settings] = true
      application.options[:pre_install] = true
      application.save

      FactoryBot.build(:installed_application, application_id: application.id, account_id: @account.id).save!

      get :edit, format: "json", params: { id: "salesforce", source: "marketplace_v2" }
      data_json = JSON.parse(response.body)

      expect(data_json["url"]).to eq integrations_app_oauth_install_path(application.name)
      expect(data_json["action"]).to eq "auth_form_install"
    end

    it "should fallback to integrations_applications_path when no other options are set" do
      application = @applications.find_by(name: "salesforce")

      application.options[:direct_install] = true
      application.options[:configurable] = false
      application.options[:no_settings] = true
      application.options[:pre_install] = false
      application.options.delete(:edit_url)
      application.save

      FactoryBot.build(:installed_application, application_id: application.id, account_id: @account.id).save!

      get :edit, format: "json", params: { id: "salesforce", source: "marketplace_v2" }
      data_json = JSON.parse(response.body)

      expect(data_json["url"]).to eq integrations_applications_path
      expect(data_json["action"]).to eq "auth_form_install"
    end

    it "should redirect to oauth url for install with oauth_url present" do
      application = @applications.find_by(name: "salesforce")
      application.options[:oauth_url] = "/auth/salesforce"
      application.save
      FactoryBot.build(:installed_application, application_id: application.id, account_id: @account.id).save!
      post :install, params: { id: "salesforce" }
      expect(response.location).to include("/auth/salesforce")
    end

    it "should return oauth_redirect_install action and auth_url for app in marketplace v2 install" do
      application = @applications.find_by(name: "salesforce")
      application.options.delete(:oauth_url)
      application.options[:auth_url] = "/salesforce/auth"
      application.save
      FactoryBot.build(:installed_application, application_id: application.id, account_id: @account.id).save!
      post :install, format: "json", params: { id: "salesforce", source: "marketplace_v2" }
      data_json = JSON.parse(response.body)
      expect(data_json["url"]).to eq "/salesforce/auth"
      expect(data_json["action"]).to eq "oauth_redirect_install"
    end

    it "should redirect to installed application edit path with error param in edit action" do
      application = @applications.find_by(name: "salesforce")
      application.options[:direct_install] = nil
      application.options[:configurable] = true
      application.options[:no_settings] = nil
      application.save
      FactoryBot.build(:installed_application, application_id: application.id, account_id: @account.id).save!
      installed_app = Integrations::InstalledApplication.find_by(application_id: application.id)
      get :edit, format: "json", params: { id: "salesforce", source: "marketplace_v2", error: "some_error" }
      data_json = JSON.parse(response.body)
      expect(data_json["url"]).to eq edit_integrations_installed_application_path(installed_app.id, error: "some_error")
      expect(data_json["action"]).to eq "auth_form_install"
    end

    it "should set flash notice and redirect if required feature is missing in check_conditions" do
      application = @applications.find_by(name: "salesforce")
      application.options[:edit] = { require_feature: { feature_name: "some_feature", notice: "feature_missing" } }
      application.save
      FactoryBot.build(:installed_application, application_id: application.id, account_id: @account.id).save!
      allow_any_instance_of(Account).to receive(:features?).and_return(false)
      get :edit, params: { id: "salesforce" }
      expect(flash[:notice]).to eq I18n.t("feature_missing")
      expect(response).to redirect_to integrations_applications_path
    end

    it "should call oauth_url method and set oauth_redirect_install action" do
      application = @applications.find_by(name: "salesforce")
      application.options[:oauth_url] = "/auth/salesforce"
      application.options[:direct_install] = true
      application.save
      FactoryBot.build(:installed_application, application_id: application.id, account_id: @account.id).save!

      post :install, format: "json", params: { id: "salesforce", source: "marketplace_v2" }
      data_json = JSON.parse(response.body)

      expect(data_json["url"]).to include(application[:options][:oauth_url])
      expect(data_json["action"]).to eq "oauth_redirect_install"
    end
  end

  describe "Okta application" do
    it "should redirect to application's uri on install" do
      application = @applications.find_by(name: "okta")
      application.options[:uri] = "http://example.com/okta"
      application.save
      post :install, params: { id: "okta" }
      expect(response).to redirect_to "http://example.com/okta"
    end
  end

  describe "Jira application" do
    it "should handle exception in uninstall and return internal_server_error" do
      application = @applications.find_by(name: "jira")
      FactoryBot.build(:installed_application, application_id: application.id, account_id: @account.id).save!
      allow_any_instance_of(Integrations::InstalledApplication).to receive(:destroy).and_raise(StandardError)
      delete :uninstall, params: { id: "jira" }
      expect(JSON.parse(response.body)).to eq({ "status" => "internal_server_error" })
    end

    it "should set flash notice for deprecated action in check_conditions" do
      application = @applications.find_by(name: "jira")
      application.options[:edit] = { deprecated: { notice: "deprecated_action" } }
      application.save
      FactoryBot.build(:installed_application, application_id: application.id, account_id: @account.id).save!
      get :edit, params: { id: "jira" }
      expect(flash[:notice]).to eq I18n.t("deprecated_action")
    end

    it "should not set flash notice if deprecated notice is not present" do
      application = @applications.find_by(name: "jira")
      application.options[:edit] = {}
      application.save
      FactoryBot.build(:installed_application, application_id: application.id, account_id: @account.id).save!
      get :edit, params: { id: "jira" }
      expect(flash[:notice]).to be_nil
    end
  end

  describe "CTI application" do
    it "should return direct_app_install action and oauth_url for cti app in marketplace v2 install" do
      application = @applications.find_by(name: "cti")
      application.options[:oauth_url] = "/cti/oauth"
      application.save
      FactoryBot.build(:installed_application, application_id: application.id, account_id: @account.id).save!
      post :install, format: "json", params: { id: "cti", source: "marketplace_v2" }
      data_json = JSON.parse(response.body)
      expect(data_json["url"]).to eq "/cti/oauth"
      expect(data_json["action"]).to eq "direct_app_install"
    end
  end

  describe "action for marketplace v2" do
    context "when account is in ITSM mode" do
      context "service_bot_slack application" do
        let(:application) { @applications.find_by(name: "service_bot_slack") }
        let!(:installed_app) { FactoryBot.build(:installed_application, application_id: application.id, account_id: @account.id).save! }

        after { delete_app(application) }

        context "when virtual_agent_with_esm is enabled" do
          it "should return oauth_redirect_install" do
            get :edit, format: "json", params: { id: "service_bot_slack", source: "marketplace_v2" }
            expect(parsed_response["action"]).to eq("oauth_redirect_install")
          end
        end

        context "when virtual_agent_with_esm is disabled" do
          before do
            @account.features.virtual_agent.destroy
          end

          after { @account.features.virtual_agent.create }

          it "should return auth_form_install" do
            get :edit, format: "json", params: { id: "service_bot_slack", source: "marketplace_v2" }
            expect(parsed_response["action"]).to eq("auth_form_install")
          end
        end
      end

      context "msteams application" do
        let(:application) { @applications.find_by(name: "msteams") }
        let!(:installed_app) { FactoryBot.build(:installed_application, application_id: application.id, account_id: @account.id).save! }

        after { delete_app(application) }

        it "should return oauth_redirect_install" do
          get :edit, format: "json", params: { id: "msteams", source: "marketplace_v2" }
          expect(parsed_response["action"]).to eq("oauth_redirect_install")
        end
      end

      context "other applications" do
        let(:application) { @applications.find_by(name: "jira") }
        let!(:installed_app) { FactoryBot.build(:installed_application, application_id: application.id, account_id: @account.id).save! }

        after { delete_app(application) }

        it "should return auth_form_install for non-servicebot applications" do
          get :edit, format: "json", params: { id: "jira", source: "marketplace_v2" }
          expect(parsed_response["action"]).to eq("auth_form_install")
        end
      end
    end

    context "when account is in MSP mode", account_mode: :msp do
      context "service_bot_slack application" do
        let(:application) { @applications.find_by(name: "service_bot_slack") }
        let!(:installed_app) { FactoryBot.build(:installed_application, application_id: application.id, account_id: @account.id).save! }

        after { delete_app(application) }

        it "should return oauth_redirect_install" do
          get :edit, format: "json", params: { id: "service_bot_slack", source: "marketplace_v2" }
          expect(parsed_response["action"]).to eq("oauth_redirect_install")
        end
      end

      context "msteams application" do
        let(:application) { @applications.find_by(name: "msteams") }
        let!(:installed_app) { FactoryBot.build(:installed_application, application_id: application.id, account_id: @account.id).save! }

        after { delete_app(application) }

        it "should return oauth_redirect_install for msteams in MSP mode" do
          get :edit, format: "json", params: { id: "msteams", source: "marketplace_v2" }
          expect(parsed_response["action"]).to eq("oauth_redirect_install")
        end
      end

      context "other applications" do
        context "jira application" do
          let(:application) { @applications.find_by(name: "jira") }
          let!(:installed_app) { FactoryBot.build(:installed_application, application_id: application.id, account_id: @account.id).save! }

          after { delete_app(application) }

          it "should return auth_form_install for non-servicebot applications" do
            get :edit, format: "json", params: { id: "jira", source: "marketplace_v2" }
            expect(parsed_response["action"]).to eq("auth_form_install")
          end
        end
      end
    end
  end
end
