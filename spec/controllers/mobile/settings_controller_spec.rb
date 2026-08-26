require 'spec_helper'

class MobileControllerClass
  extend Freshid::MobileControllerMethods

  def self.current_account
    Account.current
  end

  def self.current_portal
    Account.current.main_portal
  end

  def self.freshid_authorize_callback_url(host)
    'http:://www.redirecturl.com'
  end

  def self.generate_authorize_callback_url(host)
    'http:://www.redirecturl.com'
  end
end

describe Mobile::SettingsController do
  include AttachmentHelper
  include MobileHelper

 	before(:each) do
    @account.make_current
    api_login
    stub_attachment_virus_check
  end

  it "should return feature privileges" do
    user = add_test_agent(@account)
    get :mobile_pre_loader
    json_response.should include("view_ci")
  end

  it "should return current account POD's iris host" do
    domain = @account.full_domain
    @request.headers['jws-token'] = token_generator domain
    get :mobile_configurations
    expect(json_response['config_meta'].keys).to include('iris_notification_url')
    expect(json_response['config_meta']['iris_notification_url']).to eq(IrisNotificationsConfig['host'])
    json_response["attestation"]["fs_integrity"].should be_eql true
    json_response["attestation"]["ctsProfileMatch"].should be_eql true
    json_response["attestation"]["basicIntegrity"].should be_eql true
  end

  it "should return asset attachment properties for the account" do
    domain = @account.full_domain
    @request.headers['jws-token'] = token_generator domain
    get :mobile_configurations
    expect(json_response['config_meta'].keys).to include('asset')
    expect(json_response['config_meta']['asset'].keys).to include('is_attach_ci_visible')
    expect(json_response['config_meta']['asset'].keys).to include('portal_ci_search_enabled')
    expect(json_response['config_meta']['asset']['is_attach_ci_visible']).to eq(Helpdesk::TicketField.is_attach_ci_visible?(@account))
    expect(json_response['config_meta']['asset']['portal_ci_search_enabled']).to eq(Helpdesk::TicketField.portal_ci_search_enabled?(@account))
  end

  it "should return asset attachment properties as false if cmdb feature is not available" do
    domain = @account.full_domain
    @request.headers['jws-token'] = token_generator domain
    feature_deleted = false
    if @account.features_included?(FeatureConstants::CMDB)
      @account.remove_feature(FeatureConstants::CMDB)
      feature_deleted = true
    end
    get :mobile_configurations
    expect(json_response['config_meta'].keys).to include('asset')
    expect(json_response['config_meta']['asset'].keys).to include('is_attach_ci_visible')
    expect(json_response['config_meta']['asset'].keys).to include('portal_ci_search_enabled')
    expect(json_response['config_meta']['asset']['is_attach_ci_visible']).to eq(false)
    expect(json_response['config_meta']['asset']['portal_ci_search_enabled']).to eq(false)
    @account.add_feature(FeatureConstants::CMDB) if feature_deleted
  end

  it "should be invalid mobile login without domain" do
    time = DateTime.now.strftime('%Q')
    sha = OpenSSL::HMAC.hexdigest('sha512',MobileConfig['secret_key'],time)
    header_params =  {:times => time, :id => sha}.to_json
    @request.headers['Request-Id'] = header_params
    mapping = ShardMapping.where(account_id: @account.id).first
    get :mobile_login
    json_response["result_code"].should be_eql 3
    json_response["attestation"] == {}
  end

  it "should return regional domain if version is v2 for non us region" do
    val = DomainMapping.create({account_id:Faker::Number.number(digits: 4), portal_id: Faker::Number.number(digits: 4), domain:Faker::Internet.domain_name })
    params = {
        shard_name: 'Shard2',
        status: 200,
        pod_info: 'podeucentral1',
        region: 'euc-central1',
        account_id: val.account_id
      }
    ShardMapping.create(params)
    time = DateTime.now.strftime('%Q')
    sha = OpenSSL::HMAC.hexdigest('sha512', MobileConfig['secret_key'], time)
    header_params = { times: time, id: sha}.to_json
    @request.headers['Request-Id'] = header_params
    @request.headers['jws-token'] = token_generator val.domain
    get :mobile_login, params: {cname: val.domain, version: 'v2'}
    json_response["result_code"].should be_eql 3
    json_response["regional_domain"].should be_eql "http://localhost.freshgenie.com"
  end

  it "should handle nil values if version is given as nil ,number , other than v2" do
    redirect_uri = "http://localhost.freshgenie.com@mobile_redirect_podeucentral1"
    val = DomainMapping.create({account_id:Faker::Number.number(digits: 4), portal_id: Faker::Number.number(digits: 4), domain:Faker::Internet.domain_name })
    params = {
        shard_name: 'Shard2',
        status: 200,
        pod_info: 'podeucentral1',
        region: 'euc-central1',
        account_id: val.account_id
      }
    ShardMapping.create(params)
    time = DateTime.now.strftime('%Q')
    sha = OpenSSL::HMAC.hexdigest('sha512', MobileConfig['secret_key'], time)
    header_params = { times: time, id: sha}.to_json
    @request.headers['Request-Id'] = header_params
    @request.headers['jws-token'] = token_generator val.domain
    get :mobile_login, params: {cname: val.domain, version: nil}
    expect(response.body).to include redirect_uri
    get :mobile_login, params: {cname: val.domain, version: Faker::Number.number(digits: 4)}
    expect(response.body).to include redirect_uri
    get :mobile_login, params: {cname: val.domain, version: "V2"}
    expect(response.body).to include redirect_uri
    get :mobile_login, params: {cname: val.domain, version: Faker::Lorem.words(number: 1).join}
    expect(response.body).to include redirect_uri
  end

  it "should return mobile redirect uri if version is not passed for non US region" do
    val = DomainMapping.create({account_id:Faker::Number.number(digits: 4), portal_id: Faker::Number.number(digits: 4), domain:Faker::Internet.domain_name })
    params = {
        shard_name: 'Shard2',
        status: 200,
        pod_info: 'podeucentral1',
        region: 'eu-central1',
        account_id: val.account_id
      }
    ShardMapping.create(params)
    time = DateTime.now.strftime('%Q')
    sha = OpenSSL::HMAC.hexdigest('sha512', MobileConfig['secret_key'], time)
    header_params = { times: time, id: sha}.to_json
    @request.headers['Request-Id'] = header_params
    @request.headers['jws-token'] = token_generator val.domain
    get :mobile_login, params: {cname: val.domain}
    expect(response.body).to include "http://localhost.freshgenie.com@mobile_redirect_podeucentral1"
  end

  it "when pod config is not present" do
    PodConfig['CURRENT_POD'] = Faker::Internet.domain_name
    val = DomainMapping.create({account_id:Faker::Number.number(digits: 4), portal_id: Faker::Number.number(digits: 4), domain:Faker::Internet.domain_name })
    params = {
        shard_name: 'Shard2',
        status: 200,
        pod_info: 'podeucentral1',
        region: 'eu-central1',
        account_id: val.account_id
      }
    ShardMapping.create(params)
    time = DateTime.now.strftime('%Q')
    sha = OpenSSL::HMAC.hexdigest('sha512', MobileConfig['secret_key'], time)
    header_params = { times: time, id: sha}.to_json
    @request.headers['Request-Id'] = header_params
    @request.headers['jws-token'] = token_generator val.domain
    get :mobile_login, params: {cname: val.domain}
    expect(response.status).to eq 204
    PodConfig['CURRENT_POD'] = "poduseast1"
  end

  it "should valid mobile login with domain" do
    domain = @account.full_domain
    time = DateTime.now.strftime('%Q')
    sha = OpenSSL::HMAC.hexdigest('sha512',MobileConfig['secret_key'],time)
    header_params =  {:times => time, :id => sha}.to_json
    @request.headers['Request-Id'] = header_params
    @request.headers['jws-token'] = token_generator domain
    get :mobile_login, params: { cname: domain }
    json_response["result_code"].should be_eql 1
    expect(json_response['target_url']).to eq(@account.full_domain)
    json_response["attestation"]["fs_integrity"].should be_eql true
    json_response["attestation"]["ctsProfileMatch"].should be_eql true
    json_response["attestation"]["basicIntegrity"].should be_eql true
  end

  it "post logout redirect uri mobile login without cname" do
    time = DateTime.now.strftime('%Q')
    sha = OpenSSL::HMAC.hexdigest('sha512', MobileConfig['secret_key'], time)
    header_params = {times: time, id: sha}.to_json
    @request.headers['Request-Id'] = header_params
    @request.headers['jws-token'] = token_generator 'localhost.freshgenie.com'
    allow_any_instance_of(Account).to receive(:freshid_post_logout_redirect?).and_return(true)
    allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
    get :mobile_login, params: {cname: 'localhost.freshgenie.com'}
    json_response["org_v2_logout_url"].match?(/\bclient_id=[^&?]+\b/).should be_eql true
  end

  it "post logout redirect uri mobile login with cname" do
    time = DateTime.now.strftime('%Q')
    sha = OpenSSL::HMAC.hexdigest('sha512', MobileConfig['secret_key'], time)
    header_params = {times: time, id: sha}.to_json
    @request.headers['Request-Id'] = header_params
    @request.headers['jws-token'] = token_generator 'localhost.freshgenie.com'
    allow_any_instance_of(Account).to receive(:freshid_post_logout_redirect?).and_return(true)
    allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
    allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
    allow_any_instance_of(Account).to receive(:skip_portal_cname_chk?).and_return(true)
    allow_any_instance_of(Fcm::ApiWrapper).to receive(:create_certificate).and_return({status: true})
    allow_any_instance_of(Portal).to receive(:enqueue_ssl_status_poller).and_return(true)
    allow_any_instance_of(Portal).to receive(:create_cert).and_return(true)
    stub_user = @account.users.first || @account.system_user_from_cache
    stub_user = double('User', id: 1) if stub_user.blank?
    allow(User).to receive(:current).and_return(stub_user)
    @portal = Portal.new({name: "#{Faker::Lorem.words(number: 1).join}", account_id: @account.id, portal_url: "test.fs.com" })
    @portal.save!
    allow(controller).to receive(:current_portal).and_return(@portal)
    get :mobile_login, params: {cname: 'localhost.freshgenie.com'}
    json_response["org_v2_logout_url"].match?(/\bclient_id=[^&?]+\b/).should be_eql true
    json_response["org_v2_logout_url"].match?(/\bhd=[^&?]+\b/).should be_eql true
  end

  it "should invalid mobile login with invalid jws-token" do
    time = DateTime.now.strftime('%Q')
    sha = OpenSSL::HMAC.hexdigest('sha512',MobileConfig['secret_key'],time)
    header_params =  {:times => time, :id => sha}.to_json
    @request.headers['Request-Id'] = header_params
    @request.headers['jws-token'] = "yJhbGciOiJSUzI1NiIsIng1YyI6WyJNSUlGa2pDQ0JIcWdBd"
    get :mobile_login, params: {cname: 'localhost.freshgenie.com'}
    json_response["result_code"].should be_eql 1
    json_response["attestation"]["fs_integrity"].should be_eql false
  end

  it "should valid mobile login" do
    @request.headers['Request-Id'] = nil
    get :mobile_login
    json_response["result_code"].should be_eql 3
    json_response["attestation"] == {}
  end

  it "should be invalid mobile login when there is sha mis match" do
    time1 = DateTime.now.strftime('%Q')
    time2 = (DateTime.now + 1.hour).strftime('%Q')
    sha = OpenSSL::HMAC.hexdigest('sha512',MobileConfig['secret_key'],time2)
    header_params =  {:times => time1, :id => sha}.to_json
    @request.headers['Request-Id'] = header_params
    get :mobile_login, params: {cname: 'localhost.freshgenie.com'}
    json_response["result_code"].should be_eql 0
    json_response["attestation"] == {}
  end

  context "Play Integrity Cases" do
    it "should invalid mobile login with invalid play integrity invalid SHA" do
      time = DateTime.now.strftime('%Q')
      domain = 'localhost.freshgenie.com'
      sha = OpenSSL::HMAC.hexdigest('sha512',MobileConfig['secret_key'],time)
      header_params =  {:times => time, :id => sha}.to_json
      @request.headers['Request-Id'] = header_params
      @request.headers['jws-token'] = play_integrity_token_generator domain
      google_response = get_stub_invalid_sha
      allow_any_instance_of(RestClient::Request).to receive(:execute).and_return(google_response)
      allow(Google::Auth::DefaultCredentials).to receive(:make_creds).and_return(double('credentials', fetch_access_token!: { "access_token" => SecureRandom.hex(16) }))
      get :mobile_login, params: {cname: domain, play_integrity: true}
      json_response["result_code"].should be_eql 1
      json_response["attestation"]["fs_integrity"].should be_eql false
    end
    it "should invalid mobile login with invalid play integrity expired token" do
      time = DateTime.now.strftime('%Q')
      domain = 'localhost.freshgenie.com'
      sha = OpenSSL::HMAC.hexdigest('sha512',MobileConfig['secret_key'],time)
      header_params =  {:times => time, :id => sha}.to_json
      @request.headers['Request-Id'] = header_params
      @request.headers['jws-token'] = play_integrity_token_generator domain
      google_response = get_stub_invalid_timestamp_resp
      allow_any_instance_of(RestClient::Request).to receive(:execute).and_return(google_response)
      allow(Google::Auth::DefaultCredentials).to receive(:make_creds).and_return(double('credentials', fetch_access_token!: { "access_token" => SecureRandom.hex(16) }))
      get :mobile_login, params: {cname: domain, play_integrity: true}
      json_response["result_code"].should be_eql 1
      json_response["attestation"]["fs_integrity"].should be_eql false
    end
    it "should invalid mobile login with  play integrity invalid pkg" do
      time = DateTime.now.strftime('%Q')
      domain = 'abc.com'
      sha = OpenSSL::HMAC.hexdigest('sha512',MobileConfig['secret_key'],time)
      header_params =  {:times => time, :id => sha}.to_json
      @request.headers['Request-Id'] = header_params
      @request.headers['jws-token'] = play_integrity_token_generator domain
      google_response = get_stub_invalid_pkg
      shard_mapping = ShardMapping.new(account_id: nil, shard_name: Sharding.all_shards.first, status: 200, pod_info: PodConfig['CURRENT_POD'], region: 'us-east-1')
      allow(ShardMapping).to receive(:lookup_with_domain).and_return(shard_mapping)
      allow(Account).to receive(:find).and_return(nil)
      allow_any_instance_of(RestClient::Request).to receive(:execute).and_return(google_response)
      allow(Google::Auth::DefaultCredentials).to receive(:make_creds).and_return(double('credentials', fetch_access_token!: { "access_token" => SecureRandom.hex(16) }))
      get :mobile_login, params: {cname: domain, play_integrity: true}
      json_response["result_code"].should be_eql 1
      json_response["attestation"]["fs_integrity"].should be_eql false
    end
    it "should valid mobile login with  play integrity valid token" do
      time = DateTime.now.strftime('%Q')
      domain = 'localhost.freshgenie.com'
      sha = OpenSSL::HMAC.hexdigest('sha512',MobileConfig['secret_key'],time)
      header_params =  {:times => time, :id => sha}.to_json
      @request.headers['Request-Id'] = header_params
      @request.headers['jws-token'] = play_integrity_token_generator domain
      google_response = get_stub_success_resp
      allow_any_instance_of(RestClient::Request).to receive(:execute).and_return(google_response)
      allow(Google::Auth::DefaultCredentials).to receive(:make_creds).and_return(double('credentials', fetch_access_token!: { "access_token" => SecureRandom.hex(16) }))
      get :mobile_login, params: {cname: domain, play_integrity: true}
      json_response["result_code"].should be_eql 1
      json_response["attestation"]["fs_integrity"].should be_eql true
      json_response["attestation"]["ctsProfileMatch"].should be_eql true
      json_response["attestation"]["basicIntegrity"].should be_eql true
    end
    it "should valid mobile login with  play integrity valid token" do
      time = DateTime.now.strftime('%Q')
      domain = 'localhost.freshgenie.com'
      sha = OpenSSL::HMAC.hexdigest('sha512',MobileConfig['secret_key'],time)
      header_params =  {:times => time, :id => sha}.to_json
      @request.headers['Request-Id'] = header_params
      @request.headers['jws-token'] = play_integrity_token_generator domain
      google_response = get_stub_success_resp
      allow_any_instance_of(RestClient::Request).to receive(:execute).and_return(google_response)
      allow(Google::Auth::DefaultCredentials).to receive(:make_creds).and_return(double('credentials', fetch_access_token!: { "access_token" => SecureRandom.hex(16) }))
      get :mobile_login, params: {cname: domain, play_integrity: true}
      json_response["result_code"].should be_eql 1
      json_response["attestation"]["fs_integrity"].should be_eql true
      json_response["attestation"]["ctsProfileMatch"].should be_eql true
      json_response["attestation"]["basicIntegrity"].should be_eql true
    end
    it "should invalid mobile login with  play integrity api call fails" do
      time = DateTime.now.strftime('%Q')
      domain = 'localhost.freshgenie.com'
      sha = OpenSSL::HMAC.hexdigest('sha512',MobileConfig['secret_key'],time)
      header_params =  {:times => time, :id => sha}.to_json
      @request.headers['Request-Id'] = header_params
      @request.headers['jws-token'] = play_integrity_token_generator domain
      allow_any_instance_of(RestClient::Request).to receive(:execute).and_raise(RestClient::BadRequest)
      allow(Google::Auth::DefaultCredentials).to receive(:make_creds).and_return(double('credentials', fetch_access_token!: { "access_token" => SecureRandom.hex(16) }))
      get :mobile_login, params: {cname: domain, play_integrity: true}
      json_response["result_code"].should be_eql 1
      json_response["attestation"]["fs_integrity"].should be_eql false
    end
    it "should invalid mobile login with  play integrity api call return nil response" do
      time = DateTime.now.strftime('%Q')
      domain = 'localhost.freshgenie.com'
      sha = OpenSSL::HMAC.hexdigest('sha512',MobileConfig['secret_key'],time)
      header_params =  {:times => time, :id => sha}.to_json
      @request.headers['Request-Id'] = header_params
      @request.headers['jws-token'] = play_integrity_token_generator domain
      allow(Google::Auth::DefaultCredentials).to receive(:make_creds).and_return(double('credentials', fetch_access_token!: { "access_token" => SecureRandom.hex(16) }))
      allow_any_instance_of(RestClient::Request).to receive(:execute).and_return("{}")
      get :mobile_login, params: {cname: domain, play_integrity: true}
      json_response["result_code"].should be_eql 1
      json_response["attestation"]["fs_integrity"].should be_eql false
    end
    it "should invalid mobile login with  play integrity api call return nil token payload" do
      time = DateTime.now.strftime('%Q')
      domain = 'localhost.freshgenie.com'
      sha = OpenSSL::HMAC.hexdigest('sha512',MobileConfig['secret_key'],time)
      header_params =  {:times => time, :id => sha}.to_json
      @request.headers['Request-Id'] = header_params
      @request.headers['jws-token'] = play_integrity_token_generator domain
      allow(Google::Auth::DefaultCredentials).to receive(:make_creds).and_return(double('credentials', fetch_access_token!: { "access_token" => SecureRandom.hex(16) }))
      allow_any_instance_of(RestClient::Request).to receive(:execute).and_return("{\n  \"tokenPayloadExternal\": {\n} \n }")
      get :mobile_login, params: {cname: domain, play_integrity: true}
      json_response["result_code"].should be_eql 1
      json_response["attestation"]["fs_integrity"].should be_eql false
    end
    it "should invalid mobile login with  play integrity api call return nil token request payload" do
      time = DateTime.now.strftime('%Q')
      domain = 'localhost.freshgenie.com'
      sha = OpenSSL::HMAC.hexdigest('sha512',MobileConfig['secret_key'],time)
      header_params =  {:times => time, :id => sha}.to_json
      @request.headers['Request-Id'] = header_params
      @request.headers['jws-token'] = play_integrity_token_generator domain
      allow(Google::Auth::DefaultCredentials).to receive(:make_creds).and_return(double('credentials', fetch_access_token!: { "access_token" => SecureRandom.hex(16) }))
      allow_any_instance_of(RestClient::Request).to receive(:execute).and_return(get_stub_without_request_details)
      get :mobile_login, params: {cname: domain, play_integrity: true}
      json_response["result_code"].should be_eql 1
      json_response["attestation"]["fs_integrity"].should be_eql false
    end
    it "should invalid mobile login with  play integrity api call return without timestamp" do
      time = DateTime.now.strftime('%Q')
      domain = 'localhost.freshgenie.com'
      sha = OpenSSL::HMAC.hexdigest('sha512',MobileConfig['secret_key'],time)
      header_params =  {:times => time, :id => sha}.to_json
      @request.headers['Request-Id'] = header_params
      @request.headers['jws-token'] = play_integrity_token_generator domain
      allow(Google::Auth::DefaultCredentials).to receive(:make_creds).and_return(double('credentials', fetch_access_token!: { "access_token" => SecureRandom.hex(16) }))
      allow_any_instance_of(RestClient::Request).to receive(:execute).and_return(get_stub_no_time_stamp)
      get :mobile_login, params: {cname: domain, play_integrity: true}
      json_response["result_code"].should be_eql 1
      json_response["attestation"]["fs_integrity"].should be_eql false
    end
    it "should invalid mobile login without play integrity token" do
      time = DateTime.now.strftime('%Q')
      domain = 'localhost.freshgenie.com'
      sha = OpenSSL::HMAC.hexdigest('sha512',MobileConfig['secret_key'],time)
      header_params =  {:times => time, :id => sha}.to_json
      @request.headers['Request-Id'] = header_params
      get :mobile_login, params: {cname: domain, play_integrity: true}
      json_response["result_code"].should be_eql 1
      json_response["attestation"]["fs_integrity"].should be nil
    end
    it "should invalid mobile login for circuit breaker" do
      time = DateTime.now.strftime('%Q')
      domain = 'localhost.freshgenie.com'
      sha = OpenSSL::HMAC.hexdigest('sha512',MobileConfig['secret_key'],time)
      header_params =  {:times => time, :id => sha}.to_json
      @request.headers['Request-Id'] = header_params
      @request.headers['jws-token'] = play_integrity_token_generator domain
      allow(Google::Auth::DefaultCredentials).to receive(:make_creds).and_return(double('credentials', fetch_access_token!: { "access_token" => SecureRandom.hex(16) }))
      allow_any_instance_of(Circuitbox::CircuitBreaker).to receive(:run) do |&block|
        raise Circuitbox::OpenCircuitError.new(:google_play_integrity) if block
      end
      get :mobile_login, params: {cname: domain, play_integrity: true}
      json_response["result_code"].should be_eql 1
      json_response["attestation"]["fs_integrity"].should be_eql false
    end
  end

  it "should return template" do
    user = add_test_agent(@account)
    get :email_template, params: {:templateType => 'service_request_approval'}
    json_response.should include("template")
  end

  describe "Custom Translations" do

    it "should return module names for mobile if feature is present" do
      begin
        @account.features.multi_language.create
        CustomTranslate.enable!
        @account.enable_pirate_language!
        create_sample_attachment_for_module_names_translation
        domain = @account.full_domain
        @request.headers['jws-token'] = token_generator domain
        get :mobile_configurations
        expect(response).to be_successful
        response.body.should =~ /custom_translations/
        response.body.should =~ /Service Request Test/
        response.body.should =~ /Tickets Test/
        response.body.should =~ /Incidents Test/
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      ensure
        Itil::Attachment.translation_for('en').destroy!
        @account.features.multi_language.destroy!
        @account.clear_pirate_language!
        CustomTranslate.disable!
      end
    end

    it "should return the default module names for mobile if feature is not present" do
      begin
        @account.features.multi_language.create
        CustomTranslate.enable!
        @account.enable_pirate_language!
        create_sample_attachment_for_module_names_translation
        @account.clear_pirate_language!
        domain = @account.full_domain
        @request.headers['jws-token'] = token_generator domain
        get :mobile_configurations
        expect(response).to be_successful
        response.body.should =~ /custom_translations/
        response.body.should =~ /Service Request/   # Default value of Service Request
        response.body.should =~ /Tickets/           # Default value of Tickets
        response.body.should =~ /Incidents/         # Default value of Incidents
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      ensure
        Itil::Attachment.translation_for('en').destroy!
        @account.features.multi_language.destroy!
        CustomTranslate.disable!
      end
    end

    it "should valid mobile org v2 mobile parameters" do
      allow_any_instance_of(Account).to receive(:er_server_side_session_mgmt?).and_return(true)
      time = DateTime.now.strftime('%Q')
      sha = OpenSSL::HMAC.hexdigest('sha512', MobileConfig['secret_key'], time)
      header_params = {times: time, id: sha}.to_json
      @request.headers['Request-Id'] = header_params
      token = token_generator 'localhost.freshgenie.com'
      body = {"jws-token" => token, "cname" => "localhost.freshgenie.com"}.to_json
      Rails.logger.info("domain V2 body: #{body.to_str}")
      post :mobile_login, params: {}, body: body
      json_response["result_code"].should be_eql 1
      json_response["org_v2_client_id"].should be_eql FRESH_ID_V2_CONFIG[:mobile_auth_client_id_v2]
      expect(json_response["server_side_session_client_id"]).to eq(FRESH_ID_V2_CONFIG[:mobile_server_side_session_client_id])

    end

    it "should return both org_v2_client_id and server_side_session_client_id for backward compatibility" do
      allow_any_instance_of(Account).to receive(:er_server_side_session_mgmt?).and_return(true)
      time = DateTime.now.strftime('%Q')
      sha = OpenSSL::HMAC.hexdigest('sha512', MobileConfig['secret_key'], time)
      header_params = {times: time, id: sha}.to_json
      @request.headers['Request-Id'] = header_params
      token = token_generator 'localhost.freshgenie.com'
      body = {"jws-token" => token, "cname" => "localhost.freshgenie.com"}.to_json

      post :mobile_login, params: {}, body: body

      # Both fields should be present
      expect(json_response["org_v2_client_id"]).not_to be_nil
      expect(json_response["server_side_session_client_id"]).not_to be_nil

      # Both fields should have correct values
      expect(json_response["org_v2_client_id"]).to eq(FRESH_ID_V2_CONFIG[:mobile_auth_client_id_v2])
      expect(json_response["server_side_session_client_id"]).to eq(FRESH_ID_V2_CONFIG[:mobile_server_side_session_client_id])
    end

    it "should not return server_side_session_client_id when feature flag is disabled" do
      allow_any_instance_of(Account).to receive(:er_server_side_session_mgmt?).and_return(false)
      time = DateTime.now.strftime('%Q')
      sha = OpenSSL::HMAC.hexdigest('sha512', MobileConfig['secret_key'], time)
      header_params = {times: time, id: sha}.to_json
      @request.headers['Request-Id'] = header_params
      token = token_generator 'localhost.freshgenie.com'
      body = {"jws-token" => token, "cname" => "localhost.freshgenie.com"}.to_json

      post :mobile_login, params: {}, body: body

      # org_v2_client_id should be present
      expect(json_response["org_v2_client_id"]).not_to be_nil
      expect(json_response["org_v2_client_id"]).to eq(FRESH_ID_V2_CONFIG[:mobile_auth_client_id_v2])

      # server_side_session_client_id should NOT be present
      expect(json_response).not_to have_key("server_side_session_client_id")
    end
  end

  describe "Server Side Session Management" do
    it "should not return server_side_session_client_id for GET mobile_login when er_server_side_session_mgmt is disabled" do
      allow_any_instance_of(Account).to receive(:er_server_side_session_mgmt?).and_return(false)
      time = DateTime.now.strftime('%Q')
      sha = OpenSSL::HMAC.hexdigest('sha512', MobileConfig['secret_key'], time)
      header_params = {times: time, id: sha}.to_json
      @request.headers['Request-Id'] = header_params
      @request.headers['jws-token'] = token_generator 'localhost.freshgenie.com'
      get :mobile_login, params: {cname: 'localhost.freshgenie.com'}
      json_response["result_code"].should be_eql 1
      expect(json_response["org_v2_client_id"]).not_to be_nil
      expect(json_response["org_v2_client_id"]).to eq(FRESH_ID_V2_CONFIG[:mobile_auth_client_id_v2])
      # server_side_session_client_id must be absent when feature flag is off
      expect(json_response).not_to have_key("server_side_session_client_id")
    end

  end

  describe 'Default SSO Redirect and Auth Cases' do
    context 'Freshid V2 cases' do
      before_all do
        RSpec::Mocks.with_temporary_scope do
          @temp = @account
          Account.reset_current_account
          freshid_exception_message = ''
          begin
            @freshid_v2_account = Account.where('freshid_account_id is not null').first
            if @freshid_v2_account.nil?
              @freshid_v2_account = create_test_account('Freshid V2 Account', 'freshidv2-account-test', freshid_v2_account: true)
              @freshid_account_created = true
            end
            @account = @freshid_v2_account
            @freshid_v2_account.make_current
            allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
            @skip_freshid_test_cases = true if @freshid_v2_account.organisation.nil?
          rescue => e
            @skip_freshid_test_cases = true
            freshid_exception_message = e.message
            @account = @temp
            @account.make_current
          end
          skip("FreshID Server Down !! Skipping !! - Message - #{freshid_exception_message}") if @skip_freshid_test_cases
        end
      end

      after(:all) do
        RSpec::Mocks.with_temporary_scope do
          @account = @temp
          @account.make_current
        end
      end

      it 'Test mobile login for a V2 account' do
        response = MobileControllerClass.freshid_v2_mobile_authorize_url(@freshid_v2_account, @freshid_v2_account.main_portal)
        expect(response).to match("\/oauth\/authorize")
        expect(response).to match("redirecturl")
      end

      it 'Check default sso for mobile url' do
        portal = @freshid_v2_account.main_portal
        portal_preferences = portal.preferences
        payload = {}
        payload['id'] = Faker::Number.number(digits: 10).to_i
        payload['uri'] = "https://#{Account.current.organisation_domain}/sp/SAML/356058714028148175/login"
        payload['display_name'] = 'Azure AD Before'
        portal_preferences['sso_redirect'] = payload
        portal.update_column(:preferences, portal_preferences)
        response = MobileControllerClass.freshid_v2_mobile_login_url
        expect(response).to match("\/SAML")
        expect(response).to match("356058714028148175")
      end
    end
  end

  describe 'Encourage User to Download Mobile APP via Web Page' do
    context 'Public cases' do
      it 'Get QR Code to Download App' do
        install_app_url = "#{Account.current.url_protocol}://#{Account.current.full_domain}/install-app"
        qr_code = RQRCode::QRCode.new(install_app_url)
        qr_code_png = qr_code.as_png(
            bit_depth: 1,
            border_modules: 0,
            color_mode: ChunkyPNG::COLOR_GRAYSCALE,
            color: 'black',
            file: nil,
            fill: 'white',
            module_px_size: 6,
            resize_exactly_to: false,
            resize_gte_to: false,
            size: 140
        )
        expected_response = Base64.encode64(qr_code_png.to_s)
        get :get_qr_code
        expect(response).to be_successful
        response_json = JSON.parse(response.body)
        expect(response_json).to be_eql(expected_response)
      end

      it 'redirect user to app store' do
        store_request = @request.user_agent
        begin
          @request.user_agent = "Freshservice_Native_Android"
          get :install_app
          expect(response).to redirect_to Mobile::Constants::ANDROID_MOBILE_APP_DOWNLOAD_LINK
        ensure
          @request.user_agent = store_request
        end
      end

      it 'redirect user to Apple App Store' do
        store_request = @request.user_agent
        begin
          @request.user_agent = "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_7_5) AppleWebKit/537.36\
                                    (KHTML, like Gecko) Chrome/32.0.1700.107 Safari/537.36"
          get :install_app
          expect(response).to redirect_to Mobile::Constants::IPHONE_MOBILE_APP_DOWNLOAD_LINK
        ensure
          @request.user_agent = store_request
        end
      end
    end
  end

  describe 'mobile_configurations_v2 endpoint for ESM enabled accounts' do

    it 'should give appropriate response when itil, cmdb features are not present' do

      @account.remove_feature(:itil_modules)
      @account.remove_feature(:cmdb)
      @account.remove_feature(:contract)
      domain = @account.full_domain
      scopes = {}
      @agent.workspace_privileges.each do |workspace_privilege|
        scopes[workspace_privilege.workspace_id] = workspace_privilege.get_scope
      end
      @request.headers['jws-token'] = token_generator domain
      get :mobile_configurations_v2
      response_body = JSON.parse(response.body)
      response_body["userdetail"]["user"]["agent_scopes"]["1"].keys.should_not include("asset")
      response_body["userdetail"]["user"]["agent_scopes"]["1"].keys.should_not include("contract")
      response_body["userdetail"]["user"]["agent_scopes"]["1"].keys.should_not include("problem")
      response_body["userdetail"]["user"]["agent_scopes"]["1"].keys.should_not include("change")
      response_body["userdetail"]["user"]["agent_scopes"]["1"].keys.should_not include("release")
      expect(response).to be_successful
    ensure

    end

    it 'should return the boolean where the user has the respective permissions with one workspace' do

      @agent.workspace_privileges.clear
      domain = @account.full_domain
      workspace_ids = @account.workspaces.map(&:display_id)
      scopes = {}
      @agent.workspace_privileges.each do |workspace_privilege|
        scopes[workspace_privilege.workspace_id] = workspace_privilege.get_scope
      end
      agent_group_mappings = @agent.groups.select(:workspace_id, :id)
      user_group_ids = agent_group_mappings.each_with_object({}) { |agent_group_mapping, user_group_id_hash| (user_group_id_hash[agent_group_mapping.workspace_id] ||= []).push(agent_group_mapping.id) }
      @request.headers['jws-token'] = token_generator domain
      get :mobile_configurations_v2
      response_body = JSON.parse(response.body)
      permissions = %w(can_delete_ticket can_view_contacts can_delete_contact can_edit_ticket_properties can_view_solutions can_merge_or_split_tickets can_reply_ticket manage_scenarios can_view_time_entries
                    can_edit_time_entries can_forward_ticket can_edit_conversation can_manage_tickets can_manage_contact can_view_changes can_create_changes can_edit_changes
                    can_delete_changes can_view_ci can_manage_ci can_delete_ci admin_tasks)
      permissions.each do |permission|
        expect(response_body["userdetail"]["user"][permission]).to be_truthy
      end
      expect(response_body["userdetail"]["user"]["agent_scopes"]).to eq(JSON.parse(scopes.to_json))
      expect(response_body["userdetail"]["user"]["user_group_ids"]).to eq(JSON.parse(user_group_ids.to_json))
      expect(response).to be_successful
    ensure

    end
  end

  it 'should return the boolean where the user has the respective permissions with one workspace with old endpoint' do

    domain = @account.full_domain
    primary_workspace_id = @account.workspaces.primary_workspace&.display_id
    scopes = {}
    scopes = @agent.workspace_privileges.find_by(workspace_id: primary_workspace_id).get_scope if @agent.workspace_privileges.map(&:workspace_id).include?(primary_workspace_id)
    user_group_ids = @agent.groups.where(workspace_id: primary_workspace_id).ids
    @request.headers['jws-token'] = token_generator domain
    get :mobile_configurations
    response_body = JSON.parse(response.body)
    permissions = %w(can_delete_ticket can_view_contacts can_delete_contact can_edit_ticket_properties can_view_solutions can_merge_or_split_tickets can_reply_ticket manage_scenarios can_view_time_entries
                  can_edit_time_entries can_forward_ticket can_edit_conversation can_manage_tickets can_manage_contact can_view_changes can_create_changes can_edit_changes
                  can_delete_changes can_view_ci can_manage_ci can_delete_ci admin_tasks)
    permissions.each do |permission|
      expect(response_body["userdetail"]["user"][permission]).to be_truthy
    end
    expect(response_body["userdetail"]["user"]["agent_scopes"]).to eq(JSON.parse(scopes.to_json))
    expect(response_body["userdetail"]["user"]["user_group_ids"]).to eq(JSON.parse(user_group_ids.to_json))
    expect(response).to be_successful
  ensure

  end

  it 'should return the boolean where the user has the respective permissions with one workspace with old endpoint with primary_workspace entry' do

    domain = @account.full_domain
    primary_workspace_id = @account.workspaces.primary_workspace&.display_id
    scopes = @agent.workspace_privileges.find_or_create_by(workspace_id: primary_workspace_id).get_scope
    @request.headers['jws-token'] = token_generator domain
    get :mobile_configurations
    response_body = JSON.parse(response.body)
    expect(response_body["userdetail"]["user"]["agent_scopes"]).to eq(JSON.parse(scopes.to_json))
    expect(response).to be_successful
  ensure

  end

  it 'should return the boolean where the user has the respective permissions with one workspace with old endpoint without primary_workspace' do

    domain = @account.full_domain
    @account.workspaces.primary_workspace&.destroy
    @request.headers['jws-token'] = token_generator domain
    allow_any_instance_of(Account).to receive(:primary_workspace).and_return(nil)
    get :mobile_configurations
    response_body = JSON.parse(response.body)
    expect(response_body["userdetail"]["user"]["agent_scopes"]).to eq({})
    expect(response).to be_successful
  ensure

  end

  describe 'mobile_configurations endpoint for deleted user' do
    it 'should handle deleted user with one workspace' do

      domain = @account.full_domain
      scopes = {}
      @agent.workspace_privileges.each do |workspace_privilege|
        scopes[workspace_privilege.workspace_id] = workspace_privilege.get_scope
      end
      allow_any_instance_of(User).to receive(:deleted?).and_return(true)
      @request.headers['jws-token'] = token_generator domain
      get :mobile_configurations_v2
      response_body = JSON.parse(response.body)
      expect(response_body["userdetail"]["user"]["can_manage_contact"]).to eq([])
      expect(response).to be_successful
    ensure

    end
  end
  describe 'should send all portals data as response in mobile_configurations_v2 ' do
    before(:each) do
      allow_any_instance_of(Account).to receive(:skip_portal_cname_chk?).and_return(true)
      domain = @account.full_domain
      @request.headers['jws-token'] = token_generator domain
    end

    it 'single portal without cname' do
      get :mobile_configurations
      response_body = JSON.parse(response.body)
      expect(response_body["userdetail"]["account"]["portals"].length).to eq(1)
      expect(response_body["userdetail"]["account"]["portals"][0]["portal_url"]).to be_nil
      expect(response).to be_successful
    end

    it 'single portal with cname' do
      allow_any_instance_of(Fcm::ApiWrapper).to receive(:create_certificate).and_return({status: true})
      allow_any_instance_of(Portal).to receive(:enqueue_ssl_status_poller).and_return(true)
      allow_any_instance_of(Portal).to receive(:create_cert).and_return(true)
      portal = @account.portals.first
      portal.portal_url = 'fs.com'
      portal.save!
      get :mobile_configurations
      response_body = JSON.parse(response.body)
      expect(response_body["userdetail"]["account"]["portals"].length).to eq(1)
      expect(response_body["userdetail"]["account"]["portals"][0]["portal_url"]).to eq('fs.com')
      expect(response).to be_successful
    end

    it 'multiple portals' do
      allow_any_instance_of(Fcm::ApiWrapper).to receive(:create_certificate).and_return({status: true})
      allow_any_instance_of(Portal).to receive(:enqueue_ssl_status_poller).and_return(true)
      allow_any_instance_of(Portal).to receive(:create_cert).and_return(true)
      stub_user = @account.users.first || @account.system_user_from_cache
      stub_user = double('User', id: 1) if stub_user.blank?
      allow(User).to receive(:current).and_return(stub_user)
      portal1 = Portal.new({name: "#{Faker::Lorem.words(number: 1).join}", account_id: @account.id, portal_url: "#{Faker::Internet.domain_name}.com" })
      portal2 = Portal.new({name: "#{Faker::Lorem.words(number: 1).join}", account_id: @account.id, portal_url: "#{Faker::Internet.domain_name}.com" })
      portal3 = Portal.new({name: "#{Faker::Lorem.words(number: 1).join}", account_id: @account.id, portal_url: "#{Faker::Internet.domain_name}.com" })
      portal1.save!
      portal2.save!
      portal3.save!
      get :mobile_configurations
      response_body = JSON.parse(response.body)
      expect(response_body["userdetail"]["account"]["portals"].length).to eq(4)
      expect(response).to be_successful
    end
  end

  describe 'mobile_configurations endpoint for blocked user' do
    it 'should handle blocked user with one workspace' do

      domain = @account.full_domain
      allow_any_instance_of(User).to receive(:blocked?).and_return(true)
      @request.headers['jws-token'] = token_generator domain
      get :mobile_configurations_v2
      response_body = JSON.parse(response.body)
      expect(response_body["userdetail"]["user"]["can_manage_contact"]).to eq([])
      expect(response).to be_successful
    ensure

    end
  end

  it "should whitelisted attachment properties for the account" do
    Config.whitelisted_attachment_extensions = { whitelisted_attachment_extensions: ['.pdf', '.txt'], allow_empty_extension: true}
    Config.clear_cache_for(:whitelisted_attachment_extensions)
    domain = @account.full_domain
    @request.headers['jws-token'] = token_generator domain
    get :mobile_configurations
    expect(json_response['config_meta'].keys).to include('attachment')
    expect(json_response['config_meta']['attachment'].keys).to eq(%w(whitelisted_extensions_enabled whitelisted_extensions allow_empty_extensions))
    expect(json_response['config_meta']['attachment']['whitelisted_extensions_enabled']).to eq(true)
    expect(json_response['config_meta']['attachment']['whitelisted_extensions']).to eq(['.pdf', '.txt'])
    expect(json_response['config_meta']['attachment']['allow_empty_extensions']).to eq(true)
  ensure
    Config.clear_cache_for(:whitelisted_attachment_extensions)
    Config.destroy_whitelisted_attachment_extensions!
  end

  it 'should return isOccasionalAgent and isDaypassConsumed as false for the account ' do
    allow_any_instance_of(User).to receive(:day_pass_granted_on).and_return(false)
    allow_any_instance_of(User).to receive(:occasional_agent?).and_return(false)
    domain = @account.full_domain
    @request.headers['jws-token'] = token_generator domain
    get :mobile_configurations
    response_body = JSON.parse(response.body)
    expect(response_body["userdetail"]["user_properties"]["isOccasionalAgent"]).to eq(false)
    expect(response_body["userdetail"]["user_properties"]["isDaypassConsumed"]).to eq(false)
    expect(response).to be_successful
  end

  it 'should return isOccasionalAgent and isDaypassConsumed as true for the account ' do
    allow_any_instance_of(User).to receive(:day_pass_granted_on).and_return(true)
    allow_any_instance_of(User).to receive(:occasional_agent?).and_return(true)
    domain = @account.full_domain
    @request.headers['jws-token'] = token_generator domain
    get :mobile_configurations
    response_body = JSON.parse(response.body)
    expect(response_body["userdetail"]["user_properties"]["isOccasionalAgent"]).to eq(true)
    expect(response_body["userdetail"]["user_properties"]["isDaypassConsumed"]).to eq(true)
    expect(response).to be_successful
  end

  it 'should return isOccasionalAgent as true and isDaypassConsumed as false for the account ' do
    allow_any_instance_of(User).to receive(:day_pass_granted_on).and_return(false)
    allow_any_instance_of(User).to receive(:occasional_agent?).and_return(true)
    domain = @account.full_domain
    @request.headers['jws-token'] = token_generator domain
    get :mobile_configurations
    response_body = JSON.parse(response.body)
    expect(response_body["userdetail"]["user_properties"]["isOccasionalAgent"]).to eq(true)
    expect(response_body["userdetail"]["user_properties"]["isDaypassConsumed"]).to eq(false)
    expect(response).to be_successful
  end

  it 'should return isOccasionalAgent as false and isDaypassConsumed as true for the account ' do
    allow_any_instance_of(User).to receive(:day_pass_granted_on).and_return(true)
    allow_any_instance_of(User).to receive(:occasional_agent?).and_return(false)
    domain = @account.full_domain
    @request.headers['jws-token'] = token_generator domain
    get :mobile_configurations
    response_body = JSON.parse(response.body)
    expect(response_body["userdetail"]["user_properties"]["isOccasionalAgent"]).to eq(false)
    expect(response_body["userdetail"]["user_properties"]["isDaypassConsumed"]).to eq(true)
    expect(response).to be_successful
  end

  it "falls back to main portal when cname matches no portal url" do
    custom_domain = "mobile-fallback-#{SecureRandom.hex(4)}.example.com"
    DomainMapping.create!(domain: custom_domain, account_id: @account.id, portal_id: @account.main_portal.id)

    time = DateTime.now.strftime('%Q')
    sha = OpenSSL::HMAC.hexdigest('sha512', MobileConfig['secret_key'], time)
    header_params = { times: time, id: sha }.to_json
    @request.headers['Request-Id'] = header_params
    @request.headers['jws-token'] = token_generator custom_domain
    get :mobile_login, params: { cname: custom_domain }
    expect(json_response['result_code']).to eq(1)
    expect(json_response['target_url']).to eq(@account.full_domain)
  end

  it "uses account.full_domain as target_url when cname matches main portal domain (case-insensitive)" do
    main_domain = @account.full_domain
    mixed_case_cname = main_domain.swapcase
    shard_mapping = ShardMapping.lookup_with_domain(main_domain)
    skip 'shard mapping missing for account domain' if shard_mapping.blank?

    allow(ShardMapping).to receive(:lookup_with_domain).with(mixed_case_cname).and_return(shard_mapping)

    time = DateTime.now.strftime('%Q')
    sha = OpenSSL::HMAC.hexdigest('sha512', MobileConfig['secret_key'], time)
    header_params = { times: time, id: sha }.to_json
    @request.headers['Request-Id'] = header_params
    @request.headers['jws-token'] = token_generator mixed_case_cname
    get :mobile_login, params: { cname: mixed_case_cname }

    expect(json_response['result_code']).to eq(1)
    expect(json_response['target_url']).to eq(main_domain)
  end

  it "uses portal.host as target_url when cname matches a non-main portal" do
    requested_domain = "secondary-#{SecureRandom.hex(4)}.example.com"
    allow_any_instance_of(Fcm::ApiWrapper).to receive(:create_certificate).and_return({ status: true })
    allow_any_instance_of(Portal).to receive(:enqueue_ssl_status_poller).and_return(true)
    allow_any_instance_of(Portal).to receive(:create_cert).and_return(true)
    allow_any_instance_of(Account).to receive(:skip_portal_cname_chk?).and_return(true)

    stub_user = @account.users.first || double('User', id: 1)
    allow(User).to receive(:current).and_return(stub_user)

    secondary_portal = nil
    portal_domain = nil
    Sharding.select_shard_of(@account.id) do
      secondary_portal = Portal.create!(
        name: "Secondary #{Faker::Lorem.words(number: 1).join}",
        account_id: @account.id,
        portal_url: requested_domain,
        main_portal: false
      )
      portal_domain = secondary_portal.portal_url
    end

    allow(Sharding).to receive(:run_on_replica).and_yield

    time = DateTime.now.strftime('%Q')
    sha = OpenSSL::HMAC.hexdigest('sha512', MobileConfig['secret_key'], time)
    header_params = { times: time, id: sha }.to_json
    @request.headers['Request-Id'] = header_params
    @request.headers['jws-token'] = token_generator portal_domain
    get :mobile_login, params: { cname: portal_domain }

    expect(json_response['result_code']).to eq(1)
    expect(json_response['target_url']).to eq(portal_domain)
  end

  it "returns blank target_url when resolved non-main portal host is blank" do
    requested_domain = "secondary-blank-host-#{SecureRandom.hex(4)}.example.com"
    allow_any_instance_of(Fcm::ApiWrapper).to receive(:create_certificate).and_return({ status: true })
    allow_any_instance_of(Portal).to receive(:enqueue_ssl_status_poller).and_return(true)
    allow_any_instance_of(Portal).to receive(:create_cert).and_return(true)
    allow_any_instance_of(Account).to receive(:skip_portal_cname_chk?).and_return(true)

    stub_user = @account.users.first || double('User', id: 1)
    allow(User).to receive(:current).and_return(stub_user)

    secondary_portal = nil
    portal_domain = nil
    Sharding.select_shard_of(@account.id) do
      secondary_portal = Portal.create!(
        name: "Secondary #{Faker::Lorem.words(number: 1).join}",
        account_id: @account.id,
        portal_url: requested_domain,
        main_portal: false
      )
      portal_domain = secondary_portal.portal_url
    end

    allow_any_instance_of(Portal).to receive(:host).and_wrap_original do |method, *args|
      portal = method.receiver
      (portal.id == secondary_portal.id) ? '' : method.call(*args)
    end

    allow(Sharding).to receive(:run_on_replica).and_yield

    time = DateTime.now.strftime('%Q')
    sha = OpenSSL::HMAC.hexdigest('sha512', MobileConfig['secret_key'], time)
    header_params = { times: time, id: sha }.to_json
    @request.headers['Request-Id'] = header_params
    @request.headers['jws-token'] = token_generator portal_domain
    get :mobile_login, params: { cname: portal_domain }

    expect(json_response['result_code']).to eq(1)
    expect(json_response['target_url']).to eq('')
  end
end
