require 'spec_helper'
RSpec.describe ProfilesController, type: :controller, v2_controller: true do
  include ControllerTestHelper
  include JsonPattern
  include FreshreleaseHelper
  before do
    setup
    stub_private_api
  end
  let(:auth_header) do
    generate_fr_jwt
  end
  it "should successful return api key" do
    allow_any_instance_of(ProfilesController).to(receive(:verify_recaptcha).and_return(true))
    agent = add_agent_to_account(@account, :active => true)
    login_as(agent.user)
    Current.private_api = true
    request.headers['Authorization'] = "Token #{auth_header}"
    request.headers['run-as-user'] = agent.email
    request.env['HTTP_ACCEPT'] = 'application/json'
    BaseRedis.set_key(Redis::RedisKeys::FID_OAUTH_SUPPORT, true)
    post(:show_api_key, construct_params(:id => agent.id))
    assert_response(200)
    expect(response.body).to(match(agent.user.single_access_token))

  end
  it "should fail to return api key" do
    allow_any_instance_of(ProfilesController).to(receive(:verify_recaptcha).and_return(false))
    agent = add_agent_to_account(@account, :active => true)
    login_as(agent.user)
    Current.private_api = true
    request.headers['Authorization'] = "Token #{auth_header}"
    request.headers['run-as-user'] = agent.email
    request.env['HTTP_ACCEPT'] = 'application/json'
    post(:show_api_key, construct_params(:id => agent.id))
    assert_response(200)
    expect((JSON.parse(response.body)["success"] == false)).to be_truthy
  end

  it 'should throw access denied in case of assumed agent' do
    allow_any_instance_of(ProfilesController).to(receive(:verify_recaptcha).and_return(true))
    agent, assumed_user = get_admin, add_test_agent(@account, {role: @account.roles.find_by(name: 'IT Agent')&.id})
    login_as(agent)
    session[:original_user] = agent.id
    session[:assumed_user] = assumed_user.id
    post(:show_api_key, params: {id: assumed_user.id})
    assert_response(:forbidden)
  end

  it "api key as agent" do
    agent = get_admin
    login_as(agent)
    get(:api_key, controller_params(:hashval => Digest::MD5.hexdigest("user_id:#{agent.id}")))
    assert_response(200)
    expect(JSON.parse(response.body)).to be_truthy
  end
  it "api key when assuming" do
    begin
      agent, assumed_user = get_admin, add_test_agent(@account, {role: @account.roles.find_by(name: 'IT Agent')&.id})
      login_as(agent)
      session[:original_user] = agent.id
      session[:assumed_user] = assumed_user.id
      get(:api_key, controller_params(hashval: Digest::MD5.hexdigest("user_id:#{agent.id}")))
      assert_response(403)
    ensure
      (session.delete(:original_user)
      session.delete(:assumed_user))
    end
  end
  it "api key without hashval" do
    agent = get_admin
    login_as(agent)
    [{}, { :hashval => Digest::MD5.hexdigest("user_id:#{(agent.id + 5)}") }].each do |params|
      get(:api_key, controller_params(params))
      assert_response(403)
    end
  end

end
