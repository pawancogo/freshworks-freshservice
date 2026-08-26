require 'spec_helper'

RSpec.describe AgentsController do
  include APIAuthHelper

  setup :activate_authlogic

  before_all do
    @account.make_current
    @role_id = ["#{@account.roles.first.id}"]
    @agent_role = @account.roles.find_by(name: SpecConstants::AGENT)
  end

  before(:each) do
    http_login(@agent)
  end

  it "should list all the created agents in the index page" do
    add_agent(@account, { name: "1#{Faker::Name.name}",
                                  email: Faker::Internet.email,
                                  active: 1,
                                  agent: 1,
                                  role: SpecConstants::DEFAULT_USER_ROLE,
                                  agent: 1,
                                  ticket_permission: 3,
                                  role_ids: ["#{@agent_role.id}"] })
    get :index, :format => 'json'
    result = parse_json(response)
    expect(response.status).to eq(200)
    expect(result.first["agent"].keys).to match_array(APIHelper::AGENT_ATTRIBS)
    expect(result.first["agent"]["user"].keys).to match_array(APIHelper::USER_ATTRIBS)
  end

  it 'should include availability_mode in response when itsm_agent_availability is enabled' do
    allow_any_instance_of(Account).to receive(:itsm_agent_availability?).and_return(true)
    get :index, format: 'json'
    result = parse_json(response)
    expect(response.status).to eq(200)
    expect(result.first['agent'].keys).to include('availability_mode')
  end

  it "should show all the agent details on the show page" do
    get :show, params: { id: @agent.agent.id }, format: :json
    result = parse_json(response)
    expect(response.status).to eq(200)
    expect(result["agent"].keys).to match_array(APIHelper::AGENT_ATTRIBS)
    expect(result["agent"]["user"].keys).to match_array(APIHelper::USER_ATTRIBS)
  end

  
  it "should show agents filtered by email" do
    user = add_agent(@account, { name: "1#{Faker::Name.name}",
                                 email: Faker::Internet.email,
                                 active: 1,
                                 role: 1,
                                 agent: 1,
                                 ticket_permission: 3,
                                 role_ids: ["#{@agent_role.id}"] })
    check_email  = user.email
    get :index, params: {:query=>"email is #{check_email}" }, format: :json
    result = parse_json(response)
    expect(response.status).to eq(200)
    expect(result.first["agent"].keys).to match_array(APIHelper::AGENT_ATTRIBS)
    expect(result.first["agent"]["user"].keys).to match_array(APIHelper::USER_ATTRIBS)
    expected_email = result.first["agent"]["user"]["email"]
    expected_email.should =~ /#{check_email}/
  end

end