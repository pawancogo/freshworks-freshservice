require 'spec_helper'
describe Integrations::YammerController do
  setup :activate_authlogic

  before(:each) do
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_create).and_return(:true)
    log_in(@agent)
  end

  def install_yammer
    application = Integrations::Application.find_by(name: "yammer")
    @yammer_app = FactoryBot.build(:installed_application, 
      "application_id" => application.id,
      "account_id" => @account.id, 
      "configs" => {}
    )
    @yammer_app.save(validate: false)
  end

  before do
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_create).and_return(:true)
    install_yammer
    credentials = {"access_token"=>"test_token"}
    Integrations::UserCredential.add_or_update(@yammer_app, @agent.id, credentials)
  end

  describe "#install" do
    it "should redirect to install url" do
      url = "#{AppConfig[:yammer][Rails.env]["url"]}#{@account.host}&us=#{@agent.email}"
      get :install
      response.should redirect_to url
    end
  end

  describe "#set_session_and_by_pass_request" do
    it "should set session" do
      get :set_session_and_by_pass_request, params: { origin: "test.com", us: "test" }
      yammer_keys = AppConfig[:yammer][Rails.env]
      @yammer_client = Yammer::OAuth2Client.new(yammer_keys["client_id"],yammer_keys["client_secret"])
      session[:full_domain].should eql "test.com"
      session[:user].should eql "test"
      response.should redirect_to @yammer_client.webserver_authorization_url
    end
  end

  def generate_stubs
    @test_response_hash ||= {}
    test_response = Yammer::ApiResponse.new(nil, @test_response_hash.to_json, 200)
    allow_any_instance_of(Yammer::ApiResponse).to receive(:body).and_return(@test_response_hash)
    response_mock = OpenStruct.new
    response_mock.body = @test_response_hash.to_json
    allow_any_instance_of(Yammer::OAuth2Client).to receive(:access_token_from_authorization_code).and_return(response_mock)
    user_test_response = Yammer::ApiResponse.new(nil, @test_response_hash, 200)
    allow_any_instance_of(Yammer::Client).to receive(:current_user).and_return(test_response)

    import_users_response_mock = OpenStruct.new
    import_users_response_mock.body = [{
        contact: {
          email_addresses: [{address: Faker::Internet.email}]
        },
        full_name: Faker::Name.name
      },{
        contact: {
          email_addresses: [{address: Faker::Internet.email}]
        },
        full_name: Faker::Name.name
      }]
    allow_any_instance_of(Yammer::Client).to receive(:all_users).and_return(import_users_response_mock)
  end


  describe "#import_users" do
    it "should import users" do
      @domain = Faker::Lorem.words(number: 1).join
      @uid = Faker::Lorem.words(number: 4).join("-")
      @test_response_hash = { access_token: {token: "test_token"}, email: "test@freshservice.com",id: @uid, name: "test", network_name: @domain }
      generate_stubs
      get :import_users
      expect(response).to be_successful
      assigns(:user_emails).size.should eql 2
    end
  end

  describe "#callback_yammer" do
    before(:each) do
      allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_create).and_return(:true)
    end

    before do
      @domain = Faker::Lorem.words(number: 1).join
      @uid = Faker::Lorem.words(number: 4).join("-")
      @test_response_hash = { access_token: {token: "test_token"}, email: "test@freshservice.com",id: @uid, name: "test", network_name: @domain }
      generate_stubs
    end

    context "with EUC account" do
      it "should redirect to euc url" do
        shard = ShardMapping.fetch_by_domain(@account.full_domain)
        shard.update_attribute(:pod_info, "podeucentral1")
        code = "123"
        user = "test"
        session[:user] = user
        session[:full_domain] = @account.full_domain
        get :callback_yammer, params: {
          full_domain: @account.full_domain,
          user: user,
          code: code
        }
        eupod_url = "http://#{@account.full_domain}/auth/yammer/callback?code=#{code}&full_domain=#{@account.full_domain}&user=#{user}"
        response.should redirect_to eupod_url
        shard.update_attribute(:pod_info, "poduseast1")
      end
    end

    context "without Yammer installed" do
      it "should redirect to yammer callback" do
        allow_any_instance_of(Integrations::YammerController).to receive(:check_pods).and_return(PodConfig['CURRENT_POD'])
        allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_delete).and_return(:true)
        @account.installed_applications.with_name("yammer").destroy_all
        generate_stubs
        get :callback_yammer, params: {
          full_domain: @account.full_domain,
          user: @agent.email,
          code: "123"
        }
        protocol = @account.url_protocol
        host = @account.full_domain
        url = "#{protocol}://#{host}/yammer/import"
        response.should redirect_to url
        install_yammer
      end

      it "should redirect to yammer callback with Exception" do
        allow_any_instance_of(Integrations::YammerController).to receive(:check_pods).and_raise(Exception.new('text'))
        allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_delete).and_return(:true)
        @account.installed_applications.with_name("yammer").destroy_all
        generate_stubs
        begin
          get :callback_yammer, params: {
            full_domain: @account.full_domain,
            user: @agent.email,
            code: "123"
          }
        rescue
        end
      end
    end

  end


  describe "#import_yammer_users" do #need to check failing
    it "should enqueue resque job to import users" do
      prev_job_count = Sidekiq::Queue.new(Import::ImportGoogleUsers).size
      get :import_yammer_users, params: {user: @agent}
      flash[:notice].should eql I18n.t('google_import.started')
      Sidekiq::Worker.jobs.select{ |process_id, thread_id|
        if process_id == Import::ImportGoogleUsers
          prev_job_count += 1
        end
      }
      response.should redirect_to integrations_applications_url
    end
  end
end
