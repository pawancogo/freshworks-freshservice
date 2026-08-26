require 'spec_helper'
require(Rails.root.join("components/workload/app/controllers/workload/workload_controller.rb"))
require(Rails.root.join("spec/support/itil/itil_module_helper.rb"))

module Workload
  RSpec.describe WorkloadController, type: :controller, v2_controller: true do
    include(::Itil::ChangeHelper)
    include(::Itil::ProblemHelper)
    include(::Itil::ReleaseHelper)
    include(::Ticket::TicketsTestHelper)
    include(::Itil::ItilModuleHelper)
    include(::GroupHelper)
    include(::WorkloadHelper)
    routes { Workload::Engine.routes }
    include ClientHelper
    include(::Ticket::TicketTaskTestHelper)
    include(::BusinessCalendarsHelper)
    before do
      setup
      Sidekiq::Worker.clear_all
    end
    def requester
      @user ||= add_new_user(@account)
    end
    def group
      @my_group ||= create_group_with_agents(@account, name: 'My group', description: Faker::Lorem.paragraph, agent_list: ([@agent.id]))
    end
    def with_workload_management
      allow_any_instance_of(Account).to receive(:workload_management_enabled?).and_return(true)
      wlm_config = ::Config.workload_management_config&.with_indifferent_access
      workload_settings_hash = if wlm_config.present? then
        wlm_config.merge(:enabled => true)
      else
        { :enabled => true, :workload_settings => Workload::Constants::DEFAULT_WORKLOAD_SETTINGS[:workload_settings] }
      end
      Account.current.configs.workload_management = workload_settings_hash.deep_symbolize_keys
      Current.clear_configs_for(:workload_management)
      yield
      assert_response(200)
      allow_any_instance_of(Account).to receive(:workload_management_enabled?).and_return(false)
    end
    def with_workload_management_mock_request
      with_workload_management do
        allow_any_instance_of(Account).to receive(:fr_pm_enabled?).and_return(true)
        allow_any_instance_of(Account).to receive(:new_gen_pm_enabled?).and_return(true)
        allow_any_instance_of(Account).to receive(:fr_app).and_return(:fr_account_id => 1)
        allow_any_instance_of(Account).to receive(:freshrelease_domain).and_return("test.padayappa.in")
        allow_any_instance_of(Account).to receive(:workload_management_enabled?).and_return(true)
        yield
        assert_response(200)
      end
    end
    def stub_workload_issues
      stub_request(:get, "https://test.padayappa.in/fw_api/issues/workload_issues?period=#{Time.zone.now.strftime("%Y-%m-%d")}%2C#{8.business_days.from_now.strftime("%Y-%m-%d")}&query_hash%5B%5D%5Bcondition%5D=planned&query_hash%5B%5D%5Boperator%5D=is&query_hash%5B%5D%5Bvalue%5D=true&query_hash%5B%5D%5Bcondition%5D=owner.fs_user_id&query_hash%5B%5D%5Boperator%5D=is_in&query_hash%5B%5D%5Bvalue%5D=#{requester.id}&sort=start_date&sort_type=asc").with(:headers => ({ :Accept => "application/json", :Authorization => /.*/, :"Content-Type" => "application/json" })).to_return(:status => 200, :body => { :issues => ([{ :id => 1, :title => "abc", :status_id => "1" }]), :meta => ({ :total => 1, :total_pages => 1, :page => 1 }) }.to_json, :headers => ({}))
    end
    def stub_workload_issues_with_due_by
      stub_request(:get, "https://test.padayappa.in/fw_api/issues/workload_issues?due_by=true&period=#{Time.zone.now.strftime("%Y-%m-%d")}%2C#{8.business_days.from_now.strftime("%Y-%m-%d")}&query_hash%5B%5D%5Bcondition%5D=planned&query_hash%5B%5D%5Boperator%5D=is&query_hash%5B%5D%5Bvalue%5D=true&query_hash%5B%5D%5Bcondition%5D=owner.fs_user_id&query_hash%5B%5D%5Boperator%5D=is_in&query_hash%5B%5D%5Bvalue%5D=#{requester.id}&sort=start_date&sort_type=asc").with(:headers => ({ :Accept => "application/json", :Authorization => /.*/, :"Content-Type" => "application/json" })).to_return(:status => 200, :body => { :issues => ([{ :id => 1, :title => "abc", :status_id => "1" }]), :meta => ({ :total => 1, :total_pages => 1, :page => 1 }) }.to_json, :headers => ({}))
    end
    def stub_workload_issues_without_query_hash
      stub_request(:get, "https://test.padayappa.in/fw_api/issues/workload_issues?period=#{Time.zone.now.strftime("%Y-%m-%d")}%2C#{8.business_days.from_now.strftime("%Y-%m-%d")}&query_hash%5B%5D%5Bcondition%5D=owner.fs_user_id&query_hash%5B%5D%5Boperator%5D=is_in&query_hash%5B%5D%5Bvalue%5D=#{requester.id}&sort=start_date&sort_type=asc").with(:headers => ({ :Accept => "application/json", :Authorization => /.*/, :"Content-Type" => "application/json" })).to_return(:status => 200, :body => { :issues => ([{ :id => 1, :title => "abc", :status_id => "1" }]), :meta => ({ :total => 1, :total_pages => 1, :page => 1 }) }.to_json, :headers => ({}))
    end
    def stub_workload_issues_count
      stub_request(:get, "https://test.padayappa.in/fw_api/issues/workload_issues_count?period=#{Time.zone.now.strftime("%Y-%m-%d")},#{8.business_days.from_now.strftime("%Y-%m-%d")}&query_hash%5B%5D%5Bcondition%5D=owner.fs_user_id&query_hash%5B%5D%5Boperator%5D=is_in&query_hash%5B%5D%5Bvalue%5D=#{requester.id}").with(:headers => ({ :Accept => "application/json", :Authorization => /.*/, :"Content-Type" => "application/json" })).to_return(:status => 200, :body => { :count => 10 }.to_json, :headers => ({}))
    end

    def stub_workload_issues_count_with_query_hash
      stub_request(:get, "https://test.padayappa.in/fw_api/issues/workload_issues_count?period=#{Time.zone.now.strftime('%Y-%m-%d')},#{(8.business_days.from_now).strftime('%Y-%m-%d')}&query_hash%5B%5D%5Bcondition%5D=planned&query_hash%5B%5D%5Boperator%5D=is&query_hash%5B%5D%5Bvalue%5D=true&query_hash%5B%5D%5Bcondition%5D=owner.fs_user_id&query_hash%5B%5D%5Boperator%5D=is_in&query_hash%5B%5D%5Bvalue%5D=#{requester.id}").
         with(
           headers: {
            'Accept': 'application/json',
            'Authorization': /.*/,
            'Content-Type': 'application/json'
           }).to_return(status: 200, body: {'count': 10}.to_json, headers: {})
    end

    def create_change_sync_wlm
      create_change(:owner_id => @agent.id, :planned_start_date => Time.zone.now, :planned_end_date => 8.business_days.from_now, :planned_effort => 100, :sync_wlm => true)
    end

    def create_change_sync_wlm_without_planned_effort
      create_change(owner_id: @agent.id, planned_start_date: Time.zone.now, planned_end_date: 8.business_days.from_now, sync_wlm: true)
    end

    def create_change_with_group
      create_change({ :planned_start_date => Time.zone.now, :planned_end_date => 8.business_days.from_now, :planned_effort => 100, :sync_wlm => true }, group)
    end
    def create_ticket_with_owner
      create_ticket(:responder_id => requester.id, :planned_start_date => Time.zone.now, :planned_end_date => 8.business_days.from_now, :planned_effort => 100, :sync_wlm => true)
    end
    def create_ticket_with_group
      create_ticket({ :planned_start_date => Time.zone.now, :planned_end_date => 8.business_days.from_now, :planned_effort => 100, :sync_wlm => true }, group)
    end
    def create_problem_with_owner
      create_problem(:owner_id => requester.id, :planned_start_date => Time.zone.now, :planned_end_date => 8.business_days.from_now, :planned_effort => 100, :sync_wlm => true)
    end
    def create_problem_with_group
      create_problem({ :planned_start_date => Time.zone.now, :planned_end_date => 8.business_days.from_now, :planned_effort => 100, :sync_wlm => true }, group)
    end
    def create_release_with_owner
      create_release(:owner_id => requester.id, :planned_start_date => Time.zone.now, :planned_end_date => 8.business_days.from_now, :planned_effort => 100, :sync_wlm => true)
    end
    def create_release_with_group
      create_release({ :planned_start_date => Time.zone.now, :planned_end_date => 8.business_days.from_now, :planned_effort => 100, :sync_wlm => true }, group)
    end
    def create_task_with_owner
      ticket = create_ticket_with_owner
      create_task(taskable_id: ticket.id, taskable_type: ticket.send(:class_name), owner_id: requester.id, planned_start_date: Time.zone.now, planned_end_date: 7.business_days.from_now, planned_effort: 100, skip_validation: true)
    end
    def create_task_with_group
      ticket = create_ticket_with_owner
      create_task(taskable_id: ticket.id, taskable_type: ticket.send(:class_name), group_id: group.id, planned_start_date: Time.zone.now, planned_end_date: 7.business_days.from_now, planned_effort: '100h')
    end
    it("allocations workload") do
      with_workload_management do
        enable_workload_management
        create_change_sync_wlm
        get(:allocations, controller_params(:entity_type => "Change", :period => ("#{Time.zone.now.strftime("%Y-%m-%d")},#{8.business_days.from_now.strftime("%Y-%m-%d")}"), :user_ids => ("#{@agent.id}")))
        expect(@agent.id).to(eq(parse_response(@response.body)["user_allocations"].first["user_id"]))
      end
    end
    it("update workload") do
      with_workload_management do
        ResourceCalendar.where(:entity_id => 1, :entity_type => "ProjectTask").delete_all
        put(:event_callback, controller_params({ :workload => ({ :event_type => "issue_update", :entity_id => 1, :start_date => Time.zone.now.strftime("%Y-%m-%d"), :end_date => (Time.zone.now + 7.days).strftime("%Y-%m-%d"), :owner_id => @agent.id, :effort => 100, :updated_at => Time.zone.now.strftime("%Y-%m-%d"), :issue_type_level => "standard" }) }, false))
        expect(true).to(eq(ResourceCalendar.where(:entity_type => "ProjectTask", :entity_id => 1).present?))
      end
    end
    it("workload tickets with user ids") do
      with_workload_management do
        ticket = create_ticket_with_owner
        get(:tickets, controller_params(:period => ("#{Time.zone.now.strftime("%Y-%m-%d")},#{8.business_days.from_now.strftime("%Y-%m-%d")}"), :user_ids => ("#{requester.id}"), :planned => true, :include => "effort_per_day"))
        tickets_in_response = parse_response(@response.body)["tickets"].map { |ticket| ticket["id"] }
        expect(true).to(eq(tickets_in_response.include?(ticket.id)))
      end
    end
    it("workload tickets with group ids") do
      with_workload_management do
        ticket = create_ticket_with_group
        get(:tickets, controller_params(period: ("#{Time.zone.now.strftime("%Y-%m-%d")},#{8.business_days.from_now.strftime("%Y-%m-%d")}"), group_ids: ("#{group.id}"), planned: true))
        tickets_in_response = parse_response(@response.body)["tickets"].map { |ticket| ticket["id"] }
        expect(true).to(eq(tickets_in_response.include?(ticket.id)))
      end
    end
    it("workload changes with user ids") do
      with_workload_management do
        change = create_change_sync_wlm
        get(:changes, controller_params(:period => ("#{Time.zone.now.strftime("%Y-%m-%d")},#{8.business_days.from_now.strftime("%Y-%m-%d")}"), :user_ids => ("#{@agent.id}"), :planned => true, :include => "effort_per_day"))
        changes_in_response = parse_response(@response.body)["changes"].map { |change| change["id"] }
        expect(true).to(eq(changes_in_response.include?(change.id)))
      end
    end
    it("workload changes with group ids") do
      with_workload_management do
        change = create_change_with_group
        get(:changes, controller_params(period: ("#{Time.zone.now.strftime("%Y-%m-%d")},#{8.business_days.from_now.strftime("%Y-%m-%d")}"), group_ids: ("#{group.id}"), planned: true))
        changes_in_response = parse_response(@response.body)["changes"].map { |change| change["id"] }
        expect(true).to(eq(changes_in_response.include?(change.id)))
      end
    end
    it("workload problems with user ids") do
      with_workload_management do
        problem = create_problem_with_owner
        get(:problems, controller_params(:period => ("#{Time.zone.now.strftime("%Y-%m-%d")},#{8.business_days.from_now.strftime("%Y-%m-%d")}"), :user_ids => ("#{requester.id}"), :planned => true, :include => "effort_per_day"))
        problems_in_response = parse_response(@response.body)["problems"].map { |problem| problem["id"] }
        expect(true).to(eq(problems_in_response.include?(problem.id)))
      end
    end
    it("workload problems with group ids") do
      with_workload_management do
        problem = create_problem_with_group
        get(:problems, controller_params(period: ("#{Time.zone.now.strftime("%Y-%m-%d")},#{8.business_days.from_now.strftime("%Y-%m-%d")}"), group_ids: ("#{group.id}"), planned: true))
        problems_in_response = parse_response(@response.body)["problems"].map { |problem| problem["id"] }
        expect(true).to(eq(problems_in_response.include?(problem.id)))
      end
    end
    it("workload releases with user ids") do
      with_workload_management do
        release = create_release_with_owner
        get(:releases, controller_params(:period => ("#{Time.zone.now.strftime("%Y-%m-%d")},#{8.business_days.from_now.strftime("%Y-%m-%d")}"), :user_ids => ("#{requester.id}"), :planned => true, :include => "effort_per_day"))
        releases_in_response = parse_response(@response.body)["releases"].map { |release| release["id"] }
        expect(true).to(eq(releases_in_response.include?(release.id)))
      end
    end
    it("workload releases with group ids") do
      with_workload_management do
        release = create_release_with_group
        get(:releases, controller_params(period: ("#{Time.zone.now.strftime("%Y-%m-%d")},#{8.business_days.from_now.strftime("%Y-%m-%d")}"), group_ids: ("#{group.id}"), planned: true))
        releases_in_response = parse_response(@response.body)["releases"].map { |release| release["id"] }
        expect(true).to(eq(releases_in_response.include?(release.id)))
      end
    end
    it("workload tasks with user ids") do
      with_workload_management do
        allow_any_instance_of(Task::ApiTasksDelegator).to receive(:valid?).and_return(true)
        task = create_task_with_owner
        get(:tasks, controller_params(:period => ("#{Time.zone.now.strftime("%Y-%m-%d")},#{8.business_days.from_now.strftime("%Y-%m-%d")}"), :user_ids => ("#{requester.id}"), :planned => true, :include => "effort_per_day"))
        tasks_in_response = parse_response(@response.body)["tasks"].map { |task| task["id"] }
        expect(true).to(eq(tasks_in_response.include?(task.id)))
      end
    end
    it("workload tasks with group ids") do
      with_workload_management do
        task = create_task_with_group
        get(:tasks, controller_params(period: ("#{Time.zone.now.strftime("%Y-%m-%d")},#{8.business_days.from_now.strftime("%Y-%m-%d")}"), group_ids: ("#{group.id}"), planned: true))
        tasks_in_response = parse_response(@response.body)["tasks"].map { |task| task["id"] }
        expect(true).to(eq(tasks_in_response.include?(task.id)))
      end
    end
    it('workload tasks with scope unresolved') do
      with_workload_management_mock_request do
        task = create_task_with_group
        get(:tasks, controller_params(period: ("#{Time.zone.now.strftime("%Y-%m-%d")},#{8.business_days.from_now.strftime("%Y-%m-%d")}"), group_ids: ("#{group.id}"), planned: true, scope: 'unresolved'))
        tasks_in_response = parse_response(@response.body)['tasks'].map { |task| task['id'] }
        expect(true).to(eq(tasks_in_response.include?(task.id)))
      end
    end
    it("workload project tasks") do
      with_workload_management_mock_request do
        stub_workload_issues
        query_hash = { :"1" => ({ :condition => "planned", :operator => "is", :value => true }) }
        get(:project_tasks, controller_params({ :period => ("#{Time.zone.now.strftime("%Y-%m-%d")},#{8.business_days.from_now.strftime("%Y-%m-%d")}"), :user_ids => ("#{requester.id}"), :include => "effort_per_day", :query_hash => query_hash }, false))
        expect(true).to(eq(parse_response(@response.body).key?("issues")))
      end
    end

    it 'test workload project tasks count only', focus: true do
      with_workload_management_mock_request do
        stub_workload_issues_count_with_query_hash
        query_hash = {
          '1': {
            condition: 'planned',
            operator: 'is',
            value: true
          }
        }
        get :project_tasks, controller_params({ period: "#{Time.zone.now.strftime('%Y-%m-%d')},#{(8.business_days.from_now).strftime('%Y-%m-%d')}", user_ids: "#{requester.id}", only: 'count', query_hash: query_hash }, false)
        expect(true).to(eq(parse_response(@response.body).key?('response')))
      end
    end

    it("workload project tasks with due by") do
      with_workload_management_mock_request do
        stub_workload_issues_with_due_by
        query_hash = { :"1" => ({ :condition => "planned", :operator => "is", :value => true }) }
        get(:project_tasks, controller_params({ :period => ("#{Time.zone.now.strftime("%Y-%m-%d")},#{8.business_days.from_now.strftime("%Y-%m-%d")}"), :user_ids => ("#{requester.id}"), :include => "effort_per_day", :query_hash => query_hash, :due_by => true }, false))
        expect(true).to(eq(parse_response(@response.body).key?("issues")))
      end
    end
    it("workload project tasks without query hash") do
      with_workload_management_mock_request do
        stub_workload_issues_without_query_hash
        get(:project_tasks, controller_params(:period => ("#{Time.zone.now.strftime("%Y-%m-%d")},#{8.business_days.from_now.strftime("%Y-%m-%d")}"), :user_ids => ("#{requester.id}"), :include => "effort_per_day"))
        expect(true).to(eq(parse_response(@response.body).key?("issues")))
      end
    end
    it("entity metrics") do
      with_workload_management_mock_request do
        stub_workload_issues_count
        get(:entity_metrics, controller_params(:entity_types => "ticket,task,ProjectTask,change,release", :period => ("#{Time.zone.now.strftime("%Y-%m-%d")},#{8.business_days.from_now.strftime("%Y-%m-%d")}"), :user_ids => ("#{requester.id}")))
        expect(["tickets", "changes", "tasks", "releases", "project_tasks"]).to(eq(parse_response(@response.body).keys))
      end
    end
    it("update workload with issue delete event") do
      with_workload_management do
        put(:event_callback, controller_params({ :workload => ({ :event_type => "issue_update", :entity_id => 1, :start_date => Time.zone.now.strftime("%Y-%m-%d"), :end_date => (Time.zone.now + 7.days).strftime("%Y-%m-%d"), :owner_id => @agent.id, :effort => 100, :state => "deleted", :updated_at => (Time.zone.now + 1.day).strftime("%Y-%m-%d") }) }, false))
        expect(false).to(eq(ResourceCalendar.where(:entity_type => "ProjectTask", :entity_id => 1).present?))
      end
    end
    it("workload changes with data hash") do
      with_workload_management do
        change = create_change_sync_wlm
        query_hash = [{ :value => ([@agent.id]), :condition => "owner_id", :operator => "is_in", :type => "default" }].to_json
        get(:changes, controller_params({ :period => ("#{Time.zone.now.strftime("%Y-%m-%d")},#{8.business_days.from_now.strftime("%Y-%m-%d")}"), :user_ids => ("#{@agent.id}"), :data_hash => query_hash }, false))
        changes_in_response = parse_response(@response.body)["changes"].map { |change| change["id"] }
        expect(true).to(eq(changes_in_response.include?(change.id)))
      end
    end
    it("workload changes with filter param") do
      with_workload_management do
        create_change_sync_wlm
        get(:changes, controller_params(:period => ("#{Time.zone.now.strftime("%Y-%m-%d")},#{8.business_days.from_now.strftime("%Y-%m-%d")}"), :user_ids => ("#{@agent.id}"), :filter => "maintenance_window"))
        expect(0).to(eq(parse_response(@response.body)["changes"].length))
      end
    end
    it("workload changes with data hash and params") do
      with_workload_management do
        change = create_change_sync_wlm
        allow(change).to receive(:collect_model_changes_v2).and_return({})
        change.update(group_id: group.id)
        query_hash = [{ :value => ([group.id]), :condition => "group_id", :operator => "is_in", :type => "default" }].to_json
        get(:changes, controller_params({ :period => ("#{Time.zone.now.strftime("%Y-%m-%d")},#{8.business_days.from_now.strftime("%Y-%m-%d")}"), :data_hash => query_hash, :group_ids => (group.id + 1) }, false))
        changes_in_response = parse_response(@response.body)["changes"].map { |change| change["id"] }
        expect(true).to(eq(changes_in_response.include?(change.id)))
      end
    end

    it 'workload changes with data hash and params with count only', focus: true do
      with_workload_management do
        group = create_group_with_agents(@account, name: Faker::Lorem.characters(number: 7), description: Faker::Lorem.paragraph, agent_list: ([@agent.id]), workspace_id: Workspace.primary_workspace_display_id)
        change = create_change_sync_wlm_without_planned_effort
        change.update(group_id: group.id)
        query_hash = [{ value: ([group.id]), condition: 'group_id', operator: 'is_in', type: 'default' }].to_json
        get(:changes, controller_params({ period: ("#{Time.zone.now.strftime("%Y-%m-%d")},#{8.business_days.from_now.strftime("%Y-%m-%d")}"), data_hash: query_hash, group_ids: (group.id + 1), only: 'count' }, false))
        expect(parse_response(@response.body)['response']['count']).to eq(1)
      end
    end

    it 'workload changes with data hash and params without planned effort', focus: true do
      with_workload_management do
        group = create_group_with_agents(@account, name: Faker::Lorem.characters(number: 7), description: Faker::Lorem.paragraph, agent_list: ([@agent.id]), workspace_id: Workspace.primary_workspace_display_id)
        change = create_change_sync_wlm_without_planned_effort
        change.update(group_id: group.id)
        query_hash = [{ value: ([group.id]), condition: 'group_id', operator: 'is_in', type: 'default' }].to_json
        get(:changes, controller_params({ period: ("#{Time.zone.now.strftime("%Y-%m-%d")},#{8.business_days.from_now.strftime("%Y-%m-%d")}"), data_hash: query_hash, group_ids: (group.id + 1) }, false))
        changes_in_response = parse_response(@response.body)['changes'].map { |change| change['id'] }
        expect(true).to(eq(changes_in_response.include?(change.id)))
      end
    end

    it('trigger DeleteFrHistoricalDataWorker') do
      with_workload_management do
        allow_any_instance_of(Account).to receive(:installed_app_data).and_return(Integrations::InstalledApplication.new(configs: ({ inputs: ({ domain: 'test1.padayappa.in' }), agents: ([]), projects: ([]) })))
        allow_any_instance_of(DeleteFrHistoricalDataWorker).to receive(:import_csv).and_yield(CSV::Row.new(%w[id key], %w[10000 TEST-1]))
        Sidekiq::Testing.inline! { SidekiqWorker.enqueue(Workload::DeleteFrHistoricalDataWorker, {}) }
      end
    end

    it('trigger DeleteFrHistoricalDataWorker without flags enabled') do
      allow_any_instance_of(DeleteFrHistoricalDataWorker).to receive(:import_csv).and_yield(CSV::Row.new(%w[id key], %w[10000 TEST-1]))
      Sidekiq::Testing.inline! { SidekiqWorker.enqueue(Workload::DeleteFrHistoricalDataWorker, {}) }
    end

    # Work Calendar Access Control Tests for MSP Mode
    context 'when account is MSP - Work Calendar Access Control', account_mode: :msp do
      context 'when msp_client_acl is enabled' do
        before do
          @account.enable_msp_client_acl!
        end

        after do
          @account.clear_msp_client_acl!
        end

        let(:role) { create_role(privilege_list: %w[manage_tickets edit_ticket_properties]) }
        let(:global_workspace_id) { Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }
        let(:client) { create_client }
        let(:group) { create_group(@account, { workspace_id: global_workspace_id }) }
        let(:user_role_attributes) { [] }
        let(:group_id) { nil }
        let(:workspace_info) { [] }
        let!(:user) { add_agent(@account, { role: role.id, user_roles_attributes: user_role_attributes, group_id: group.id, workspace_info: workspace_info }) }

        before do
          log_in(user)
        end

        shared_examples 'agent can view ticket in work calendar' do
          context 'API call' do
            before(:each) do
              sample_ticket.schema_less_ticket.update!(
                datetime_tc02: Time.zone.now,        # planned_start_date
                datetime_tc03: Time.zone.now + 5.days, # planned_end_date
                int_tc03: Random.rand(1..100),                       # planned_effort
                boolean_tc04: true                   # planned flag
              )
            end

            it 'allows agent to view accessible tickets via API' do
              with_workload_management do
                get :tickets, controller_params(
                  user_ids: user.id,
                  period: "#{Time.zone.now.strftime("%Y-%m-%d")},#{(Time.zone.now + 4.days).strftime("%Y-%m-%d")}",
                  planned: true
                )

                expect(@response).to have_http_status(:ok)
                ticket_ids = parsed_response['tickets'].map { |t| t['id'] }
                expect(ticket_ids).to include(sample_ticket.id)
              end
            end
          end
        end

        shared_examples 'agent cannot view ticket in work calendar' do
          context 'API call' do
            before(:each) do
              sample_ticket.schema_less_ticket.update!(
                datetime_tc02: Time.zone.now,        # planned_start_date
                datetime_tc03: Time.zone.now + 5.days,
                int_tc03: Random.rand(1..100),                       # planned_effort
                boolean_tc04: true                   # planned flag
              )
            end

            it 'prevents agent from viewing inaccessible tickets via API' do
              with_workload_management do
                get :tickets, controller_params(
                  user_ids: user.id,
                  period: "#{Time.zone.now.strftime("%Y-%m-%d")},#{(Time.zone.now + 4.days).strftime("%Y-%m-%d")}",
                  planned: true
                )

                expect(@response).to have_http_status(:ok)
                ticket_ids = parsed_response['tickets'].map { |t| t['id'] }
                expect(ticket_ids).not_to include(sample_ticket.id)
              end
            end
          end
        end

        shared_examples 'agent can view task in work calendar' do
          context 'API call' do
            before(:each) do
              sample_task.update!(
                planned_start_date: Time.zone.now,
                planned_end_date: Time.zone.now + 4.days,
                planned_effort: Random.rand(1..100)
              )
            end

            it 'allows agent to view accessible tasks via API' do
              with_workload_management do
                get :tasks, controller_params(
                  user_ids: user.id,
                  period: "#{Time.zone.now.strftime("%Y-%m-%d")},#{(Time.zone.now + 4.days).strftime("%Y-%m-%d")}",
                  planned: true
                )

                expect(@response).to have_http_status(:ok)
                task_ids = parsed_response['tasks'].map { |t| t['id'] }
                expect(task_ids).to include(sample_task.id)
              end
            end
          end
        end

        shared_examples 'agent cannot view task in work calendar' do
          context 'API call' do

            it 'prevents agent from viewing inaccessible tasks via API' do
              with_workload_management do
                get :tasks, controller_params(
                  user_ids: user.id,
                  period: "#{Time.zone.now.strftime("%Y-%m-%d")},#{(Time.zone.now + 4.days).strftime("%Y-%m-%d")}",
                  planned: true
                )

                expect(@response).to have_http_status(:ok)
                task_ids = parsed_response['tasks'].map { |t| t['id'] }
                expect(task_ids).not_to include(sample_task.id)
              end
            end
          end
        end

        shared_examples 'work calendar scope behaviors when agent has access to the client' do
          context 'when scope is entire_helpdesk' do
            let(:scope) { User::TOKEN_MAPPING_BY_KEY[:gl] }
            let(:sample_ticket) { create_ticket({ workspace_id: client.display_id, responder_id: user.id }, group) }
            let(:sample_task) { create_ticket_task(ticket_id: sample_ticket.id, skip_validation: true, workspace_id: client.display_id, owner_id: user.id) }

            include_examples 'agent can view ticket in work calendar'
            include_examples 'agent can view task in work calendar'
            # Agent has scope as entire helpdesk and has access to the client of the ticket, so can view in work calendar
          end

          context 'when scope is specified_groups' do
            let(:scope) { User::TOKEN_MAPPING_BY_KEY[:spec_g] }
            let(:sample_ticket) { create_ticket({ workspace_id: client.display_id, responder_id: user.id }, group) }
            let(:group_id) { group.id }
            let(:sample_task) { create_ticket_task(ticket_id: sample_ticket.id, skip_validation: true, workspace_id: client.display_id, group_id: group.id, owner_id: user.id) }

            include_examples 'agent can view ticket in work calendar'
            include_examples 'agent can view task in work calendar'
            # Agent has scope as specified groups and has access to the client of the ticket, so can view in work calendar
          end

          context 'when scope is assigned_items' do
            let(:scope) { User::TOKEN_MAPPING_BY_KEY[:res] }
            let(:sample_ticket) { create_ticket({ workspace_id: client.display_id, responder_id: user.id }) }
            let(:sample_task) { create_ticket_task(ticket_id: sample_ticket.id, skip_validation: true, workspace_id: client.display_id, owner_id: user.id) }

            include_examples 'agent can view ticket in work calendar'
            include_examples 'agent can view task in work calendar'
            # Agent has scope as assigned items and has access to the client of the ticket, so can view in work calendar
          end

          context 'when scope is member_groups' do
            let(:scope) { User::TOKEN_MAPPING_BY_KEY[:all_g] }
            let(:sample_ticket) { create_ticket({ workspace_id: client.display_id, responder_id: user.id }, group) }
            let(:group_id) { group.id }
            let(:sample_task) { create_ticket_task(ticket_id: sample_ticket.id, skip_validation: true, workspace_id: client.display_id, owner_id: user.id) }

            include_examples 'agent can view ticket in work calendar'
            include_examples 'agent can view task in work calendar'
            # Agent has scope as member groups and has access to the client of the ticket, so can view in work calendar
          end
        end

        shared_examples 'work calendar access restrictions when agent lacks access to client' do
          context 'when scope is entire_helpdesk' do
            let(:scope) { User::TOKEN_MAPPING_BY_KEY[:gl] }
            let(:sample_ticket) { create_ticket({ workspace_id: client.display_id, responder_id: user.id }) }
            let(:sample_task) { create_ticket_task(ticket_id: sample_ticket.id, skip_validation: true, workspace_id: client.display_id) }

            include_examples 'agent cannot view ticket in work calendar'
            include_examples 'agent cannot view task in work calendar'
            # Agent has scope as entire helpdesk, but does not have access to the client of the ticket
          end

          context 'when scope is specified_groups' do
            let(:scope) { User::TOKEN_MAPPING_BY_KEY[:spec_g] }
            let(:sample_ticket) { create_ticket({ workspace_id: client.display_id }, group) }
            let(:group_id) { group.id }
            let(:sample_task) { create_ticket_task(ticket_id: sample_ticket.id, skip_validation: true, workspace_id: client.display_id) }

            include_examples 'agent cannot view ticket in work calendar'
            include_examples 'agent cannot view task in work calendar'
            # Agent has scope as specified groups, but does not have access to client of the ticket
          end

          context 'when scope is assigned_items' do
            let(:scope) { User::TOKEN_MAPPING_BY_KEY[:res] }
            let(:sample_ticket) { create_ticket({ workspace_id: client.display_id, responder_id: user.id }) }
            let(:sample_task) { create_ticket_task(ticket_id: sample_ticket.id, skip_validation: true, workspace_id: client.display_id) }

            include_examples 'agent cannot view ticket in work calendar'
            include_examples 'agent cannot view task in work calendar'
            # Agent has scope as assigned items, but does not have access to the client of the ticket
          end

          context 'when scope is member_groups' do
            let(:scope) { User::TOKEN_MAPPING_BY_KEY[:all_g] }
            let(:sample_ticket) { create_ticket({ workspace_id: client.display_id }, group) }
            let(:group_id) { group.id }
            let(:sample_task) { create_ticket_task(ticket_id: sample_ticket.id, skip_validation: true, workspace_id: client.display_id) }

            include_examples 'agent cannot view ticket in work calendar'
            include_examples 'agent cannot view task in work calendar'
            # Agent has scope as member groups, but does not have access to the client of the ticket
          end
        end

        describe 'Work Calendar Access Control' do
          context 'when user has access to all clients' do
            let(:user_role_attributes) do
              [
                { role_id: role.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, assignment_scope: scope }
              ]
            end

            include_examples 'work calendar scope behaviors when agent has access to the client'
          end

          context 'when user has access to both specific client and all clients' do
            let(:user_role_attributes) do
              [
                { role_id: role.id, workspace_id: client.display_id, assignment_scope: scope },
                { role_id: role.id, workspace_id: global_workspace_id, assignment_scope: scope }
              ]
            end

            include_examples 'work calendar scope behaviors when agent has access to the client'
          end

          context "when user has access only to the entity's client" do
            let(:user_role_attributes) do
              [
                { role_id: role.id, workspace_id: client.display_id, assignment_scope: scope }
              ]
            end

            include_examples 'work calendar scope behaviors when agent has access to the client'
          end

          context 'when user has access to a different client' do
            let(:new_client) { create_client }
            let(:user_role_attributes) do
              [
                { role_id: role.id, workspace_id: new_client.display_id, assignment_scope: scope }
              ]
            end

            include_examples 'work calendar access restrictions when agent lacks access to client'
          end
        end

        context 'viewing tickets/tasks of other agents/groups' do
          # Ensure user only has access to client workspace, not all clients
          let(:user_role_attributes) do
            [
              { role_id: role.id, workspace_id: client.display_id, assignment_scope: User::TOKEN_MAPPING_BY_KEY[:gl] }
            ]
          end
          # Recreate user with restricted access to only client workspace
          let!(:user) { add_agent(@account, { role: role.id, user_roles_attributes: user_role_attributes, group_id: group.id, workspace_info: workspace_info }) }
          let(:other_agent) { add_agent(@account, { role: role.id, user_roles_attributes: user_role_attributes, group_id: group.id, workspace_info: workspace_info }) }
          let(:other_group) { create_group(@account, { workspace_id: client.display_id }) }
          let(:other_agent_ticket) { create_ticket({ workspace_id: client.display_id, responder_id: other_agent.id }) }
          let(:other_group_ticket) { create_ticket({ workspace_id: client.display_id }, other_group) }
          let(:other_agent_task) { create_ticket_task(ticket_id: other_agent_ticket.id, skip_validation: true, workspace_id: client.display_id) }
          let(:other_group_task) { create_ticket_task(ticket_id: other_group_ticket.id, skip_validation: true, workspace_id: client.display_id) }

          before do
            log_in(user)
          end

          before(:each) do
            other_agent_ticket.schema_less_ticket.update!(
              datetime_tc02: Time.zone.now,
              datetime_tc03: Time.zone.now + 5.days,
              int_tc03: Random.rand(1..100),
              boolean_tc04: true
            )
            other_group_ticket.schema_less_ticket.update!(
              datetime_tc02: Time.zone.now,
              datetime_tc03: Time.zone.now + 5.days,
              int_tc03: Random.rand(1..100),
              boolean_tc04: true
            )
            other_agent_task.update!(
              owner_id: other_agent.id,
              planned_start_date: Time.zone.now,
              planned_end_date: Time.zone.now + 5.days,
              planned_effort: Random.rand(1..100)
            )
            other_group_task.update!(
              group_id: other_group.id,
              planned_start_date: Time.zone.now,
              planned_end_date: Time.zone.now + 5.days,
              planned_effort: Random.rand(1..100)
            )
          end

          context 'when agent has access to view other agent tickets' do
            it 'allows agent to view tickets of other agents via API' do
              with_workload_management do
                get :tickets, controller_params(
                  user_ids: other_agent.id,
                  period: "#{Time.zone.now.strftime("%Y-%m-%d")},#{(Time.zone.now + 4.days).strftime("%Y-%m-%d")}",
                  planned: true
                )

                expect(@response).to have_http_status(:ok)
                ticket_ids = parsed_response['tickets'].map { |t| t['id'] }
                expect(ticket_ids).to include(other_agent_ticket.id)
              end
            end
          end

          context 'when agent does not have access to view other agent tickets' do
            let(:inaccessible_client) { create_client }
            let(:inaccessible_ticket) { create_ticket({ workspace_id: inaccessible_client.display_id, responder_id: other_agent.id }) }

            before(:each) do
              inaccessible_ticket.schema_less_ticket.update!(
                datetime_tc02: Time.zone.now,
                datetime_tc03: Time.zone.now + 5.days,
                int_tc03: Random.rand(1..100),
                boolean_tc04: true
              )
            end

            it 'prevents agent from viewing tickets of other agents in inaccessible client via API' do
              with_workload_management do
                log_in(user)
                get :tickets, controller_params(
                  user_ids: other_agent.id,
                  period: "#{Time.zone.now.strftime("%Y-%m-%d")},#{(Time.zone.now + 4.days).strftime("%Y-%m-%d")}",
                  planned: true
                )

                expect(@response).to have_http_status(:ok)
                ticket_ids = parsed_response['tickets'].map { |t| t['id'] }
                expect(ticket_ids).not_to include(inaccessible_ticket.id)
              end
            end
          end

          context 'when agent has access to view other group tickets' do
            it 'allows agent to view tickets of other groups via API' do
              with_workload_management do
                get :tickets, controller_params(
                  group_ids: other_group.id,
                  period: "#{Time.zone.now.strftime("%Y-%m-%d")},#{(Time.zone.now + 4.days).strftime("%Y-%m-%d")}",
                  planned: true
                )

                expect(@response).to have_http_status(:ok)
                ticket_ids = parsed_response['tickets'].map { |t| t['id'] }
                expect(ticket_ids).to include(other_group_ticket.id)
              end
            end
          end

          context 'when agent does not have access to view other group tickets' do
            let(:inaccessible_client) { create_client }
            let(:inaccessible_group) { create_group(@account, { workspace_id: inaccessible_client.display_id }) }
            let(:inaccessible_group_ticket) { create_ticket({ workspace_id: inaccessible_client.display_id }, inaccessible_group) }

            before(:each) do
              inaccessible_group_ticket.schema_less_ticket.update!(
                datetime_tc02: Time.zone.now,
                datetime_tc03: Time.zone.now + 5.days,
                int_tc03: Random.rand(1..100),
                boolean_tc04: true
              )
              allow(User).to receive(:current).and_return(user)
            end

            it 'prevents agent from viewing tickets of other groups in inaccessible client via API' do
              with_workload_management do
                log_in(user)
                get :tickets, controller_params(
                  group_ids: inaccessible_group.id,
                  period: "#{Time.zone.now.strftime("%Y-%m-%d")},#{(Time.zone.now + 4.days).strftime("%Y-%m-%d")}",
                  planned: true
                )

                expect(@response).to have_http_status(:ok)
                ticket_ids = parsed_response['tickets'].map { |t| t['id'] }
                expect(ticket_ids).not_to include(inaccessible_group_ticket.id)
              end
            end
          end

          context 'when agent has access to view other agent tasks' do

            it 'allows agent to view tasks of other agents via API' do
              with_workload_management do
                get :tasks, controller_params(
                  user_ids: other_agent.id,
                  period: "#{Time.zone.now.strftime("%Y-%m-%d")},#{(Time.zone.now + 4.days).strftime("%Y-%m-%d")}",
                  planned: true
                )

                expect(@response).to have_http_status(:ok)
                task_ids = parsed_response['tasks'].map { |t| t['id'] }
                expect(task_ids).to include(other_agent_task.id)
              end
            end
          end

          context 'when agent does not have access to view other agent tasks' do
            let(:inaccessible_client) { create_client }
            let(:inaccessible_ticket) { create_ticket({ workspace_id: inaccessible_client.display_id, responder_id: other_agent.id }) }
            let(:inaccessible_task) { create_ticket_task(ticket_id: inaccessible_ticket.id, skip_validation: true, workspace_id: inaccessible_client.display_id) }

            before(:each) do
              # Verify user does not have access to inaccessible_client
              allow_any_instance_of(Task::ApiTasksDelegator).to receive(:valid?).and_return(true)
              inaccessible_task.update!(
                owner_id: other_agent.id,
                planned_start_date: Time.zone.now,
                planned_end_date: Time.zone.now + 4.days,
                planned_effort: Random.rand(1..100)
              )
              allow(User).to receive(:current).and_return(user)
            end

            it 'prevents agent from viewing tasks of other agents in inaccessible client via API' do
              with_workload_management do
                log_in(user)
                get :tasks, controller_params(
                  user_ids: other_agent.id,
                  period: "#{Time.zone.now.strftime("%Y-%m-%d")},#{(Time.zone.now + 4.days).strftime("%Y-%m-%d")}",
                  planned: true
                )

                expect(@response).to have_http_status(:ok)
                task_ids = parsed_response['tasks'].map { |t| t['id'] }
                expect(task_ids).not_to include(inaccessible_task.id)
              end
            end
          end

          context 'when agent has access to view other group tasks' do
            before(:each) do
              allow_any_instance_of(Task::ApiTasksDelegator).to receive(:valid?).and_return(true)
            end

            it 'allows agent to view tasks of other groups via API' do
              with_workload_management do
                get :tasks, controller_params(
                  group_ids: other_group.id,
                  period: "#{Time.zone.now.strftime("%Y-%m-%d")},#{(Time.zone.now + 4.days).strftime("%Y-%m-%d")}",
                  planned: true
                )

                expect(@response).to have_http_status(:ok)
                task_ids = parsed_response['tasks'].map { |t| t['id'] }
                expect(task_ids).to include(other_group_task.id)
              end
            end
          end

          context 'when agent does not have access to view other group tasks' do
            let(:inaccessible_client) { create_client }
            let(:inaccessible_group) { create_group(@account, { workspace_id: inaccessible_client.display_id }) }
            let(:inaccessible_group_ticket) { create_ticket({ workspace_id: inaccessible_client.display_id }, inaccessible_group) }
            let(:inaccessible_group_task) { create_ticket_task(ticket_id: inaccessible_group_ticket.id, skip_validation: true, workspace_id: inaccessible_client.display_id) }

            before(:each) do
              allow_any_instance_of(Task::ApiTasksDelegator).to receive(:valid?).and_return(true)
              inaccessible_group_task.update!(
                group_id: inaccessible_group.id,
                planned_start_date: Time.zone.now,
                planned_end_date: Time.zone.now + 4.days,
                planned_effort: Random.rand(1..100)
              )
              allow(User).to receive(:current).and_return(user)
            end

            it 'prevents agent from viewing tasks of other groups in inaccessible client via API' do
              with_workload_management do
                log_in(user)
                get :tasks, controller_params(
                  group_ids: inaccessible_group.id,
                  period: "#{Time.zone.now.strftime("%Y-%m-%d")},#{(Time.zone.now + 4.days).strftime("%Y-%m-%d")}",
                  planned: true
                )

                expect(@response).to have_http_status(:ok)
                task_ids = parsed_response['tasks'].map { |t| t['id'] }
                expect(task_ids).not_to include(inaccessible_group_task.id)
              end
            end
          end
        end

        context 'filtering by group_ids' do
          let(:group1) { create_group(@account, { workspace_id: client.display_id }) }
          let(:group2) { create_group(@account, { workspace_id: client.display_id }) }
          let(:ticket1) { create_ticket({ workspace_id: client.display_id }, group1) }
          let(:ticket2) { create_ticket({ workspace_id: client.display_id }, group2) }
          let(:task1) { create_ticket_task(ticket_id: ticket1.id, skip_validation: true, workspace_id: client.display_id) }
          let(:task2) { create_ticket_task(ticket_id: ticket2.id, skip_validation: true, workspace_id: client.display_id) }

          before(:each) do
            ticket1.schema_less_ticket.update!(
              datetime_tc02: Time.zone.now,
              datetime_tc03: Time.zone.now + 5.days,
              int_tc03: Random.rand(1..100),
              boolean_tc04: true
            )
            ticket2.schema_less_ticket.update!(
              datetime_tc02: Time.zone.now,
              datetime_tc03: Time.zone.now + 5.days,
              int_tc03: Random.rand(1..100),
              boolean_tc04: true
            )
            task1.update!(
              group_id: group1.id,
              planned_start_date: Time.zone.now,
              planned_end_date: Time.zone.now + 5.days,
              planned_effort: Random.rand(1..100)
            )
            task2.update!(
              group_id: group2.id,
              planned_start_date: Time.zone.now,
              planned_end_date: Time.zone.now + 5.days,
              planned_effort: Random.rand(1..100)
            )
          end

          it 'filters tickets by group_ids' do
            with_workload_management do
              get :tickets, controller_params(
                group_ids: group1.id,
                period: "#{Time.zone.now.strftime("%Y-%m-%d")},#{(Time.zone.now + 4.days).strftime("%Y-%m-%d")}",
                planned: true
              )

              expect(@response).to have_http_status(:ok)
              ticket_ids = parsed_response['tickets'].map { |t| t['id'] }
              expect(ticket_ids).to include(ticket1.id)
              expect(ticket_ids).not_to include(ticket2.id)
            end
          end

          it 'filters tasks by group_ids' do
            with_workload_management do
              allow_any_instance_of(Task::ApiTasksDelegator).to receive(:valid?).and_return(true)
              get :tasks, controller_params(
                group_ids: group1.id,
                period: "#{Time.zone.now.strftime("%Y-%m-%d")},#{(Time.zone.now + 4.days).strftime("%Y-%m-%d")}",
                planned: true
              )

              expect(@response).to have_http_status(:ok)
              task_ids = parsed_response['tasks'].map { |t| t['id'] }
              expect(task_ids).to include(task1.id)
              expect(task_ids).not_to include(task2.id)
            end
          end

          it 'filters tickets by multiple group_ids' do
            with_workload_management do
              get :tickets, controller_params(
                group_ids: "#{group1.id},#{group2.id}",
                period: "#{Time.zone.now.strftime("%Y-%m-%d")},#{(Time.zone.now + 4.days).strftime("%Y-%m-%d")}",
                planned: true
              )

              expect(@response).to have_http_status(:ok)
              ticket_ids = parsed_response['tickets'].map { |t| t['id'] }
              expect(ticket_ids).to include(ticket1.id)
              expect(ticket_ids).to include(ticket2.id)
            end
          end

          it 'filters tasks by multiple group_ids' do
            with_workload_management do
              allow_any_instance_of(Task::ApiTasksDelegator).to receive(:valid?).and_return(true)
              get :tasks, controller_params(
                group_ids: "#{group1.id},#{group2.id}",
                period: "#{Time.zone.now.strftime("%Y-%m-%d")},#{(Time.zone.now + 4.days).strftime("%Y-%m-%d")}",
                planned: true
              )

              expect(@response).to have_http_status(:ok)
              task_ids = parsed_response['tasks'].map { |t| t['id'] }
              expect(task_ids).to include(task1.id)
              expect(task_ids).to include(task2.id)
            end
          end
        end
      end
    end
  end
end
