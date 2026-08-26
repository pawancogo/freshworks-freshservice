require 'spec_helper'
require 'rake'
describe OmniauthCallbacksController do
  setup :activate_authlogic

  before(:each) do
    @account.make_current
    login_admin
  end

  context "Chrome connector cases" do
    before do
      allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_create).and_return(:true)
      allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_update).and_return(:true)
      @account.users.create(name: "Sathish Babu", email: "sathish@freshdesk.com")
      @chrome_connector_app = FactoryBot.build(
        :installed_application,
        "application_id" => Integrations::Application.find_by(name: 'chrome-connector').id,
        "account_id"     => @account.id,
        "configs"        => { inputs: {"OAuth2" => ["#{@email}"]}}
      )
      @chrome_connector_app.save
      @iapp_id = @chrome_connector_app.id
      @portal = @account.main_portal
    end

    describe "Chrome connector omniauth callback complete" do
      it "should add a new google account mapped to chrome connector" do
        set_request_values('chrome-connector')
        get :complete, params: { provider: "chrome-connector" }
        Integrations::GoogleAccount.account_exist?(@account, "chrome-connector", "sathish@freshdesk.com").should be_eql(true)
        response.should redirect_to "#{@portal.url_protocol}://#{@portal.host}/integrations/marketplace_apps/chrome-connector/edit"
      end

      it "should not add new account with duplicate email id" do
        set_request_values('chrome-connector')
        get :complete, params: { provider: 'chrome-connector' } # this for mapping
        get :complete, params: { provider: 'chrome-connector' } # this for duplicate error
        Integrations::GoogleAccount.where(email: "sathish@freshdesk.com", installed_application_id: @iapp_id).count.should be_eql(1)
        response.should redirect_to "#{@portal.url_protocol}://#{@portal.host}/integrations/marketplace_apps/chrome-connector/edit?error=already_exist"
      end

      it 'should start fetching chrome devices', :sidekiq_testing_disable do
        Integrations::GoogleAccount.find_by(email: 'sathish@freshdesk.com')&.destroy
        set_request_values('chrome-connector')
        job_count = Sidekiq::Queue.new('heavyjob_agent').size
        get :complete, params: { provider: "chrome-connector" }
        expect(Sidekiq::Queue.new('heavyjob_agent').size).to be_eql(job_count + 1)
      end
    end

    describe "GET failure" do
    end

  end

  context "omniauth test cases" do
    before do
      allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_create).and_return(:true)
      allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_update).and_return(:true)
      @account.users.create(name: "Sathish Babu", email: "sathish@freshdesk.com")
      @portal = @account.main_portal
      @user_id = @agent.id
      allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(:true)
    end

    describe "omniauth callback complete for other apps freshbooks, msteams, office365, salesforce, slack, workflow_max, quickbooks" do
      let(:msteams_installation_handler) { double('MsteamsInstallationHandler') }

      it "should return redirect url for freshbooks" do
        set_request_values_omniauth('freshbooks')
        get :complete, params: { provider: "freshbooks" }
        response.should redirect_to "#{@portal.url_protocol}://#{@portal.host}/a/admin/marketplace/gallery/rd/integrations/freshbooks/new"
      end

      it "should return redirect url for msteams" do
        set_request_values_omniauth('msteams')
        allow_any_instance_of(ServiceBot::MsteamsAppRegistration).to receive(:register_to_channel).and_return(true)
        get :complete, params: { provider: "msteams" }
        response.should redirect_to "#{@portal.url_protocol}://#{@portal.host}/a/admin/msteams/settings?setup=true"
        response.should redirect_to "#{@portal.url_protocol}://#{@portal.host}/a/admin/msteams/settings?setup=true"
      end

      it "should log error when install failed and return redirect url for msteams" do
        set_request_values_omniauth('msteams')
        allow_any_instance_of(Integrations::MsteamsLegacyInstaller).to receive(:msteams_installation_handler).and_return(msteams_installation_handler)
        allow(msteams_installation_handler).to receive(:call).and_return(false)
        allow(msteams_installation_handler).to receive(:error_message).and_return('Unexpected error occured during installation')
        get :complete, params: { provider: "msteams" }
        response.should redirect_to "#{@portal.url_protocol}://#{@portal.host}/integrations/applications"
      end

      it "should log error when install failed and return redirect url for msteams" do
        set_request_values_omniauth('msteams')
        allow_any_instance_of(Integrations::MsteamsLegacyInstaller).to receive(:msteams_installation_handler).and_return(msteams_installation_handler)
        allow(msteams_installation_handler).to receive(:call).and_return(false)
        allow(msteams_installation_handler).to receive(:error_message).and_return('Unexpected error occured during installation')
        get :complete, params: { provider: "msteams" }
        response.should redirect_to "#{@portal.url_protocol}://#{@portal.host}/integrations/applications"
      end

      it "should return redirect url for office365" do
        allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(:true)
        set_request_values_omniauth('office365')
        get :complete, params: { provider: "office365" }
        response.should redirect_to "#{@portal.url_protocol}://#{@portal.host}/a/admin/marketplace/gallery/rd/integrations/office_calendar/new"
      end

      it "should return redirect url for salesforce" do
        url = "/a/admin/marketplace/gallery/rd" if @account.freshid_org_v2_enabled?
        app = @account.installed_app_data(Integrations::Constants::APP_NAMES[:salesforce])
        redirect_url = app.present? ? "#{@portal.url_protocol}://#{@portal.host}#{url}/integrations/salesforce/edit" : "#{@portal.url_protocol}://#{@portal.host}#{url}/integrations/salesforce/new"
        set_request_values_omniauth('salesforce')
        get :complete, params: { provider: "salesforce" }
        response.should redirect_to redirect_url
      end

      it "should return redirect url for slack" do
        url = "/a/admin/marketplace/gallery/rd" if @account.freshid_org_v2_enabled?
        set_request_values_omniauth('slack')
        get :complete, params: { provider: "slack" }
        response.should redirect_to "#{@portal.url_protocol}://#{@portal.host}#{url}/integrations/slack_v2/new"
      end

      it "should return redirect url for workflow_max" do
        url = "/a/admin/marketplace/gallery/rd" if @account.freshid_org_v2_enabled?
        set_request_values_omniauth('workflow_max')
        get :complete, params: { provider: "workflow_max" }
        response.should redirect_to "#{@portal.url_protocol}://#{@portal.host}#{url}/integrations/workflow_max/new"
      end

      it "should return redirect url for quickbooks" do
        url = "/a/admin/marketplace/gallery/rd" if @account.freshid_org_v2_enabled?
        set_request_values_omniauth("quickbooks")
        get :complete, params: { provider: "quickbooks" }
        response.should redirect_to "#{@portal.url_protocol}://#{@portal.host}#{url}/integrations/applications/oauth_install/quickbooks"
      end
    end
  end
  # Gmail mailbox callback test cases

  context "Gmail Mailbox cases" do
    before_all do
      @gmail_app = Integrations::Application.find_by(name: 'gmail')
      @iapp_id = @gmail_app.id
      @portal = @account.main_portal
      @user_id = @agent.id
    end

    describe "Google Mailbox configuration using OAuth" do
      it "should run complete flow after successful authentication" do
        set_request_values('gmail')
        return_to_url = "#{request.protocol}://#{request.host}/admin/email_configs/new?scope=incoming_and_outgoing&reply_email=sathish@freshdesk.com"
        session[:return_to] = return_to_url
        get :complete, params: { provider: 'gmail' }
        response.should redirect_to return_to_url
      end
    end
  end

  # Outlook mailbox callback test cases

  context "Outlook Mailbox cases" do
    before_all do
      @outlook_app = Integrations::Application.find_by(name: 'outlook')
      @iapp_id = @outlook_app.id
      @portal = @account.main_portal
      @user_id = @agent.id
    end

    describe "Outlook Mailbox configuration using OAuth" do
      it "should run complete flow after successful authentication" do
        set_request_values('outlook')
        return_to_url = "#{request.protocol}://#{request.host}/admin/email_configs/new?scope=incoming_and_outgoing&reply_email=sathish@freshdesk.com"
        session[:return_to] = return_to_url
        get :complete, params: { provider: 'outlook' }
        response.should redirect_to return_to_url
      end
    end

    describe "Outlook Mailbox configuration using OAuth in ms graph" do
      it "should run complete flow after successful authentication for incoming and outgoing" do
        set_request_values('outlook')
        return_to_url = "#{request.protocol}://#{request.host}/admin/email_configs/new?scope=incoming_and_outgoing&reply_email=sathish@freshdesk.com&connection_type=ms-graph"
        session[:return_to] = return_to_url
        get :complete, params: { provider: 'outlook' }
        response.should redirect_to return_to_url
      end
      it "should run complete flow after successful authentication for outgoing" do
        set_request_values('outlook')
        return_to_url = "#{request.protocol}://#{request.host}/admin/email_configs/new?scope=outgoing_only&reply_email=sathish@freshdesk.com&connection_type=ms-graph"
        session[:return_to] = return_to_url
        get :complete, params: { provider: 'outlook' }
        response.should redirect_to return_to_url
      end
    end
  end

  def set_request_values(provider)
    origin = "id=#{@account.id}&portal_id=#{@account.main_portal.id}&iapp_id=#{@iapp_id}"
    origin += "&user_id=#{@user_id}" if @user_id
    @request.env["omniauth.origin"] = origin

    @request.env["omniauth.auth"] = OmniAuth::AuthHash.new(
    {
      credentials: {
        expires: true,
        expires_at: '1403449470',
        refresh_token: 'dummytoken',
        'token' => 'dummytoken'
      },
      extra: {
        raw_info: { email: 'sathish@freshdesk.com',
          family_name: 'Babu',
          gender: 'male',
          given_name: 'Sathish',
          hd: 'freshdesk.com',
          id: '102416485588144939702',
          link: 'https://plus.google.com/102416485588144939702',
          locale: 'en',
          name: 'Sathish Babu',
          picture: 'https://lh3.googleusercontent.com/-gmWGnkpBsXU/AAAAAAAAAAI/AAAAAAAAACE/l4RmjyYB_z4/photo.jpg',
          verified_email: true
        }
      },
      info: {
        email: 'sathish@freshdesk.com',
        first_name: 'Sathish',
        image: 'https://lh3.googleusercontent.com/-gmWGnkpBsXU/AAAAAAAAAAI/AAAAAAAAACE/l4RmjyYB_z4/photo.jpg',
        last_name: 'Babu',
        name: 'Sathish Babu'
      },
      'provider' => provider,
      uid: '102416485588144939702'
    })
  end

  def set_request_values_omniauth(provider)
    origin = "id=#{@account.id}&portal_id=#{@account.main_portal.id}&iapp_id=#{@iapp_id}"
    origin += "&user_id=#{@user_id}" if @user_id
    @request.env["omniauth.origin"] = origin

    @request.env["omniauth.auth"] = OmniAuth::AuthHash.new(
      {
        credentials: {
          expires: true,
          expires_at: '1403449470',
          refresh_token: 'dummytoken',
          token: 'dummytoken'
        },
        extra: {
          raw_info: { email: 'sathish@freshdesk.com',
                      family_name: 'Babu',
                      gender: 'male',
                      given_name: 'Sathish',
                      hd: 'freshdesk.com',
                      id: '102416485588144939702',
                      link: 'https://plus.google.com/102416485588144939702',
                      locale: 'en',
                      name: 'Sathish Babu',
                      picture: 'https://lh3.googleusercontent.com/-gmWGnkpBsXU/AAAAAAAAAAI/AAAAAAAAACE/l4RmjyYB_z4/photo.jpg',
                      verified_email: true,
                      groups: [{'business_id': 1}],
                      bot_info: { bot_access_token: 'dummytoken'}
          }
        },
        info: {
          email: 'sathish@freshdesk.com',
          first_name: 'Sathish',
          image: 'https://lh3.googleusercontent.com/-gmWGnkpBsXU/AAAAAAAAAAI/AAAAAAAAACE/l4RmjyYB_z4/photo.jpg',
          last_name: 'Babu',
          name: 'Sathish Babu'
        },
        'provider' => provider,
        uid: '102416485588144939702'
      })
  end

  # onedrive endpoint cases

  context "OneDrive cases" do
    before_all do
      @onedrive_app = Integrations::Application.find_by(name: 'one_drive')
      @iapp_id = @onedrive_app.id
      @portal = @account.main_portal
      @user_id = @agent.id
    end

    describe "When onedrive is installed and call back endpoint is called" do
      it "should render the onedrive html js" do
        get :attachment_callback, params: { provider: 'onedrive' }
        response.status.should eql 200
      end
    end
  end

end
