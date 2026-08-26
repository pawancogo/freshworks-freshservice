# frozen_string_literal: true

require Rails.root.join('components/problem/spec/spec_helper.rb')
require Rails.root.join('components/itil/spec/helpers/itil/time_entries_test_helper.rb')
module Problem
  RSpec.describe TimeEntriesController, type: :controller, v2_controller: true do
    routes { Problem::Engine.routes }

    include(::Itil::TimeEntriesTestHelper)
    include(::Itil::ProblemHelper)
    include UsersHelper
    include WorkspacesHelper
    include RolesHelper
    include GroupHelper

    before do
      setup
      Sidekiq::Worker.clear_all
    end

    def wrap_cname(params = {})
      { :time_entry => params }
    end

    def time_sheet(id)
      @account.time_sheets.find_by(:id => id)
    end

    def params_hash
      { :agent_id => @agent.id }
    end

    def sample_time_entry
      (@account.time_sheets.where.not(:workable_id => nil).last or create_time_sheet(:module => "problem"))
    end

    let(:problem) { create_problem }

    let(:user) { add_test_agent(@account) }

    describe '#private API' do
      before(:each) do
        stub_private_api
      end

      after(:each) do
        stub_public_api
      end

      context '#index' do
        it 'should list all the time entries' do
          prob = problem
          5.times do
            create_problem_time_entry({}, prob)
          end
          get :index, controller_params({ problem_id: prob.display_id, type: 'itil_problems' })
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
          response_hash = JSON.parse(response.body)
          expect(response_hash['time_entries'].count).to be_eql 5
          time_sheets = @account.time_sheets.where(workable_id: prob.id)
          expect(response_hash).to match_json_expression(Helpdesk::TimeSheetBlueprint.render_as_json(time_sheets, {view: :private_index, root: :time_entries }))
        end

        it 'should not list time entries for deleted problem' do
          begin
            prob = problem
            2.times do
              create_problem_time_entry({}, prob)
            end
            prob.deleted = true
            prob.save!
            get :index, controller_params({ problem_id: prob.display_id, type: 'itil_problems' })
            expect(response).to have_http_status(404)
          ensure
            prob.destroy
          end
        end
      end

      context '#show' do
        it 'should respond with a time entry' do
          prob = problem
          time_sheet = create_problem_time_entry({}, prob)
          get :show, controller_params({ id: time_sheet.id, problem_id: prob.display_id, type: 'itil_problems' })
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
          response_hash = JSON.parse(response.body)
          time_sheet = @account.time_sheets.find_by(workable_id: prob.id)
          expect(response_hash).to match_json_expression(Helpdesk::TimeSheetBlueprint.render_as_json(time_sheet, {view: :private_summary, root: :time_entry }))
        end
      end

      context '#create' do
        it 'should create a time entry' do
          prob = problem
          params_hash = time_sheet_params.merge!(problem_id: prob.display_id, type: 'itil_problems')
          post :create, construct_params(params_hash)
          expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
          response_hash = JSON.parse(response.body)
          time_sheet = @account.time_sheets.find_by(workable_id: prob.id)
          expect(response_hash).to match_json_expression(Helpdesk::TimeSheetBlueprint.render_as_json(time_sheet, {view: :private_summary, root: :time_entry }))
        end
      end

      context '#update' do
        it 'should update a time entry' do
          prob = problem
          time_sheet = create_problem_time_entry({}, prob)
          params_hash = { note: Faker::Lorem.words(number: 10).join(' ') }.merge!(id: time_sheet.id, problem_id: prob.display_id, type: 'itil_problems')
          put :update, construct_params(params_hash)
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
          response_hash = JSON.parse(response.body)
          time_sheet = @account.time_sheets.find_by(workable_id: prob.id)
          expect(response_hash).to match_json_expression(Helpdesk::TimeSheetBlueprint.render_as_json(time_sheet, {view: :private_summary, root: :time_entry }))
        end
      end

      context '#destroy' do
        it 'should delete a time entry' do
          prob = problem
          time_sheet = create_problem_time_entry({}, prob)
          delete :destroy, construct_params({ id: time_sheet.id, problem_id: prob.display_id, type: 'itil_problems' })
          expect(response).to have_http_status(204)
          time_sheet = @account.time_sheets.find_by(workable_id: prob.id)
          expect(time_sheet).to be_nil
        end
      end

      context '#toggle_timer' do
        it 'should start a timer' do
          prob = problem
          time_sheet = create_problem_time_entry({}, prob)
          put :toggle_timer, controller_params({ id: time_sheet.id, problem_id: prob.display_id, type: 'itil_problems' })
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
          response_hash = JSON.parse(response.body)
          expect(response_hash['time_entry']['timer_running']).to be_eql(true)
          time_sheet = @account.time_sheets.find_by(workable_id: prob.id)
          expect(response_hash).to match_json_expression(Helpdesk::TimeSheetBlueprint.render_as_json(time_sheet, {view: :private_index, root: :time_entry }))
        ensure
          time_sheet.destroy
        end

        it 'should stop a timer' do
          prob = problem
          time_sheet = create_problem_time_entry({timer_running: true}, prob)
          put :toggle_timer, controller_params({ id: time_sheet.id, problem_id: prob.display_id, type: 'itil_problems' })
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
          response_hash = JSON.parse(response.body)
          expect(response_hash['time_entry']['timer_running']).to be_eql(false)
          time_sheet = @account.time_sheets.find_by(workable_id: prob.id)
          expect(response_hash).to match_json_expression(Helpdesk::TimeSheetBlueprint.render_as_json(time_sheet, {view: :private_index, root: :time_entry }))
        ensure
          time_sheet.destroy
        end

        it 'should throw error if additional params sent' do
          prob = problem
          time_sheet = create_problem_time_entry({}, prob)
          put :toggle_timer, construct_params({ id: time_sheet.id, problem_id: prob.display_id, type: 'itil_problems', additional_params: 'test' })
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
          expect(JSON.parse(response.body)['code']).to be_eql('no_content_required')
        ensure
          time_sheet.destroy
        end

        it 'should fail for agent with invalid privilege' do
          prob = problem
          test_agent = add_agent(@account, role_ids: [@account.roles.agent_role.id], active: 1)
          ts = create_problem_time_entry({ agent_id: User.first.id }, prob)
          allow_any_instance_of(User).to(receive(:privilege?).and_return(true))
          allow_any_instance_of(Problem::TimeEntriesController).to receive(:current_user).and_return(test_agent)
          allow_any_instance_of(Problem::TimeEntriesController).to receive(:validatable_workspace_id).and_return(Workspace.current.id)
          allow_any_instance_of(User).to receive(:current).and_return(test_agent)
          allow_any_instance_of(User).to(receive(:privilege?).with(:edit_time_entries, prob, options: { workspace_id: Workspace.current.id }).and_return(false))
          put :toggle_timer, construct_params({ id: ts.id, problem_id: prob.display_id, type: 'itil_problems' })
          expect(response).to have_http_status(403)
          expect(JSON.parse(response.body)['code']).to be_eql('access_denied')
        ensure
          prob.destroy
        end
      end
    end

    describe '#public API' do
      before(:each) do
        stub_public_api
      end

      context '#index' do
        it 'should list all the time entries' do
          prob = problem
          5.times do
            create_problem_time_entry({}, prob)
          end
          get :index, controller_params({ problem_id: prob.display_id, type: 'itil_problems' })
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
          response_hash = JSON.parse(response.body)
          expect(response_hash['time_entries'].count).to be_eql 5
          time_sheets = @account.time_sheets.where(workable_id: prob.id)
          expect(response_hash).to match_json_expression(Helpdesk::TimeSheetBlueprint.render_as_json(time_sheets, {view: :summary, root: :time_entries }))
        end
      end

      context '#show' do
        it 'should respond with a time entry' do
          prob = problem
          time_sheet = create_problem_time_entry({}, prob)
          get :show, controller_params({ id: time_sheet.id, problem_id: prob.display_id, type: 'itil_problems' })
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
          response_hash = JSON.parse(response.body)
          time_sheet = @account.time_sheets.find_by(workable_id: prob.id)
          expect(response_hash).to match_json_expression(Helpdesk::TimeSheetBlueprint.render_as_json(time_sheet, {view: :summary, root: :time_entry }))
        end
      end

      context '#create' do
        it 'should create a time entry' do
          prob = problem
          params_hash = time_sheet_params.merge!(problem_id: prob.display_id, type: 'itil_problems')
          post :create, construct_params(params_hash)
          expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
          response_hash = JSON.parse(response.body)
          time_sheet = @account.time_sheets.find_by(workable_id: prob.id)
          expect(response_hash).to match_json_expression(Helpdesk::TimeSheetBlueprint.render_as_json(time_sheet, {view: :summary, root: :time_entry }))
        end
      end

      context '#update' do
        it 'should update a time entry' do
          prob = problem
          time_sheet = create_problem_time_entry({}, prob)
          params_hash = { note: Faker::Lorem.words(number: 10).join(' ') }.merge!(id: time_sheet.id, problem_id: prob.display_id, type: 'itil_problems')
          put :update, construct_params(params_hash)
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
          response_hash = JSON.parse(response.body)
          time_sheet = @account.time_sheets.find_by(workable_id: prob.id)
          expect(response_hash).to match_json_expression(Helpdesk::TimeSheetBlueprint.render_as_json(time_sheet, {view: :summary, root: :time_entry }))
        end
      end

      context '#destroy' do
        it 'should delete a time entry' do
          prob = problem
          time_sheet = create_problem_time_entry({}, prob)
          delete :destroy, controller_params({ id: time_sheet.id, problem_id: prob.display_id, type: 'itil_problems' })
          expect(response).to have_http_status(204)
          time_sheet = @account.time_sheets.find_by(workable_id: prob.id)
          expect(time_sheet).to be_nil
        end
      end
    end

    it("destroy") do
      timesheet = create_time_sheet(:module => "problem")
      problem = @account.problems.find_by(:id => timesheet.workable_id)
      delete(:destroy, controller_params(:id => timesheet.id, :problem_id => problem.display_id, :type => "itil_problems"))
      response.body
      assert_response(204)
    end

    it("invalid destroy") do
      timesheet = create_time_sheet(:module => "problem")
      delete(:destroy, controller_params(:id => timesheet.id, :problem_id => Faker::Number.number(digits: 21), :type => "itil_problems"))
      assert_response(404)
    end

    it("destroy deleted problem") do
      timesheet = create_time_sheet(:module => "problem")
      problem = @account.problems.find_by(:id => timesheet.workable_id)
      problem.update(:deleted => true)
      delete(:destroy, controller_params(:id => timesheet.id, :problem_id => problem.display_id, :type => "itil_problems"))
      assert_response(404)
    end

    it("index") do
      get(:index, controller_params(:problem_id => problem.display_id, :type => "itil_problems"))
      assert_response(200)
    end

    it("index with invalid id") do
      get(:index, controller_params(:problem_id => Faker::Number.number(digits: 21), :type => "itil_problems"))
      assert_response(404)
    end

    it("create") do
      params = { :note => "test", :billable => true, :timer_running => false, :time_spent => "04:00", :executed_at => Time.now.iso8601 }
      post(:create, construct_params({ :problem_id => problem.display_id, :type => "itil_problems" }, params.merge(params_hash)))
      assert_response(201)
    end

    it("create with json match") do
      primary_workspace = Workspace.primary_workspace
      test_role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: %w[view_problems manage_problems create_problems edit_problems view_tickets manage_tickets])
      ws_info = {
        workspace_info: [
          { workspace_id: primary_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2  }] }
        ]
      }
      agent = add_test_esm_agent(@account, ws_info)
      log_in(agent)
      params = { agent_id: agent.id, note: 'test', billable: true, timer_running: true }
      post(:create, construct_params({ problem_id: problem.display_id, type: 'itil_problems' }, params))
      result = time_sheet(parse_response(response.body)["time_entry"]["id"])
      match_json(time_entry_pattern(result))
      assert_response(201)
    end

    it("create invalid field") do
      params = { :agent_id => @agent.id, :note => "test", :billable => true, :timer_running => true, :test => true }
      post(:create, construct_params({ :problem_id => problem.display_id, :type => "itil_problems" }, params))
      assert_response(400)
    end

    it("create with all fields") do
      params = { :time_spent => "04:00", :executed_at => Time.now.iso8601, :note => "test", :billable => true }
      post(:create, construct_params({ :problem_id => problem.display_id, :type => "itil_problems" }, params.merge(params_hash)))
      assert_response(201)
    end

    it("update") do
      timesheet = create_time_sheet(:timer_running => true, :module => "problem")
      put(:update, construct_params({ :id => timesheet.id, :problem_id => timesheet.workable.display_id, :type => "itil_problems" }, :time_spent => "03:00", :timer_running => false, :agent_id => @agent.id))
      assert_response(200)
    end

    it("invalid update") do
      timesheet = create_time_sheet(:timer_running => true, :module => "problem")
      put(:update, construct_params({ :id => timesheet.id, :problem_id => timesheet.workable.display_id, :type => "itil_problems" }, :time_spent => "03:00", :timer_running => false, :agent_id => "test"))
      assert_response(400)
    end

    it("invalid field update") do
      timesheet = create_time_sheet(:timer_running => true, :module => "problem")
      put(:update, construct_params({ :id => timesheet.id, :problem_id => timesheet.workable.display_id, :type => "itil_problems" }, :time_spent => "03:00", :timer_running => false, :agentsss_id => "test"))
      assert_response(400)
    end

    it("update date time invalid") do
      timesheet = create_time_sheet(:timer_running => false, :module => "problem")
      put(:update, construct_params({ :id => timesheet.id, :problem_id => timesheet.workable.display_id, :type => "itil_problems" }, :executed_at => "11-12", :agent_id => @agent.id))
      assert_response(400)
    end

    it("update executed at greater current time") do
      executed_at = (Time.zone.now + 20.hours).iso8601
      timesheet = create_time_sheet(:timer_running => false, :module => "problem")
      put(:update, construct_params({ :id => timesheet.id, :problem_id => timesheet.workable.display_id, :type => "itil_problems" }, :executed_at => executed_at, :agent_id => @agent.id))
      assert_response(200)
    end

    it("update time spent when timer running") do
      timesheet = create_time_sheet(:timer_running => true, :module => "problem")
      put(:update, construct_params({ :id => timesheet.id, :problem_id => timesheet.workable.display_id, :type => "itil_problems" }, :time_spent => "09:00", :agent_id => @agent.id))
      assert_response(400)
    end

    it("update time spent when timer running is set to false") do
      primary_workspace = Workspace.primary_workspace
      test_role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: %w[view_problems manage_problems create_problems edit_problems view_tickets manage_tickets])
      ws_info = {
        workspace_info: [
          { workspace_id: primary_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2  }] }
        ]
      }
      agent = add_test_esm_agent(@account, ws_info)
      log_in(agent)
      timesheet = create_time_sheet(:timer_running => true, :module => "problem")
      put(:update, construct_params({ id: timesheet.id, problem_id: timesheet.workable.display_id, type: 'itil_problems' }, time_spent: '09:00', timer_running: false, billable: true, agent_id: agent.id))
      assert_response(200)
      match_json(time_entry_pattern({ :time_spent => "09:00" }, timesheet.reload))
    end

    it("create with invalid task id") do
      params = { :note => "test", :billable => true, :timer_running => true, :task_id => 111 }
      post(:create, construct_params({ :problem_id => problem.display_id, :type => "itil_problems" }, params.merge(params_hash)))
      assert_response(400)
    end

    it("update errors") do
      ts = create_time_sheet(:timer_running => true, :module => "problem")
      allow_any_instance_of(Itil::TimeSheet).to(receive(:update).and_return(false))
      allow_any_instance_of(Itil::TimeSheet).to(receive(:errors).and_return(:error => "Error in saving data"))
      put(:update, construct_params({ :id => ts.id, :problem_id => ts.workable.display_id, :type => "itil_problems" }, :time_spent => "09:00", :timer_running => false, :billable => true, :agent_id => @agent.id))


      assert_response(400)
      data = JSON.parse(response.body)
      expect("Validation failed").to(eq(data["description"]))
    end

    it("create errors") do
      create_time_sheet(:timer_running => true, :module => "problem")
      allow_any_instance_of(Itil::TimeSheet).to(receive(:save).and_return(false))
      allow_any_instance_of(Itil::TimeSheet).to(receive(:errors).and_return(:error => "Error in saving data"))
      params = { :note => "test", :billable => true, :timer_running => false, :time_spent => "04:00", :executed_at => Time.now.iso8601 }
      post(:create, construct_params({ :problem_id => problem.display_id, :type => "itil_problems" }, params.merge(params_hash)))


      assert_response(400)
      data = JSON.parse(response.body)
      expect("Validation failed").to(eq(data["description"]))
    end

    it("time entries with pagination") do
      begin
        (problem = create_problem
        35.times { create_time_sheet(:module => "problem", :id => problem.id) }
        get(:index, controller_params(:type => "itil_problems", :problem_id => problem.display_id, :per_page => 30, :page => 1))
        assert_response(200)
        expect((JSON.parse(response.body)["time_entries"].count == 30)).to(be_truthy)
        get(:index, controller_params(:type => "itil_problems", :problem_id => problem.display_id, :per_page => 30, :page => 2))
        assert_response(200)
        expect((JSON.parse(response.body)["time_entries"].count == 5)).to(be_truthy))
      ensure
        problem.destroy
      end
    end

    describe 'time entries privilege check at workspace level' do
      before_all do
        secondary_ws_role = create_role(privilege_list: %w[manage_problems view_time_entries edit_time_entries])
        dummy_workspace = create_workspace({ name: 'Test IT Workspace', template_type: :it})
        Workspace.primary_workspace.make_current
        agent_group = create_group(@account, { name: 'New_Agent_Group' })
        ws_info = {
          workspace_info: [
            { workspace_id: dummy_workspace.display_id, observer_of: [], member_of: [agent_group.id], roles: [{ role_id: secondary_ws_role.id }] }
          ]
        }
        @test_agent = add_test_esm_agent(@account, ws_info)
        @test_problem = create_problem({ workspace_id: dummy_workspace.display_id })
        @group = create_group(@account, { name: 'New Problem group' })
      end

      context 'when agent without view_time_entries privilege on a workspace tries to get time_entries' do
        it('should return 403 and not allow the agent to create the time entries in other change groups') do
          @test_problem.group_id = @group.id
          @test_problem.save

          allow_any_instance_of(ApiApplicationController).to(receive(:api_current_user).and_return(@test_agent))
          params = { note: 'test', billable: true, timer_running: false, time_spent: '04:00', executed_at: Time.now.iso8601 }
          post(:create, construct_params({ problem_id: @test_problem.display_id, type: 'itil_problems' }, params.merge(params_hash)))
          assert_response(403)
          match_json(request_error_pattern(:access_denied))
        end
      end

      context 'when agent without edit_time_entries privilege on a workspace tries to update time_entries' do
        it('should return 403 and not allow the agent to destroy the time entries in other groups') do
          @test_problem.group_id = @group.id
          @test_problem.save
          ts = create_time_sheet(id: @test_problem.display_id, module: 'problem')

          allow_any_instance_of(ApiApplicationController).to(receive(:api_current_user).and_return(@test_agent))
          delete(:destroy, controller_params(id: ts.id, problem_id: @test_problem.display_id, type: 'itil_problems'))
          assert_response(403)
          match_json(request_error_pattern(:access_denied))
        end
      end
    end
  end
end
