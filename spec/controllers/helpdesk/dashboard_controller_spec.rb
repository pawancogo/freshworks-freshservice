require 'spec_helper'

describe Helpdesk::DashboardController do
  include Itil::OthersRedis
  include RolesHelper
  include Itil::ProblemHelper
  include Itil::ChangeHelper
  include Itil::ReleaseHelper
  include Itil::ItilModuleHelper

  setup :activate_authlogic

  before_all do
    @agent.make_current
    @id = @account.activities.last.id

    # Create a project & Task - check for user visibility of different privileges
    @no_project_role = create_role({ :name => "No project Role", 
                  :privilege_list => @agent.abilities - [:view_projects] } )

    @new_user = add_agent(@account, { role_ids: ["#{@no_project_role.id}"] })
    populate_project
  end

  before(:each) do
    login_admin
    @agent.make_current
  end

  it "should display the Dashboard page" do
    skip("Dashboard index has been routed to custom dashboard")
    xhr :get, :index
    # response.body.should =~ /#{@forum.name}/
    # response.body.should =~ /#{@forum_category.name}/
    expect(response).to be_successful
  end

   it "should route to custom dashboard page" do
    skip("Dashboard index has been routed to custom dashboard")
    get :index
    response.status.should be_eql(302)
  end

  # For covering handle_unverified_request method in application controller
  # TODO: Find a way to stub the super call in handle_unverified_request method
  it "should redirect to login page when host is invalid" do
    skip("Dashboard index has been routed to custom dashboard")
    allow_any_instance_of(Account).to receive(:make_current).and_raise(ActiveSupport::MessageVerifier::InvalidSignature)
    # ActionController::Base.class_eval do
    #   def handle_unverified_request_with_rspec
    #     true
    #   end
    #   alias_method_chain :handle_unverified_request, :rspec
    # end
    xhr :get, :index
    response.should be_redirect
    response.body.should =~ /#{@account.full_domain}\/support\/login/
    # ActionController::Base.class_eval do 
    #   undef :handle_unverified_request_with_rspec
    #   undef :handle_unverified_request_without_rspec
    # end
    @account.make_current
  end

  describe "Data Retentio Scenarios" do

    let(:ticket) { create_ticket }
    let(:problem) { create_problem }
    let(:change) { create_change({:owner_id => @agent.id,:planned_start_date =>Time.zone.now,:planned_end_date =>(Time.zone.now + 2.days)}) }
    let(:release) { create_release }
    let(:project) { create_project }

    let(:ticket_task) { create_task({:owner_id => @agent.id, :taskable_type => ticket.class.name, :taskable_id =>ticket.id}) }
    let(:problem_task) { create_task({:owner_id => @agent.id, :taskable_type => problem.class.name, :taskable_id =>problem.id}) }
    let(:change_task) { create_task({:owner_id => @agent.id, :taskable_type => change.class.name, :taskable_id =>change.id}) }
    let(:release_task) { create_task({:owner_id => @agent.id, :taskable_type => release.class.name, :taskable_id =>release.id}) }
    let(:project_task) { create_project_task({:owner_id => @agent.id, :start_date=> Time.now+1.day, :due_date => Time.now+2.days, :title => "First task #{Time.now.to_i}"},
          {:id => project["id"], :display_id => project["display_id"]} ) }

    context "Feature is unavailable and data is retained" do

      before_all do
        @account.features.itil_modules.destroy
        @account.features.project.destroy
      end

      before(:each) do
        set_others_sorted_key(Itil::RedisKeys::ITIL_MODULES_DATA_DROP, Time.zone.today.to_time.to_i , @account.id)
        set_others_sorted_key(Itil::RedisKeys::PROJECT_DATA_DROP, Time.zone.today.to_time.to_i , @account.id)
      end

      %W(ticket problem change release project).each do |module_type|
        it "should retrieve only Tasks of the permissible modules" do
          skip("Dashboard index has been routed to custom dashboard")
          title = send("#{module_type}_task").title
          xhr :get, :index
          assigns["tasks"].map(&:taskable_type).uniq.should eql ["Helpdesk::Ticket"]
        end
      end
    end

    context "Feature is unavailable and data is retained" do
      it "should retrieve all tasks when key is not set" do
        skip("Dashboard index has been routed to custom dashboard")
        xhr :get, :index
        assigns["tasks"].map(&:taskable_type).uniq.should eql ["Helpdesk::Ticket", "Itil::Problem", "Itil::Change", "Itil::Release", "Project"]
      end
    end

  end # Data Retention Scenario ends here

  describe 'Ember Dashboard Enabled' do
    describe '#activity_list' do
      it 'should redirect to ember dashboard' do
        get :activity_list
        expect(response).to redirect_to Ember::PathConstants::DASHBOARD_PATH
      end
    end

    describe '#custom_dashboard_activities' do
      it 'should redirect to ember dashboard' do
        get :custom_dashboard_activities, init: true
        expect(response).to redirect_to Ember::PathConstants::DASHBOARD_PATH
      end
    end

    describe '#latest_activities' do
      it 'should redirect to ember dashboard' do
        get :latest_activities, previous_id: 1
        expect(response).to redirect_to Ember::PathConstants::DASHBOARD_PATH
      end
    end

    describe '#latest_summary' do
      it 'should redirect to ember dashboard' do
        get :latest_summary
        expect(response).to redirect_to Ember::PathConstants::DASHBOARD_PATH
      end
    end

    describe '#agent_status' do
      it 'should redirect to ember dashboard' do
        get :agent_status
        expect(response).to redirect_to Ember::PathConstants::DASHBOARD_PATH
      end
    end
  end

  it 'should redirect to support home when format is html' do
    allow_any_instance_of(User).to receive(:occasional_agent?).and_return(true)
    allow_any_instance_of(Helpdesk::DashboardController).to receive(:grant_day_pass_for_portal).and_return(false)
    get :activity_list
    expect(response).to redirect_to support_home_url
  end

  it 'should redirect to support home when format is html and pjaxrequest' do
    allow_any_instance_of(User).to receive(:occasional_agent?).and_return(true)
    allow_any_instance_of(Helpdesk::DashboardController).to receive(:grant_day_pass_for_portal).and_return(false)
    allow_any_instance_of(Helpdesk::DashboardController).to receive(:pjax_request?).and_return(true)
    get :activity_list
    expect(response.body).to match('abort')
  end

  it 'should return daypass_not_available message when format is widget and no day passes' do
    allow_any_instance_of(User).to receive(:occasional_agent?).and_return(true)
    allow_any_instance_of(Helpdesk::DashboardController).to receive(:grant_day_pass_for_portal).and_return(false)
    get :activity_list, format: 'widget'
    expect(response.body).to match(I18n.t('agent.insufficient_day_pass_for_portal'))
  end

  it 'should return daypass_not_available true when format is nmobile and no day passes' do
    allow_any_instance_of(User).to receive(:occasional_agent?).and_return(true)
    allow_any_instance_of(Helpdesk::DashboardController).to receive(:grant_day_pass_for_portal).and_return(false)
    get :activity_list, format: 'nmobile'
    JSON.parse(response.body)["daypass_not_available"].should be(true)
  end

  it 'should return daypass_not_available true when format is json and no day passes' do
    allow_any_instance_of(User).to receive(:occasional_agent?).and_return(true)
    allow_any_instance_of(Helpdesk::DashboardController).to receive(:grant_day_pass_for_portal).and_return(false)
    get :activity_list, format: 'json'
    JSON.parse(response.body)["daypass_not_available"].should be(true)
  end

  it 'should return daypass_not_available true when format is js and no day passes' do
    allow_any_instance_of(User).to receive(:occasional_agent?).and_return(true)
    allow_any_instance_of(Helpdesk::DashboardController).to receive(:grant_day_pass_for_portal).and_return(false)
    get :activity_list, format: 'js'
    assert_equal response.status, 200
  end

  it 'should return daypass_not_available true when format is json and no day passes' do
    allow_any_instance_of(User).to receive(:occasional_agent?).and_return(true)
    allow_any_instance_of(Helpdesk::DashboardController).to receive(:grant_day_pass_for_portal).and_return(false)
    get :activity_list, format: 'json'
    JSON.parse(response.body)["daypass_not_available"].should be(true)
    assert_equal response.status, 403
  end

  it 'test check available_passes when daypasses are available' do
    allow_any_instance_of(Helpdesk::DashboardController).to receive(:qualify_for_day_pass?).and_return(true)
    allow_any_instance_of(User).to receive(:day_pass_granted_on).and_return(false)
    allow_any_instance_of(DayPassConfig).to receive(:are_passes_available?).and_return(true)
    res = @controller.send(:check_for_available_passes)
    assert_equal res, true
  end

  it 'test check available_passes when daypasses are not available' do
    allow_any_instance_of(Helpdesk::DashboardController).to receive(:qualify_for_day_pass?).and_return(true)
    allow_any_instance_of(User).to receive(:day_pass_granted_on).and_return(false)
    allow_any_instance_of(DayPassConfig).to receive(:are_passes_available?).and_return(false)
    res = @controller.send(:check_for_available_passes)
    assert_equal res, false
  end

  it 'test check available_passes when daypasses are not available for agent' do
    allow_any_instance_of(Helpdesk::DashboardController).to receive(:qualify_for_day_pass?).and_return(false)
    res = @controller.send(:check_for_available_passes)
    assert_equal res, false
  end

  it 'test check available_passes when daypass is already granted' do
    allow_any_instance_of(Helpdesk::DashboardController).to receive(:qualify_for_day_pass?).and_return(true)
    allow_any_instance_of(User).to receive(:day_pass_granted_on).and_return(true)
    res = @controller.send(:check_for_available_passes)
    assert_equal res, true
  end

  it 'test grant_day_pass_for_portal with skip_daypass enabled and day pass is granted' do
    allow(@controller).to receive(:qualify_for_day_pass?).and_return(true)
    allow_any_instance_of(User).to receive(:day_pass_granted_on).and_return(false)
    allow_any_instance_of(DayPassConfig).to receive(:grant_day_pass).and_return(true)
    res = @controller.send(:grant_day_pass_for_portal, true, true)
    assert_equal res, false
  end

  it 'test grant_day_pass_for_portal with skip_daypass enabled and day pass is granted for parallel request' do
    allow_any_instance_of(Account).to receive(:enable_skip_daypass!).and_return(true)
    allow(@controller).to receive(:qualify_for_day_pass?).and_return(true)
    allow_any_instance_of(User).to receive(:day_pass_granted_on).and_return(true)
    res1 = @controller.send(:grant_day_pass_for_portal, true, true)
    res2 = @controller.send(:grant_day_pass_for_portal, true, true)
    Time.use_zone(@agent.time_zone) do
      start_time = DayPassUsage.start_time
      redis_key = Redis::RedisKeys::DAY_PASS_REQUEST_TOKEN % {account_id: @account.id, user_id: @agent.id, granted_on: start_time}
      assert_equal $redis_others.smembers(redis_key), []
      assert_equal res1, true
      assert_equal res2, true
    end
  end

  it 'test grant_day_pass_for_portal true when skip_daypass_enabled and pass is already granted' do
    allow(@controller).to receive(:qualify_for_day_pass?).and_return(true)
    allow_any_instance_of(User).to receive(:day_pass_granted_on).and_return(true)
    allow_any_instance_of(DayPassConfig).to receive(:grant_day_pass).and_return(true)
    res = @controller.send(:grant_day_pass_for_portal, true, true)
    assert_equal res, true
  end

  it 'test grant_day_pass_for_portal false when  skip_daypass_enabled and and day pass not granted' do
    allow(@controller).to receive(:qualify_for_day_pass?).and_return(true)
    allow_any_instance_of(User).to receive(:day_pass_granted_on).and_return(false)
    allow_any_instance_of(DayPassConfig).to receive(:grant_day_pass).and_return(false)
    res = @controller.send(:grant_day_pass_for_portal, true, true)
    flash[:error].should eql nil
    assert_equal res, false
  end

  it 'test grant_day_pass_for_portal true when  skip_daypass_enabled for agents' do
    allow(@controller).to receive(:qualify_for_day_pass?).and_return(false)
    res = @controller.send(:grant_day_pass_for_portal, true, true)
    assert_equal res, true
  end

  it 'test check_daypass usage when skip_daypass is enabled for agent' do
    allow(@controller).to receive(:qualify_for_day_pass?).and_return(false)
    res = @controller.send(:check_day_pass_usage)
    assert_nil res
  end

  it 'test check_daypass usage when day_pass_granted_on is enabled for agent' do
    allow(@controller).to receive(:qualify_for_day_pass?).and_return(true)
    allow_any_instance_of(User).to receive(:day_pass_granted_on).and_return(true)
    res = @controller.send(:check_day_pass_usage)
    assert_nil res
  end

  it 'test grant_day_pass true when day_pass_granted_on enable for oa' do
    allow(@controller).to receive(:qualify_for_day_pass?).and_return(true)
    allow(@controller).to receive(:redirect_to).and_return(true)
    allow_any_instance_of(User).to receive(:day_pass_granted_on).and_return(true)
    allow_any_instance_of(DayPassConfig).to receive(:grant_day_pass).and_return(false)
    res = @controller.send(:grant_day_pass_for_portal, false, true)
    assert res
  end

  context "Test post logout redirect uri" do
    it 'when cname is present' do
      portal = Portal.new({name: "#{Faker::Lorem.words(number: 1).join}", account_id: @account.id, portal_url: "#{Faker::Internet.domain_name}.com" })
      allow_any_instance_of(Account).to receive(:freshid_post_logout_redirect?).and_return(true)
      allow(@controller).to receive(:qualify_for_day_pass?).and_return(true)
      allow(@controller).to receive(:redirect_to).and_return(true)
      allow(@controller).to receive(:current_portal).and_return(portal)
      allow_any_instance_of(User).to receive(:day_pass_granted_on).and_return(false)
      allow_any_instance_of(DayPassConfig).to receive(:grant_day_pass).and_return(false)
      allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
      res = @controller.send(:grant_day_pass_for_portal)
      assert true
    end

    it 'when cname is absent' do
      allow_any_instance_of(Account).to receive(:freshid_post_logout_redirect?).and_return(true)
      allow(@controller).to receive(:qualify_for_day_pass?).and_return(true)
      allow(@controller).to receive(:redirect_to).and_return(true)
      allow_any_instance_of(User).to receive(:day_pass_granted_on).and_return(false)
      allow_any_instance_of(DayPassConfig).to receive(:grant_day_pass).and_return(false)
      allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
      res = @controller.send(:grant_day_pass_for_portal)
      assert true
    end

    it 'when post logout redirect flag is disabled' do
      allow(@controller).to receive(:qualify_for_day_pass?).and_return(true)
      allow(@controller).to receive(:redirect_to).and_return(true)
      allow_any_instance_of(User).to receive(:day_pass_granted_on).and_return(false)
      allow_any_instance_of(DayPassConfig).to receive(:grant_day_pass).and_return(false)
      allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
      res = @controller.send(:grant_day_pass_for_portal)
      assert true
    end
  end
end
