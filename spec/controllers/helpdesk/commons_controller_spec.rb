require 'spec_helper'

RSpec.describe Helpdesk::CommonsController do
  include GroupHelper
  include WorkspaceTestHelper

  setup :activate_authlogic

  before_all do
    @test_group = create_group(@account, {:name => "Testing group_agents"})
    @user1 = add_test_agent(@account, {role: @account.roles.find_by(name: 'Admin')&.id})
    @user2 = add_test_agent(@account, {role: @account.roles.find_by(name: 'Admin')&.id})
    agents_group1 = FactoryBot.build(:agent_group, :user_id => @user1.id, :group_id => @test_group.id,observer: false)
    agents_group2 = FactoryBot.build(:agent_group, :user_id => @user2.id, :group_id => @test_group.id,observer: true)
    agents_group1.save(validate: false)
    agents_group2.save(validate: false)
  end

  context "Web requests after agent log in" do
    before(:each) do
      log_in(@agent)
    end

    it "should list all agents when group_id is empty" do
      get :group_agents
      response.body.should =~ /#{@agent.id}/
      response.body.should =~ /#{@agent.name}/
      expect(response).to be_successful
    end

    it "should list all agents added in that groups" do
      agents = @test_group.assignable_agent_groups.sort_by{|obj| obj.user.name.downcase}
      get :group_agents, params: { :id => @test_group.id }
      response.body.should =~ /#{@user1.id}/
      response.body.should =~ /#{ERB::Util.html_escape(@user1.name)}/
      response.body.should_not =~ /#{@user2.id}/
      response.body.should_not =~ /#{ERB::Util.html_escape(@user2.name)}/
      expect(response).to be_successful
    end

    it "should list all agents added in that groups" do
      create_workspace(primary: false, state: Workspace::WORKSPACE_STATE[:active])
      @test_group.assignable_agent_groups.sort_by { |obj| obj.user.name.downcase }
      get :group_agents, params: { blank_value: @test_group.id, workspace_id: 2 }
      response.body.should =~ /#{@user1.id}/
      response.body.should =~ /#{ERB::Util.html_escape(@user1.name)}/
      response.should be_successful
    end

    it "should list all workspace_groups" do
      create_workspace(primary: false, state: Workspace::WORKSPACE_STATE[:active])
      @test_group.assignable_agent_groups.sort_by { |obj| obj.user.name.downcase }
      get :workspace_groups, params: { id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, blank_value: @test_group.id }
      response.body.should =~ /#{@test_group.id}/
      response.body.should =~ /#{ERB::Util.html_escape(@test_group.name)}/
      response.should be_successful
    end

    it "should list all workspace_groups in global" do
      create_workspace(primary: false, state: Workspace::WORKSPACE_STATE[:active])
      @test_group.assignable_agent_groups.sort_by { |obj| obj.user.name.downcase }
      get :workspace_groups, params: { id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, portal: Account.current.full_domain, blank_value: @test_group.id }
      response.body.should =~ /#{@test_group.id}/
      response.body.should =~ /#{ERB::Util.html_escape(@test_group.name)}/
      response.should be_successful
    end

    it "should list all workspace_groups in all groups " do
      create_workspace(primary: false, state: Workspace::WORKSPACE_STATE[:active])
      @test_group.assignable_agent_groups.sort_by { |obj| obj.user.name.downcase }
      get :workspace_groups
      response.body.should =~ /#{@test_group.id}/
      response.body.should =~ /#{ERB::Util.html_escape(@test_group.name)}/
      response.should be_successful
    end
  end

  context "nmobile request" do
    before(:each) do
      log_in(@agent)
    end

    it "should list all agents added in that groups in nmobile format" do
      agents = @test_group.assignable_agent_groups.sort_by{|obj| obj.user.name.downcase}
      get :group_agents, params: { :id => @test_group.id }, format: :nmobile
      parsed = JSON.parse(response.body)
      ids = parsed.map { |row| row['id'] }
      names = parsed.map { |row| row['name'] }
      expect(ids).to include(@user1.id)
      expect(ids).not_to include(@user2.id)
      expect(names).to include(@user1.name)
      expect(names).not_to include(@user2.name)
      expect(response).to be_successful
    end
  end

  context "Web requests without agent log in" do
    it "should throw access denied when current_user is not present" do
      get :group_agents
      response.body.should =~ /You are being/
      response.body.should =~ /\/login">redirected/
      expect(response).to have_http_status(302)
    end
  end

  context "#capture_feedback" do
    before(:each) do
      log_in(@agent)
    end

    it 'sends feedback, renders response, and calls SubscriptionNotifier' do
      allow(SubscriptionNotifier).to receive(:get_feedback).and_call_original
      feedback_params = { module: 'ExampleModule', feedback: { feedback_subject: 'example_subject' } }

      post :capture_feedback, params: feedback_params, format: :json

      expect(SubscriptionNotifier)
        .to have_received(:get_feedback)
        .with(
          an_instance_of(Account),
          an_instance_of(User),
          hash_including(
            feedback_subject: '[ExampleModule]: ',
            feedback_mail_type: 'ExampleModule Feedback'
          )
        )
      expect(response).to have_http_status(:ok)
    end
  end
end
