require 'spec_helper'

RSpec.describe SsoController do
  setup :activate_authlogic

  before_all do
    @agent = add_test_agent(@account, {role: @account.roles.find_by(name: 'Admin')&.id})
  end

  before(:each) do
    log_in(@agent)
  end

  it "should redirect to login page if no user found" do
    key_options = {:domain => @account.full_domain,:uid => "12345678"}
    @google_oauth_key = Redis::KeySpec.new(Redis::RedisKeys::GOOGLE_OAUTH_SSO, key_options)
    Redis::KeyValueStore.new(@google_oauth_key, "testnoemail@email.com", {:group => :integration, :expire => 300}).set_key
    get :google_login, params: {:domain => @account.full_domain, :uid => "12345678"}
    kv_store = Redis::KeyValueStore.new(@google_oauth_key)
    kv_store.group = :integration
    expect(kv_store.get_key).to be_nil
    expect(response).to redirect_to "http://" + @account.host + "/login"
  end

  it "should create new user session if user hasn't logged in" do
    curr_time = ((DateTime.now.to_f * 1000).to_i).to_s
    key_options = {:domain => @account.full_domain,:uid => "12345678"}
    @google_oauth_key = Redis::KeySpec.new(Redis::RedisKeys::GOOGLE_OAUTH_SSO, key_options)
    Redis::KeyValueStore.new(@google_oauth_key, @agent.email, {:group => :integration, :expire => 300}).set_key
    get :google_login, params: {:domain => @account.full_domain, :uid => "12345678"}
    kv_store = Redis::KeyValueStore.new(@google_oauth_key)
    kv_store.group = :integration
    expect(kv_store.get_key).to be_nil
    expect(response).to redirect_to @account.full_url
  end

  it 'should redirect to root path after login of occasional user' do
    allow_any_instance_of(User).to receive(:occasional_agent?).and_return(true)
    allow_any_instance_of(Freshid::ControllerMethods).to receive(:freshid_agent?).and_return(true)
    key_options = {domain: @account.full_domain, uid: '12345678'}
    @google_oauth_key = Redis::KeySpec.new(Redis::RedisKeys::GOOGLE_OAUTH_SSO, key_options)
    Redis::KeyValueStore.new(@google_oauth_key, @agent.email, {group: :integration, expire: 300}).set_key
    @user_session = @account.user_sessions.new(@agent)
    expect_any_instance_of(AuthenticationSystem).to receive(:grant_day_pass_for_portal).and_return(true)
    get :google_login, params: { domain: @account.full_domain, uid: '12345678' }
  end

  it 'should redirect to root path after login of occasional user' do
    allow_any_instance_of(User).to receive(:occasional_agent?).and_return(false)
    allow_any_instance_of(Freshid::ControllerMethods).to receive(:freshid_agent?).and_return(true)
    key_options = {domain: @account.full_domain, uid: '12345678'}
    @google_oauth_key = Redis::KeySpec.new(Redis::RedisKeys::GOOGLE_OAUTH_SSO, key_options)
    Redis::KeyValueStore.new(@google_oauth_key, @agent.email, {group: :integration, expire: 300}).set_key
    @user_session = @account.user_sessions.new(@agent)
    expect_any_instance_of(AuthenticationSystem).to receive(:grant_day_pass_for_portal).and_return(false)
    get :google_login, params: { domain: @account.full_domain, uid: '12345678' }
  end

  it 'should redirect to root path after login of occasional user' do
    allow_any_instance_of(User).to receive(:occasional_agent?).and_return(true)
    allow_any_instance_of(Freshid::ControllerMethods).to receive(:freshid_agent?).and_return(false)
    key_options = {domain: @account.full_domain, uid: '12345678'}
    @google_oauth_key = Redis::KeySpec.new(Redis::RedisKeys::GOOGLE_OAUTH_SSO, key_options)
    Redis::KeyValueStore.new(@google_oauth_key, @agent.email, {group: :integration, expire: 300}).set_key
    @user_session = @account.user_sessions.new(@agent)
    expect_any_instance_of(AuthenticationSystem).to receive(:grant_day_pass_for_portal).and_return(false)
    get :google_login, params: { domain: @account.full_domain, uid: '12345678' }
  end

  it "should login for mobile sso" do
    # allow_any_instance_of(HTTParty::Response).to receive(:parsed_response).and_return({ "aud" => "google", "iss" => "accounts.google.com", "email" => "sample@freshservice.com"})
    # allow(Integrations::OauthHelper).to receive(:get_oauth_keys).and_return({'google_login' => {'client_id_ios' => 'google'}})
    allow_any_instance_of(described_class).to receive(:mobile_sso_google).and_return('sample@freshservice.com')
    post :mobile_sso_login, params: { :provider => "google", :id_token => "", :platform => "ios"}
    expect(JSON.parse(response.body)["login"]).to be_eql("success")
  end

  it "should say error for invalid mobile provider" do
    post :mobile_sso_login, params: { :provider => "test", :id_token => "", :platform => "ios"}
    json_data = JSON.parse(response.body)
    expect(json_data["login"]).to be_eql("failed")
    expect(json_data["error_code"]).to be_eql(2114)
  end

  it "should say error for invalid mobile token" do
    post :mobile_sso_login, params: { :provider => "google", :id_token => "066433931cc7f24e5f1ef18471c4abfbb2b31a4a1151ae75edf59cdd3c9d732", :platform => "ios"}
    json_data = JSON.parse(response.body)
    expect(json_data["login"]).to be_eql("failed")
    expect(json_data["error_code"]).to be_eql(2111)
  end

  it "should say error for invalid user" do
    # allow_any_instance_of(HTTParty::Response).to receive(:parsed_response).and_return({ "aud" => "google", "iss" => "accounts.google.com", "email" => "agent@freshservice.com"})
    # allow(Integrations::OauthHelper).to receive(:get_oauth_keys).and_return({'google_login' => {'client_id_ios' => 'google'}})
    allow_any_instance_of(described_class).to receive(:mobile_sso_google).and_return('agent@freshservice.com')
    post :mobile_sso_login, params: { :provider => "google", :id_token => "", :platform => "ios"}
    json_data = JSON.parse(response.body)
    expect(json_data["login"]).to be_eql("failed")
    expect(json_data["error_code"]).to be_eql(2113)
  end

  it "should login through sso" do
    key_options = { :account_id => @account.id, :user_id => @agent.id, :provider => "onelogin"}
    value = (DateTime.now.to_f * 3000).to_s
    kv_store = Redis::KeyValueStore.new(Redis::KeySpec.new(Redis::RedisKeys::SSO_AUTH_REDIRECT_OAUTH, key_options), value)
    kv_store.group = :integration
    kv_store.set_key
    auth = @agent.authorizations.create({:provider => "onelogin", :uid => "test-uid"})
    post :login, params: { :provider => "onelogin", "uid" => "test-uid", "s" => Digest::MD5.hexdigest(value)}
    expect(response).to redirect_to "/"
    auth.destroy
  end

  it "should login fail" do
    auth = @agent.authorizations.create({:provider => "test-onelogin", :uid => "test-uid"})
    post :login, params: { :provider => "test-onelogin", "uid" => "test-uid"}
    expect(flash[:notice]).to match("#{I18n.t(:'flash.g_app.authentication_failed')}")
    expect(response).to redirect_to "/support/login"
    auth.destroy
  end

  it "should create session through yammer" do
    redis_oauth_key = Itil::RedisKeys::YAMMER_OAUTH_SSO % {:domain => "localhost.freshgenie.com"}
    set_others_redis_key(redis_oauth_key, @agent.email)
    post :oauth_yammer, params: { domain: "localhost.freshgenie.com" }
    redirect_url = (@account.ssl_enabled? ? "https" : "http")+"://"+@account.host
    expect(response.body).to redirect_to redirect_url
  end

  it "should create session through yammer without day pass" do
    redis_oauth_key = Itil::RedisKeys::YAMMER_OAUTH_SSO % {domain: 'localhost.freshgenie.com'}
    set_others_redis_key(redis_oauth_key, @agent.email)
    allow_any_instance_of(AuthenticationSystem).to receive(:grant_day_pass_for_portal).and_return(false)
    post :oauth_yammer, params: { domain: 'localhost.freshgenie.com' }
    redirect_url = (@account.ssl_enabled? ? 'https' : 'http') + '://' + @account.host
    expect(response.body).not_to redirect_to redirect_url
  end

  it "should fail to create session through yammer for unauthorized user" do
    redis_oauth_key = Itil::RedisKeys::YAMMER_OAUTH_SSO % {:domain => "localhost.freshgenie.com"}
    set_others_redis_key(redis_oauth_key, Faker::Internet.email)
    post :oauth_yammer, params: { domain: "localhost.freshgenie.com" }
    expect(flash[:notice]).to match("#{I18n.t('g_app.deleted')}")
  end

  it "existing freshid session redirect to login when user is nil" do
    get :existing_freshid_session
    expect(response.body).to redirect_to "/login" 
  end
end
