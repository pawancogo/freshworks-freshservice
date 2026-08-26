require 'spec_helper'
require(Rails.root.join('spec/controllers/integrations/service_bot/slack_installation_helper'))

describe Integrations::InstalledApplicationsController do
  include TicketHelper
  include GroupHelper
  include SlackInstallationHelper

  setup :activate_authlogic

  before_all do
    @test_ticket = create_ticket({ :status => 2 }, create_group(@account, {:name => "Tickets"}))
    @installing_applications = Integrations::Application
  end

  before do
    login_admin
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_create).and_return(:true)
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_update).and_return(:true)
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_delete).and_return(:true)
  end

  it "should install for google contacts" do
    application_id = @installing_applications.find_by(name: "google_contacts").id
    google_app = @account.installed_applications.find_by(application_id: application_id)
    google_app.destroy if !google_app.nil?
    google_app = @account.installed_applications.find_by(application_id: application_id)
    google_app.destroy if !google_app.nil?
    put :install, params: {:id => application_id}
    url = "#{AppConfig[:integrations_url][Rails.env]}/auth/google_contacts?"<< "origin="<< "id%3D#{@account.id}"<< "%26portal_id%3D#{@account.main_portal.id}"<< "%26iapp_id%3D#{controller.instance_variable_get(:@installed_application).id}"
    response.should redirect_to url
  end

  it "should install for google contacts with marketplace v2" do
    allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(:true)
    application_id = @installing_applications.find_by(name: "google_contacts").id
    google_app = @account.installed_applications.find_by(application_id: application_id)
    google_app&.destroy
    put :install, params: {id: application_id}
    url = "/integrations/applications?redirect_url=#{AppConfig[:integrations_url][Rails.env]}/auth/google_contacts?" << "origin=" << "id%3D#{@account.id}" << "%26portal_id%3D#{@account.main_portal.id}" << "%26iapp_id%3D#{controller.instance_variable_get(:@installed_application).id}"
    response.should redirect_to url
  end

  it 'should install jira and decode status param, set configs when present' do
    jira_application_id = @installing_applications.find_by(name: 'jira').id
    jira_status_mapping = '{\'ticket_mapping\':{\'2\':\'To Do\',\'3\':\'Selected for Development\',\'4\':\'Dev in progress\',\'5\':\'Done\'}}'
    jira_configs = {
      'domain' => 'https://freshbugs.atlassian.net',
      'title' => 'Atlassian Jira',
      'username' => 'admin@freshbugs.com',
      'jira_note' => 'rspec Testing Ticket',
      'status' => jira_status_mapping,
      'password' => 'secret'}
    params = {
      action: 'install',
      id: jira_application_id,
      configs: jira_configs
    }
    allow(controller).to receive(:params).and_return(ActionController::Parameters.new(params))
    expect(ActiveSupport::JSON).to receive(:decode).with(jira_configs['status']).and_return(jira_status_mapping)
    expect_any_instance_of(Integrations::InstalledApplication).to receive(:set_configs).with(jira_configs)
    controller.send(:load_object)
  end

  it 'should flash already installed error for google contacts when already installed' do
    application_id = @installing_applications.find_by(name: 'google_contacts').id
    google_contacts_app = FactoryBot.build(:installed_application, application_id: application_id, account_id: @account.id)
    google_contacts_app.save!
    # Try to install again (already installed)
    put :install, params: { id: application_id }
    expect(flash[:error]).to eq(I18n.t('flash.application.already'))
  end

  it 'should flash installation error for google contacts when installation failed' do
    application_id = @installing_applications.find_by(name: 'google_contacts').id
    google_app = @account.installed_applications.find_by(application_id: application_id)
    google_app&.destroy
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:save!).and_return(false)
    put :install, params: { id: application_id }
    expect(flash[:error]).to eql(I18n.t('flash.application.install.error'))
  end

  it 'should handle VersionDetectionError during install' do
    application_id = @installing_applications.find_by(name: 'google_contacts').id
    google_app = @account.installed_applications.find_by(application_id: application_id)
    google_app&.destroy
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:save!).and_raise(Integrations::InstalledApplicationsController::VersionDetectionError)
    put :install, params: { id: application_id }
    expect(flash[:error]).to eq(I18n.t('integrations.batchbook.detect_error'))
  end

  it "should fail on update while entering invalid text" do
    application_id = @installing_applications.find_by(name: "asset_label_designer")
    asset_label_designer_app = @account.installed_applications.find_by(application_id: application_id)
    asset_label_designer_app.destroy unless asset_label_designer_app.nil?
    asset_label_designer_app = @account.installed_applications.find_by(application_id: application_id)
    asset_label_designer_app.destroy unless asset_label_designer_app.nil?
    put :install, params: {
      :configs => {
        "label_width"=>"4", 
        "label_height"=>"2", 
        "labels_per_row"=>"10", 
        "space_between_labels"=>"20",
        "ald_barcode_values"=>"{\"x\":84,\"y\":3,\"H\":133,\"W\":200}", 
        "ald_text_values"=>"{\"x\":60,\"y\":145,\"H\":40,\"W\":268,\"text_value\":\"{{asset.display_name}} - {{asset.asset_tag}}\\n\"}", 
        "ald_image_values"=>""
      },
      :id => application_id
    }
    barcode_designer = @account.installed_apps_hash[:asset_label_designer]
    data = {
      :configs => {
        "label_width"=>"4", 
        "label_height"=>"2", 
        "labels_per_row"=>"10", 
        "space_between_labels"=>"20",
        "ald_barcode_values"=>"{\"x\":84,\"y\":3,\"H\":133,\"W\":200}", 
        "ald_text_values"=>"{\"x\":60,\"y\":145,\"H\":40,\"W\":268,\"text_value\":\"!@#$%^&*()_+=-{}][\":;'\"\"\"'''?><,./\"\"\"\\n\"}", 
        "ald_image_values"=>""
      },
      :id => barcode_designer.id
    }
    put :update, params: data
    put :update, params: data
    put :update, params: data
    expect(response).to redirect_to("/integrations/installed_applications/#{barcode_designer.id}/edit")
    expect(flash[:error]).to be_eql(I18n.t('integrations.asset_label_designer.invalid_text_error'))
    barcode_designer.destroy
  end

  # Updating an application - logmein 
  it "should update a existing application" do

    logmein_application_id = @installing_applications.find_by(name: "logmein").id

    put :install, params: {
      :configs=>{"title" => "LogMeIn Rescue","company_id" =>  "2152120","password" => "freshdesk@123"},
      :commit=>"Enable", 
      :id=>logmein_application_id
    }

    @account.installed_applications.find_by(application_id: logmein_application_id).should_not be_nil
    logmein_original_application = @account.installed_applications.find_by(application_id: logmein_application_id)

    put :update,  params: { 
      :configs=>{"title"=>"LogMeIn Rescue", "company_id"=>"2152122", "password"=> "freshdesk-123","authcode"=>"cfg3rqowcv642ko29we35006q32tjiyfj5chrlo3qghmcbdvzwww9lbrhcb28zgs5psvyn15zx2q23poumotrlrz9yuelb1qra9tpdz68eeyy5r8ul0b8tvjylasdzks"},
      :id=>logmein_original_application.id,
      :commit=>"Update",
      application_id: @installing_applications.find_by(name: "logmein").id
    }

    @account.installed_applications.find(logmein_original_application.id).configs.should_not be_eql(logmein_original_application.configs)
  end

  it 'should handle VersionDetectionError error when updating google contacts application' do
    allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(:true)
    application_id = @installing_applications.find_by(name: 'google_contacts').id
    google_contacts_app = FactoryBot.build(:installed_application, application_id: application_id, account_id: @account.id)
    google_contacts_app.save!

    allow_any_instance_of(Integrations::InstalledApplication).to receive(:save!).and_raise(Integrations::InstalledApplicationsController::VersionDetectionError)
    put :update, params: { id: google_contacts_app.id }
    expect(flash[:error]).to eq(I18n.t('integrations.batchbook.detect_error'))
  end

  # Edit page
  it "should edit an existing application" do

    harvest_application_id = @installing_applications.find_by(name: "harvest").id

    put :install, params: {
      :configs => {"title"=>"Harvest", "domain"=>"xyzinternational", "ghostvalue"=>".harvestapp.com", "harvest_note"=>"Freshdesk Ticket # {{ticket.id}}"},
      :commit => "Enable", 
      :id => harvest_application_id
    }

    @account.installed_applications.find_by(application_id: harvest_application_id).should_not be_nil
    harvest_application = @account.installed_applications.find_by(application_id: harvest_application_id)

    get :edit, params: { :id => harvest_application.id }

    response.should render_template "integrations/installed_applications/edit"
    response.body.should =~ /Harvest settings/
  end

  it 'should flash error on uninstall fail when not destroy is not successful' do
    salesforce_application_id = @installing_applications.find_by(name: 'salesforce').id
    salesforce_app_configs = { 'app_name' => 'salesforce', 'oauth_token' => '00D20000000ncmg!AR0AQGav8M8WTp1X4VyoukXjA30.KMD1Aqv459TvXBwlfX7HSh14DW732lEYgODHvuTaBdf2YHu_CM4b4IkOq7ToEK8_oRMn', 'instance_url' => 'https://eu7.salesforce.com' }
    salesforce_application = FactoryBot.build(:installed_application, application_id: salesforce_application_id, configs: salesforce_app_configs)
    salesforce_application.save!
    @account.installed_applications.find_by(application_id: salesforce_application_id).should_not be_nil

    allow_any_instance_of(Integrations::InstalledApplication).to receive(:destroy).and_return(false)
    get :uninstall, params: {
      id: salesforce_application.id
    }
    @account.installed_applications.find_by(application_id: salesforce_application_id).should_not be_nil
    expect(flash[:error]).to eq(I18n.t('flash.application.uninstall.error'))
  end

  it "should fail to uninstall an application" do
    salesforce_application_id = @installing_applications.find_by(name: "salesforce").id
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:destroy).and_raise(StandardError)

    put :install, params: {
      :configs => {"app_name"=>"salesforce", "oauth_token"=>"00D20000000ncmg!AR0AQGav8M8WTp1X4VyoukXjA30.KMD1Aqv459TvXBwlfX7HSh14DW732lEYgODHvuTaBdf2YHu_CM4b4IkOq7ToEK8_oRMn
", "instance_url" => "https://eu7.salesforce.com" },
      :commit => "Enable", 
      :id => salesforce_application_id
    }

    @account.installed_applications.find_by(application_id: salesforce_application_id).should_not be_nil
    salesforce_application = @account.installed_applications.find_by(application_id: salesforce_application_id)

    get :uninstall, params: {
      :id => salesforce_application.id
    }

    @account.installed_applications.find_by(application_id: salesforce_application_id).should_not be_nil

  end

  it "should uninstall an application" do

    salesforce_application_id = @installing_applications.find_by(name: "salesforce").id
    put :install, params: {
      configs: {'app_name' => 'salesforce', 'oauth_token' => '00D20000000ncmg!AR0AQGav8M8WTp1X4VyoukXjA30.KMD1Aqv459TvXBwlfX7HSh14DW732lEYgODHvuTaBdf2YHu_CM4b4IkOq7ToEK8_oRMn',
                'instance_url' => 'https://eu7.salesforce.com' },
      commit: 'Enable',
      id: salesforce_application_id
    }

    salesforce_application = @account.installed_applications.find_by(application_id: salesforce_application_id)

    get :uninstall, params: {
      :id => salesforce_application.id
    }

    @account.installed_applications.find_by(application_id: salesforce_application_id).should be_nil
  end

  it 'should uninstall a msteams application' do
    allow_any_instance_of(Integrations::Msteams::BotMessenger).to receive(:auth_key_to_bot).and_return(true)
    allow_any_instance_of(Integrations::Msteams::BotMessenger).to receive(:remove_auth_key_from_bot).and_return(true)
    ms_teams_application = Integrations::Application.find_by(name: 'msteams')
    ms_config = { inputs: { app_name: 'msteams' } }
    installed_app_data = FactoryBot.build(:installed_application, application: ms_teams_application, account_id: @account.id, configs: ms_config)
    installed_app_data.save

    get :uninstall, params: { id: installed_app_data.reload.id }

    @account.installed_applications.find_by(id: installed_app_data.id).should be_nil
  end

  it 'should enqueue SurveyTriggerChannelDeactivationWorker when csat flag is enabled' do
    allow_any_instance_of(Account).to(receive(:csat_survey_serv?).and_return(true))
    allow_any_instance_of(Integrations::Msteams::BotMessenger).to receive(:auth_key_to_bot).and_return(true)
    allow_any_instance_of(Integrations::Msteams::BotMessenger).to receive(:remove_auth_key_from_bot).and_return(true)
    ms_teams_application = Integrations::Application.find_by(name: 'msteams')
    ms_config = { inputs: { app_name: 'msteams' } }
    installed_app_data = FactoryBot.build(:installed_application, application: ms_teams_application, account_id: @account.id, configs: ms_config)
    installed_app_data.save
    allow(SidekiqWorker).to receive(:enqueue).and_call_original
    expect(SidekiqWorker).to receive(:enqueue).with(Csat::SurveyTriggerChannelDeactivationWorker, anything)
    get :uninstall, params: { id: installed_app_data.reload.id }
    @account.installed_applications.find_by(id: installed_app_data.id).should be_nil
  end

  it 'should not enqueue SurveyTriggerChannelDeactivationWorker when csat flag is disabled' do
    allow_any_instance_of(Account).to(receive(:csat_survey_serv?).and_return(false))
    allow_any_instance_of(Integrations::Msteams::BotMessenger).to receive(:auth_key_to_bot).and_return(true)
    allow_any_instance_of(Integrations::Msteams::BotMessenger).to receive(:remove_auth_key_from_bot).and_return(true)
    ms_teams_application = Integrations::Application.find_by(name: 'msteams')
    ms_config = { inputs: { app_name: 'msteams' } }
    installed_app_data = FactoryBot.build(:installed_application, application: ms_teams_application, account_id: @account.id, configs: ms_config)
    installed_app_data.save
    allow(SidekiqWorker).to receive(:enqueue).and_call_original
    expect(SidekiqWorker).not_to receive(:enqueue).with(Csat::SurveyTriggerChannelDeactivationWorker, anything)
    get :uninstall, params: { id: installed_app_data.reload.id }
    @account.installed_applications.find_by(id: installed_app_data.id).should be_nil
  end

  it 'should uninstall a msteams application and delete meeting entries for ms_teams if meeting flag is enabled' do
    allow_any_instance_of(Integrations::Msteams::BotMessenger).to receive(:auth_key_to_bot).and_return(true)
    allow_any_instance_of(Integrations::Msteams::BotMessenger).to receive(:remove_auth_key_from_bot).and_return(true)
    ms_teams_application = Integrations::Application.find_by(name: 'msteams')
    ms_config = { inputs: { app_name: 'msteams' } }
    installed_app_data = FactoryBot.build(:installed_application, application: ms_teams_application, account_id: @account.id, configs: ms_config)
    installed_app_data.save
    meeting_entry = Itil::CollabMeeting.new(account_id: @account.id, context: @test_ticket, user: @agent, link: 'test-meeting-link.com', subject: 'Test subject')
    meeting_entry.save
    get :uninstall, params: { id: installed_app_data.reload.id }

    @account.installed_applications.find_by(id: installed_app_data.id).should be_nil
    @account.meetings.find_by(context_id: @test_ticket.id).should be_nil
  end

  it "jamf install should fail with wrong password" do
    application_id = @installing_applications.find_by(name: "jamf").id
    allow_any_instance_of(Integrations::JamfConnector).to receive(:check_jamf_status).and_return({status: 401, error: :authenticate})
    put :install, params: {
        :configs => { "domain" => "https://freshworksdev.jamfcloud.com", 
                      "username" => "hodorsquad", 
                      "password" => "wrong_password" },
        :id => application_id }
    @account.installed_applications.find_by(application_id: application_id).should be_nil
    flash[:error].should =~ /Authentication failed. Please re-authenticate the app using the correct credentials./
    expect(response).to redirect_to(%r{/integrations/applications(\?.*)?})
    assert_analytics_data_keys(response.location)
  end

  it "jamf install should fail with wrong domain" do
    application_id = @installing_applications.find_by(name: "jamf").id
    allow_any_instance_of(Integrations::JamfConnector).to receive(:check_jamf_status).and_return({status: 404, error: :domain})
    put :install, params: {
        :configs => { "domain" => "https://wrongdomain.jamfcloud.com", 
                      "username" => "sathappan@freshdesk.com", 
                      "password" => "wrong_password" },
        :id => application_id, 
        :commit => "Enable" }
    @account.installed_applications.find_by(application_id: application_id).should be_nil
    flash[:error].should =~ /Invalid Jamf domain. Please update the app settings./
    expect(response).to redirect_to(%r{/integrations/applications(\?.*)?})
    assert_analytics_data_keys(response.location)
  end

  it "jamf install should fail with exception while checking authenticity" do
    application_id = @installing_applications.find_by(name: "jamf").id
    allow_any_instance_of(Integrations::JamfConnector).to receive(:check_jamf_status).and_raise(StandardError)
    put :install, params: {
        :configs => { "domain" => "https://wrongdomain.jamfcloud.com", 
                      "username" => "sathappan@freshdesk.com", 
                      "password" => "wrong_password" },
        :id => application_id, 
        :commit => "Enable" }
    @account.installed_applications.find_by(application_id: application_id).should be_nil
    expect(response).to redirect_to(%r{/integrations/applications(\?.*)?})
    assert_analytics_data_keys(response.location)
  end

  it "should install box" do
    application_id = @installing_applications.find_by(name: "box").id

    put :install, params: {
        :configs => { },
        :id => application_id, 
        :commit => "Enable" }
    @account.reload.installed_applications.find_by(application_id: application_id).should_not be_nil
    expect(response).to redirect_to(%r{/integrations/applications(\?.*)?})
    assert_analytics_data_keys(response.location)
    @account.reload.installed_applications.find_by(application_id: application_id).destroy
  end

  it "should fail to install freshbooks" do
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:save!).and_raise(StandardError)
    application_id = @installing_applications.find_by(name: "freshbooks").id
    freshbooks_app = @account.installed_applications.find_by(application_id: application_id)
    freshbooks_app.destroy unless freshbooks_app.nil?
    freshbooks_app = @account.installed_applications.find_by(application_id: application_id)
    freshbooks_app.destroy unless freshbooks_app.nil? 
    put :install, params: {"configs"=>{"title"=>"Freshbooks", "api_url"=>"https://example.freshbooks.com/api/2.1/xml-in"}, "commit"=>"Enable", "id"=>"1000"}
    insta_app = @account.installed_applications.find_by(application_id: application_id)
    insta_app.should be_nil
  end

  it "should fail to install freshbooks" do
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:save!).and_return(false)
    application_id = @installing_applications.find_by(name: "freshbooks").id
    put :install, params: {"configs"=>{"title"=>"Freshbooks", "api_url"=>"https://example.freshbooks.com/api/2.1/xml-in"}, "commit"=>"Enable", "id"=>"1000"}
    insta_app = @account.installed_applications.find_by(application_id: application_id)
    insta_app.should be_nil
  end

  it "should install freshbooks" do
    application_id = @installing_applications.find_by(name: "freshbooks").id
    put :install, params: {"configs"=>{"title"=>"Freshbooks", "api_url"=>"https://example.freshbooks.com/api/2.1/xml-in"}, "commit"=>"Enable", "id"=>application_id}
    insta_app = @account.installed_applications.find_by(application_id: application_id)
    insta_app.should_not be_nil
  end

  it "should fail to update freshbooks" do
    application_id = @installing_applications.find_by(name: "freshbooks").id
    put :install, params: { 'configs' => {'title' => 'Freshbooks', 'api_url' => 'https://example.freshbooks.com/api/2.1/xml-in'}, 'commit' => 'Enable', 'id' => application_id}
    insta_app = @account.installed_applications.find_by(application_id: application_id)
    insta_app.should_not be_nil
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:save!).and_raise(StandardError)
    inst_id = insta_app.id
    put :update, params: {"configs"=>{"title"=>"Freshbooks", "api_url"=>"https://example2.freshbooks.com/api/2.1/xml-in"}, "commit"=>"Enable", "id"=>inst_id}
    insta_app = @account.installed_applications.find(inst_id)
    insta_app.configs[:inputs]["api_url"].should be_eql("https://example.freshbooks.com/api/2.1/xml-in")
  end

  it "should update docusign configurations" do
    resp = {}
    resp[:base_url] = "https://freshworks.com/freshservice"
    resp[:account_id] = 1
    allow_any_instance_of(DocusignRest::Client).to receive(:get_account_id).and_return(resp)
    application_id = @installing_applications.find_by(name: "docusign").id
    put :install, params: {"configs"=>{"username" => "admin@freshbugs.com","password" => "admin@fresubugs.com"},"commit" => "Enable", "id" => application_id}
    @installed_docusign_app = Integrations::InstalledApplication.with_name("docusign")
    @installed_docusign_app.last.configs[:inputs]["baseurl"].should be_eql(resp[:base_url])
    @installed_docusign_app.last.destroy
  end

  it "should redirect to app index page when docusign client responded with an error" do
    resp = {}
    resp[:error] = "Incorrect credentials"
    allow_any_instance_of(DocusignRest::Client).to receive(:get_account_id).and_return(resp)
    application_id = @installing_applications.find_by(name: "docusign").id
    put :install, params: {"configs"=>{"username" => "admin@freshbugs.com","password" => "admin@fresubugs.com"},"commit" => "Enable", "id" => application_id}
    response.should redirect_to('/integrations/applications')
  end
    
  it "jira install should fail with wrong password " do
    application_id = @installing_applications.find_by(name: "jira").id
    put :install, params: {
        :configs => { "domain" => "https://freshbugs.atlassian.net", 
                      "title" => "Atlassian Jira", 
                      "username" => "admin@freshbugs.com", 
                      "jira_note" => "rspec Testing Ticket", 
                      "password" => "opmanager123" },
        :id => application_id, 
        :commit => "Enable" }
    @jira_app = Integrations::InstalledApplication.with_name("jira").first
    @jira_app.should_not be_nil
    @jira_app.destroy
  end

  it "jira install should fail with wrong password " do
    application_id = @installing_applications.find_by(name: "jira").id
    resp = {}
    resp[:exception] = true
    allow_any_instance_of(Integrations::JiraIssue).to receive(:authenticate).and_return(resp)
    put :install, params: {
        :configs => { "domain" => "https://freshbugs.atlassian.net", 
                      "title" => "Atlassian Jira", 
                      "username" => "admin@freshbugs.com", 
                      "jira_note" => "rspec Testing Ticket", 
                      "password" => "opmanager123" },
        :id => application_id, 
        :commit => "Enable" }
    expect(response).to redirect_to(%r{/integrations/applications(\?.*)?})
    assert_analytics_data_keys(response.location)
  end

  describe "Asset Label Designer" do

    before(:each) do
      application_id = @installing_applications.find_by(name:  "asset_label_designer").id
      asset_label_designer_app = @account.installed_applications.find_by(application_id: application_id)
      asset_label_designer_app.destroy unless asset_label_designer_app.nil?
      asset_label_designer_app = @account.installed_applications.find_by(application_id: application_id)
      asset_label_designer_app.destroy unless asset_label_designer_app.nil?
    end

    it "should update" do
      application_id = @installing_applications.find_by(name: "asset_label_designer").id
      put :install, params: {
        :configs => {
          "label_width"=>"4", 
          "label_height"=>"2", 
          "labels_per_row"=>"10", 
          "space_between_labels"=>"20",
          "ald_barcode_values"=>"{\"x\":84,\"y\":3,\"H\":133,\"W\":200}", 
          "ald_text_values"=>"{\"x\":60,\"y\":145,\"H\":40,\"W\":268,\"text_value\":\"{{asset.display_name}} - {{asset.asset_tag}}\\n\"}", 
          "ald_image_values"=>""
        },
        :id => application_id
      }
      label_width = 6
      barcode_designer = @account.installed_applications.find_by(application_id: application_id)
      data = {
        :configs => {
          "label_width"=>"#{label_width}", 
          "label_height"=>"2", 
          "labels_per_row"=>"10", 
          "space_between_labels"=>"20",
          "ald_barcode_values"=>"{\"x\":84,\"y\":3,\"H\":133,\"W\":200}", 
          "ald_text_values"=>"{\"x\":60,\"y\":145,\"H\":40,\"W\":268,\"text_value\":\"{{asset.display_name}} - {{asset.asset_tag}}\\n\"}", 
          "ald_image_values"=>""
        },
        :id => barcode_designer.id
      }
      put :update, params: data
      expect(response).to redirect_to(%r{/integrations/applications(\?.*)?})
      assert_analytics_data_keys(response.location)
      expect(flash[:notice]).to be_eql(I18n.t('flash.application.update.success'))
      expect(barcode_designer.reload.configs[:inputs][:label_width].to_i).to be_eql(label_width)
      barcode_designer.destroy
    end

    it "should install with default configurations" do
      application_id = @installing_applications.find_by(name: "asset_label_designer").id
      put :install, params: {
        :configs => {
          "label_width"=>"4", 
          "label_height"=>"2", 
          "labels_per_row"=>"10", 
          "space_between_labels"=>"20",
          "ald_barcode_values"=>"{\"x\":84,\"y\":3,\"H\":133,\"W\":200}", 
          "ald_text_values"=>"{\"x\":60,\"y\":145,\"H\":40,\"W\":268,\"text_value\":\"{{asset.display_name}} - {{asset.asset_tag}}\\n\"}", 
          "ald_image_values"=>""
        },
        :id => application_id
      }
      expect(response).to redirect_to(%r{/integrations/applications(\?.*)?})
      assert_analytics_data_keys(response.location)
      expect(flash[:notice]).to be_eql(I18n.t('flash.application.install.success'))
      barcode_designer = @account.installed_apps_hash[:asset_label_designer]
      expect(barcode_designer).not_to be_nil
      barcode_designer.destroy
    end

    it "should fail on install while entering invalid text" do
      application_id = @installing_applications.find_by(name: "asset_label_designer").id     
      put :install, params: {
        :configs => {
          "label_width"=>"4", 
          "label_height"=>"2", 
          "labels_per_row"=>"10", 
          "space_between_labels"=>"20",
          "ald_barcode_values"=>"{\"x\":84,\"y\":3,\"H\":133,\"W\":200}", 
          "ald_text_values"=>"{\"x\":60,\"y\":145,\"H\":40,\"W\":268,\"text_value\":\"!@#$%^&*()_+=-{}][\":;'\"\"\"'''?><,./\"\"\"\\n\"}", 
          "ald_image_values"=>""
        },
        :id => application_id
      }
      expect(response).to redirect_to("/integrations/applications/#{application_id}")
      expect(flash[:error]).to be_eql(I18n.t('integrations.asset_label_designer.invalid_text_error'))
    end
  end

  context 'when slack_app is destroyed' do
    it 'enqueue service_bot_slack_deregister' do
      expect(SidekiqWorker).to receive(:enqueue).with(
        ServiceBot::ChannelDeregisterWorker,
        configs: installed_application.configs,
        channel: :slack
      )
      installed_application.destroy
    end

    context 'when survey trigger is associated with the slack app' do
      it 'should enqueue SurveyTriggerChannelDeactivationWorker when csat flag is enabled' do
        allow_any_instance_of(Account).to(receive(:csat_survey_serv?).and_return(true))
        allow(SidekiqWorker).to receive(:enqueue).and_call_original
        expect(SidekiqWorker).to receive(:enqueue).with(Csat::SurveyTriggerChannelDeactivationWorker, anything)
        installed_application.destroy
      end

      it 'should not enqueue SurveyTriggerChannelDeactivationWorker when csat flag is disabled' do
        allow_any_instance_of(Account).to(receive(:csat_survey_serv?).and_return(false))
        allow(SidekiqWorker).to receive(:enqueue).and_call_original
        expect(SidekiqWorker).not_to receive(:enqueue).with(Csat::SurveyTriggerChannelDeactivationWorker, anything)
        installed_application.destroy
      end
    end
  end

  context '#check_application_installable' do
    let(:application) { double('Application', name: 'jira') }
    let(:installed_application) { double('InstalledApplication', application: application) }

    before do
      controller.instance_variable_set(:@installing_application, application)
      controller.instance_variable_set(:@installed_application, installed_application)
    end

    it 'returns the installing application name when action is install' do
      params = { action: 'install' }
      allow(controller).to receive(:params).and_return(params)
      controller.instance_variable_set(:@installing_application, application)
      expect(controller.send(:check_application_installable)).to eq('jira')
    end

    it 'returns the installed application name' do
      params = { action: 'update' }
      allow(controller).to receive(:params).and_return(params)
      controller.instance_variable_set(:@installed_application, installed_application)
      expect(controller.send(:check_application_installable)).to eq('jira')
    end
  end

  context '#check_jira_authenticity' do
    let(:application) { double('Application', name: Integrations::InstalledApplicationsController::APP_NAMES[:jira]) }
    let(:installed_application) { double('InstalledApplication', application: application) }
    let(:jira_issue_instance) { double('JiraIssue') }
    let(:params) { { action: 'install', id: 1, configs: { domain: 'https://jira.example.com' } } }

    before do
      allow(controller).to receive(:flash).and_return({})
      allow(controller).to receive(:redirect_to)
      allow(controller).to receive(:params).and_return(params)
      controller.instance_variable_set(:@installing_application, application)
      controller.instance_variable_set(:@installed_application, installed_application)
    end

    it 'sets flash error and redirects to applications index when jira authentication returns exception in response' do
      allow(Integrations::JiraIssue).to receive(:new).and_return(jira_issue_instance)
      allow(jira_issue_instance).to receive(:authenticate).and_return({ exception: true, error: 'Exception:Some error' })

      expect(controller).to receive(:redirect_to).with(controller: 'applications', action: 'index')
      controller.send(:check_jira_authenticity)
      expect(controller.flash[:error]).to include('jira reports the following error')
    end

    it 'sets flash error and redirects to applications index when jira authentication raises an Exception with "Exception:" in message' do
      allow(Integrations::JiraIssue).to receive(:new).and_return(jira_issue_instance)
      allow(jira_issue_instance).to receive(:authenticate).and_raise(Exception.new('Exception:Some error'))

      expect(controller).to receive(:redirect_to).with(controller: 'applications', action: 'index')
      controller.send(:check_jira_authenticity)
      expect(controller.flash[:error]).to include('Jira reports the following error')
    end

    it 'sets flash error and redirects to applications index when jira authentication raises an Exception with "execution expired" in message' do
      allow(Integrations::JiraIssue).to receive(:new).and_return(jira_issue_instance)
      allow(jira_issue_instance).to receive(:authenticate).and_raise(Exception.new('execution expired'))

      expect(controller).to receive(:redirect_to).with(controller: 'applications', action: 'index')
      controller.send(:check_jira_authenticity)
      expect(controller.flash[:error]).to include('Jira reports the following error')
    end

    it 'sets flash error and redirects to applications index when jira authentication raises a generic Exception' do
      allow(Integrations::JiraIssue).to receive(:new).and_return(jira_issue_instance)
      allow(jira_issue_instance).to receive(:authenticate).and_raise(Exception.new('Some other error'))

      expect(controller).to receive(:redirect_to).with(controller: 'applications', action: 'index')
      controller.send(:check_jira_authenticity)
      expect(controller.flash[:error]).to include('Jira reports the following error')
    end

    it 'does not set flash error or redirect when jira authentication is successful' do
      allow(Integrations::JiraIssue).to receive(:new).and_return(jira_issue_instance)
      allow(jira_issue_instance).to receive(:authenticate).and_return({})

      expect(controller).not_to receive(:redirect_to)
      controller.send(:check_jira_authenticity)
      expect(controller.flash[:error]).to be_nil
    end

    it 'does nothing when not a jira app' do
      application = double('Application', name: 'not_jira')
      controller.instance_variable_set(:@installing_application, application)
      expect(Integrations::JiraIssue).not_to receive(:new)
      controller.send(:check_jira_authenticity)
    end
  end

  context 'when @installed_application is nil' do
    let(:controller_instance) { described_class.new }

    before do
      allow(controller_instance).to receive(:params).and_return(action: 'install')
    end

    it 'returns an empty hash' do
      allow(controller_instance).to receive(:instance_variable_get).with(:@installed_application).and_return(nil)
      expect(controller_instance.send(:get_required_details_for_analytics_tracking)).to eq({})
    end
  end

  def assert_analytics_data_keys(redirect_url)
    uri = URI.parse(redirect_url)
    query_params = Rack::Utils.parse_nested_query(uri.query)
    analytics_data_keys = %w[app_name extension_id key type]
    analytics_data = query_params["analytics_data"]
    expect(analytics_data).not_to be_nil, "Analytics Data is empty"
    analytics_data_keys.each do |key|
      expect(analytics_data[key]).not_to be_nil, "#{key} is not present in the analytics_data"
    end
  end
end
