require 'spec_helper'

RSpec.describe Integrations::ApplicationsController do
  include MemcacheKeys
  include ApplicationsHelper

  setup :activate_authlogic

  before do
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_delete).and_return(:true)
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_update).and_return(:true)
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_create).and_return(:true)
    @new_application = FactoryBot.build(:application, 
                                    :name => "Test Application",
                                    :listing_order => 24,
                                    :options => {
                                      :script => "<div></div>",
                                      :display_in_pages => ["helpdesk_tickets_show_page_side_bar"],
                                      :oauth_url => "/auth/test_integration?origin=id%3D{{account_id}}",
                                      :keys_order => [:api_key, :application_update],
                                      :api_key => { :type => :text, :required => true,
                                                      :label => "integrations.new_application.api_key",
                                                      :info => "integrations.new_application.api_key_info"}
                                                  },
                                    :application_type => "freshplug",
                                    :account_id => @account.id)
    @new_application.save(validate: false)
    @widget = FactoryBot.build(:widget, :application_id => @new_application.id)
    @widget.save(:validate => false)
    @new_installed_app = FactoryBot.build(:installed_application, :application_id => @new_application.id,
                                              :account_id => @account.id,
                                              :configs => { :inputs => { "refresh_token" => "7977697105566556112", 
                                                            "oauth_token" => "61837911-03ab-485a-9903-fb6dbbbf7b46", 
                                                            "uid" => "roshiniphilip@gmail.com"}
                                                          }
                                              )
    @google_contacts_app = FactoryBot.build(
                                              :installed_application,
                                              application_id: Integrations::Application.find_by(name: 'google_contacts').id,
                                              account_id: @account.id,
                                              configs: { inputs: { OAuth2: [] } }
                                            )
    @google_contacts_app.save(:validate => false)
    @new_installed_app.save(validate: false)
  end

  before(:each) do
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_delete).and_return(:true)
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_update).and_return(:true)
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_create).and_return(:true)
    allow_any_instance_of(Integrations::ApplicationsController).to receive(:allowed_to_access?).and_return(true)
    @primary_workspace = Workspace.primary_workspace.make_current
    allow_any_instance_of(Account).to receive(:encrypt_marketplace_gallery_data).and_return(false)
    @account.reload.make_current
    ci_role = @account.roles.find_by(name: 'Account Admin')&.id
    accessible_workspace = @primary_workspace
    ws_info = {
      workspace_info: [
        { workspace_id: accessible_workspace.display_id, observer_of: [], member_of: [], roles:[{ role_id: ci_role }] }
      ]
    }
    agent = add_test_esm_agent(@account, ws_info)
    log_in(agent)
  end

  it "renders the application index template" do
    get 'index'
    response.should render_template "integrations/applications/index"
  end

  it "should install surveymonkey application and redirect to edit(configurable)" do
    provider = "surveymonkey"
    set_redis_key(provider, surveymonkey_params(provider))
    post 'oauth_install', params: { :id => provider }
    get_redis_key(provider).should be_nil
    installed_app = Integrations::InstalledApplication.with_name(provider).first
    installed_app.should_not be_nil
    installed_app.destroy
    response.should redirect_to edit_integrations_installed_application_path(installed_app)
  end

  it "should install slack application and redirect to edit(configurable)" do
    provider = "slack"
    set_redis_key(provider, slack_params(provider))
    post 'oauth_install', params: { :id => provider }
    get_redis_key(provider).should be_nil
    installed_app = Integrations::InstalledApplication.with_name(provider)
    installed_app.should_not be_nil
    installed_app.first.destroy
    response.should redirect_to "/integrations/applications" 
  end

  it "should update oauth token of installed app" do
    provider = "Test Application"
    access_token = OAuth2::AccessToken.new(OAuth2::Client.new("token_aaa","secret_aaa"), "token_aaa")
    allow_any_instance_of(Integrations::ApplicationsController).to receive(:get_oauth2_access_token)
      .with(provider, @new_installed_app[:configs][:inputs]["refresh_token"], provider)
      .and_return(access_token)
    post 'oauth_install', params: { :id => provider }
    # @new_installed_app.reload
    # @new_installed_app[:configs][:inputs]['oauth_token'].should eql "token_aaa"
    controller.instance_variable_get(:@installed_app)[:configs][:inputs]['oauth_token'].should eql "token_aaa"
    response.should redirect_to "/integrations/applications"
  end

  it "should install salesforce application using oauth token from redis" do
    provider = "salesforce"
    set_redis_key(provider, salesforce_params(provider))
    post 'oauth_install', params: { :id => provider, :install => true, :contacts => ["Name","Id","Account_Id"], 
          :leads => ["Name","Id"], :accounts => ["Name","Id"], :contact_labels => "Full Name,Contact ID,Account ID", 
          :lead_labels => "Full Name,Lead ID", :account_labels => "Account Name,Account ID" }
    get_redis_key(provider).should be_nil
    Integrations::InstalledApplication.with_name(provider).should_not be_nil
    response.should redirect_to "/integrations/applications"
  end

  it "should redirect to google contacts configuration page" do
    allow_any_instance_of(Integrations::GoogleAccount).to receive(:fetch_all_google_groups).and_return([Integrations::GoogleGroup.new] * 5)
    provider = "google_contacts"
    set_redis_key(provider, google_contacts_params(provider,@google_contacts_app.id))
    post 'oauth_install', params: { :id => provider }
    controller.instance_variable_get("@google_account").save
    response.should render_template("integrations/google_accounts/edit")
  end

  it "should redirect to edit configuration page of the app" do 
    allow_any_instance_of(Integrations::GoogleAccount).to receive(:fetch_all_google_groups).and_return([Integrations::GoogleGroup.new] * 5)
    provider = "google_contacts"
    set_redis_key(provider, google_contacts_params(provider,@google_contacts_app.id))
    post 'oauth_install', params: { id: provider }
    controller.instance_variable_get('@google_account').save

    # email error case here
    post 'oauth_install', params: { :id => provider }
    flash[:error].should eql "This email has already been configured. You cannot add the same email again."
    response.should redirect_to edit_integrations_installed_application_path(@google_contacts_app.id)
  end

  it "should send feature request" do
    allow_any_instance_of(CustomMailer).to receive(:post).and_return(:true)
    post 'feature_request', params: { :message => "Rspec test. please ignore!" }
    response.status.should eql(200)
  end

  # Start of Test case for app/models/integrations/application.rb#oauth_provider
  describe 'oauth provider integration' do
    it 'uses google_oauth2 provider for google calendar oauth flow' do
      provider = 'google_calendar'
      google_calendar_app = Integrations::Application.find_by(name: provider)
      google_installed_app = FactoryBot.build(:installed_application,
        application_id: google_calendar_app.id,
        account_id: @account.id,
        configs: { inputs: { 'refresh_token' => 'google_refresh_token' } }
      )
      google_installed_app.save(validate: false)

      access_token = OAuth2::AccessToken.new(OAuth2::Client.new('token_aaa', 'secret_aaa'), 'token_aaa')

      allow_any_instance_of(Integrations::ApplicationsController).to receive(:get_oauth2_access_token)
        .with('google_oauth2', 'google_refresh_token', provider)
        .and_return(access_token)

      post 'oauth_install', params: { id: provider }
      expect(controller.instance_variable_get(:@installed_app)[:configs][:inputs]['oauth_token']).to eq('token_aaa')
      expect(response).to redirect_to '/integrations/applications'
    end

    it 'uses application name as provider for standard oauth flow' do
      provider = 'Test Application'
      access_token = OAuth2::AccessToken.new(OAuth2::Client.new('token_aaa', 'secret_aaa'), 'token_aaa')

      allow_any_instance_of(Integrations::ApplicationsController).to receive(:get_oauth2_access_token)
        .with(provider, @new_installed_app[:configs][:inputs]['refresh_token'], provider)
        .and_return(access_token)

      post 'oauth_install', params: { id: provider }
      expect(controller.instance_variable_get(:@installed_app)[:configs][:inputs]['oauth_token']).to eq('token_aaa')
      expect(response).to redirect_to '/integrations/applications'
    end
  end
  # End of Test case for app/models/integrations/application.rb#oauth_provider

end