require 'spec_helper'

describe UserSessionsController do
  include MobileHelper

  before(:each) do
    api_login
  end

  before_all do
    main_portal = @account.main_portal_from_cache
    main_portal.sso_enabled = false
    main_portal.save(validate: false)
  end

  let(:params) { {:format => "json"} }

  it "should login an agent" do
    # @agent.password_salt = "8tIx1P2ZDIirkDijXly6";
    # @agent.crypted_password = "79a1bb96c3b4fbe540171e6b7a6d532e52f4365078d2ade1c1f082b35e9b2c858710b62b95b285ed1f620ca738c8d2c1ef7f138839ad23cd3320d595b3eeb9ac";
    @agent.password = "test1234"
    @agent.save!
    @agent.reload
    post :create, params: {"user_session"=>{"email"=>"#{@agent.email}", "password"=>"test1234", "remember_me"=>"0"}}
    json_response.should include("login","auth_token")
    json_response["auth_token"].should be_eql(@agent.mobile_auth_token)
    json_response["login"].should be_eql("success")
  end

  it "should login an occasional agent" do
    user = add_test_agent(@account)
    allow_any_instance_of(Agent).to receive(:occasional).and_return(true)
    allow_any_instance_of(Agent).to receive(:password).and_return("test")
    allow_any_instance_of(Subscription).to receive(:state).and_return("active")
    allow_any_instance_of(DayPassConfig).to receive(:available_passes).and_return(1)
    post :create, params: {"user_session"=>{"email"=>"#{user.email}", "password"=>"test", "remember_me"=>"0"},"format"=>"nmobile"}
    json_response.should include("login","auth_token")
    json_response["auth_token"].should be_eql(user.mobile_auth_token)
    json_response["login"].should be_eql("success")
  end

  it "should logout an agent" do
    request.env['HTTP_AUTHORIZATION'] =  ActionController::HttpAuthentication::Basic.encode_credentials(@agent.single_access_token,"X")
    get :destroy , format: :json, params: { "registration_key"=>"some_key" }
    json_response.should include("logout")
    json_response["logout"].should be_eql("success")
  end

  it "should login an agent in freshid enabled account", freshid: true do
    @agent.password = "test1234"
    @agent.password_confirmation = "test1234"
    @agent.save!
    @agent.reload
    post :create, params: {"user_session"=>{"email"=>"#{@agent.email}", "password"=>"test1234", "remember_me"=>"0"}}
    @agent.reload
    json_response.should include("login","auth_token")
    json_response["auth_token"].should be_eql(@agent.mobile_auth_token)
    json_response["login"].should be_eql("success")
  end

  # Negative Case
  
  it "should return error messages for wrong password" do
    post :create, params: {"user_session"=>{"email"=>"#{@agent.email}", "password"=>"wrong", "remember_me"=>"0"}}
    result = JSON.parse(response.body)
    result["message"].should eql 'Email/Password combination is not valid'
    result["login"].should eql 'failed'
  end

  # it "should not login an occasional agent when there are no daypasses left" do
  #   user = add_test_agent(@account)
  #   allow_any_instance_of(Agent).to receive(:occasional).and_return(true)
  #   allow_any_instance_of(Agent).to receive(:password).and_return("test")
  #   allow_any_instance_of(Subscription).to receive(:state).and_return("active")
  #   allow_any_instance_of(DayPassConfig).to receive(:available_passes).and_return(0)
  #   post :create, params: {user_session: {email: user.email, password: 'test', remember_me: 0}}
  #   flash[:notice].should == I18n.t('agent.insufficient_day_pass')
  # end

  it "should login an occasional agent when there are no daypasses left and day pass flag is enabled" do
    user = add_test_agent(@account)
    allow_any_instance_of(Agent).to receive(:occasional).and_return(true)
    allow_any_instance_of(Agent).to receive(:password).and_return("test")
    allow_any_instance_of(Subscription).to receive(:state).and_return("active")
    allow_any_instance_of(DayPassConfig).to receive(:available_passes).and_return(0)
    post :create, params: {user_session: {email: user.email, password: 'test', remember_me: 0}}
    # response.should redirect_to(support_home_url)
    expect(response).to have_http_status(:ok)
  end

  it "should login an occasional agent when there are no daypasses left and day pass flag for web is enabled" do
    user = add_test_agent(@account)
    allow_any_instance_of(Agent).to receive(:occasional).and_return(true)
    allow_any_instance_of(Agent).to receive(:password).and_return("test")
    allow_any_instance_of(Subscription).to receive(:state).and_return("active")
    allow_any_instance_of(DayPassConfig).to receive(:available_passes).and_return(1)
    post :create, params: {"user_session" => {"email" => "#{user.email}", "password" => "test", "remember_me" => "0"}, "format" => "nmobile"}
    json_response["login"].should be_eql("success")
  end
end