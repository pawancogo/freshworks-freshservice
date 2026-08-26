
require(Rails.root.join('components/itil/spec/helpers/itil/time_entries_test_helper.rb'))
module Change
  RSpec.describe TimeEntriesController, type: :controller, v2_controller: true do
    routes { Change::Engine.routes }
    include(Itil::TimeEntriesTestHelper)
    include(Itil::ChangeHelper)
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
    def change
      create_change
    end
    def time_sheet(id)
      @account.time_sheets.find_by(:id => id)
    end
    def params_hash
      { :agent_id => @agent.id }
    end
    def sample_time_entry
      (@account.time_sheets.where.not(:workable_id => nil).last or create_time_sheet(:module => "change"))
    end
    it("destroy") do
      timesheet = create_time_sheet(:module => "change")
      change = @account.itil_changes.find_by(:id => timesheet.workable_id)
      delete(:destroy, controller_params(:id => timesheet.id, :change_id => change.display_id, :type => "itil_changes"))
      response.body
      assert_response(204)
    end
    it("invalid destroy") do
      timesheet = create_time_sheet(:module => "change")
      delete(:destroy, controller_params(:id => timesheet.id, :change_id => Faker::Number.number(digits: 21), :type => "itil_changes"))
      assert_response(404)
    end
    it("destroy deleted change") do
      timesheet = create_time_sheet(:module => "change")
      change = @account.itil_changes.find_by(:id => timesheet.workable_id)
      change.update(:deleted => true)
      delete(:destroy, controller_params(:id => timesheet.id, :change_id => change.display_id, :type => "itil_changes"))
      assert_response(404)
    end
    it("index") do
      get(:index, controller_params(:change_id => change.display_id, :type => "itil_changes"))
      assert_response(200)
    end
    it('public - index should not return list for deleted change') do
      begin
        set_public_api
        chg = change
        2.times { create_time_sheet(module: 'change', id: chg.id) }
        chg.deleted = true
        chg.save!
        get(:index, controller_params(change_id: chg.display_id, type: 'itil_changes'))
        assert_response(404)
      ensure
        chg.destroy
      end
    end
    it('private - index should return list for deleted change') do
      begin
        set_private_api
        chg = change
        2.times { create_time_sheet(module: 'change', id: chg.id) }
        chg.deleted = true
        chg.save!
        get(:index, controller_params(change_id: chg.display_id, type: 'itil_changes'))
        assert_response(200)
        expect((JSON.parse(response.body)['time_entries'].count == 2)).to(be_truthy)
      ensure
        chg.destroy
        set_public_api
      end
    end
    it("index with invalid id") do
      get(:index, controller_params(:change_id => Faker::Number.number(digits: 21), :type => "itil_changes"))
      assert_response(404)
    end
    it("create") do
      params = { :note => "test", :billable => true, :timer_running => false, :time_spent => "04:00", :executed_at => Time.now.iso8601 }
      post(:create, construct_params({ :change_id => change.display_id, :type => "itil_changes" }, params.merge(params_hash)))
      assert_response(201)
    end
    it("create with json match") do
      params = { :agent_id => @agent.id, :note => "test", :billable => true, :timer_running => true }
      post(:create, construct_params({ :change_id => change.display_id, :type => "itil_changes" }, params))
      result = time_sheet(parse_response(response.body)["time_entry"]["id"])
      match_json(time_entry_pattern(result))
      assert_response(201)
    end
    it("create invalid field") do
      params = { :agent_id => @agent.id, :note => "test", :billable => true, :timer_running => true, :test => true }
      post(:create, construct_params({ :change_id => change.display_id, :type => "itil_changes" }, params))
      assert_response(400)
    end
    it("create with all fields") do
      params = { :time_spent => "04:00", :executed_at => Time.now.iso8601, :note => "test", :billable => true }
      post(:create, construct_params({ :change_id => change.display_id, :type => "itil_changes" }, params.merge(params_hash)))
      assert_response(201)
    end
    it("update") do
      timesheet = create_time_sheet(:timer_running => true, :module => "change")
      put(:update, construct_params({ :id => timesheet.id, :change_id => timesheet.workable.display_id, :type => "itil_changes" }, :time_spent => "03:00", :timer_running => false, :agent_id => @agent.id))
      assert_response(200)
    end
    it("invalid update") do
      timesheet = create_time_sheet(:timer_running => true, :module => "change")
      put(:update, construct_params({ :id => timesheet.id, :change_id => timesheet.workable.display_id, :type => "itil_changes" }, :time_spent => "03:00", :timer_running => false, :agent_id => "test"))
      assert_response(400)
    end
    it("invalid field update") do
      timesheet = create_time_sheet(:timer_running => true, :module => "change")
      put(:update, construct_params({ :id => timesheet.id, :change_id => timesheet.workable.display_id, :type => "itil_changes" }, :time_spent => "03:00", :timer_running => false, :agentsss_id => "test"))
      assert_response(400)
    end
    it("update date time invalid") do
      timesheet = create_time_sheet(:timer_running => false, :module => "change")
      put(:update, construct_params({ :id => timesheet.id, :change_id => timesheet.workable.display_id, :type => "itil_changes" }, :executed_at => "11-12", :agent_id => @agent.id))
      assert_response(400)
    end
    it("update executed at greater current time") do
      executed_at = (Time.zone.now + 20.hours).iso8601
      timesheet = create_time_sheet(:timer_running => false, :module => "change")
      put(:update, construct_params({ :id => timesheet.id, :change_id => timesheet.workable.display_id, :type => "itil_changes" }, :executed_at => executed_at, :agent_id => @agent.id))
      assert_response(200)
    end
    it("update time spent when timer running") do
      timesheet = create_time_sheet(:timer_running => true, :module => "change")
      put(:update, construct_params({ :id => timesheet.id, :change_id => timesheet.workable.display_id, :type => "itil_changes" }, :time_spent => "09:00", :agent_id => @agent.id))
      assert_response(400)
    end
    it("update time spent when timer running is set to false") do
      timesheet = create_time_sheet(:timer_running => true, :module => "change")
      put(:update, construct_params({ :id => timesheet.id, :change_id => timesheet.workable.display_id, :type => "itil_changes" }, :time_spent => "09:00", :timer_running => false, :billable => true, :agent_id => @agent.id))
      assert_response(200)
      match_json(time_entry_pattern({ :time_spent => "09:00" }, timesheet.reload))
    end
    it("create with invalid task id") do
      params = { :note => "test", :billable => true, :timer_running => true, :task_id => Faker::Number.number(digits: 21) }
      post(:create, construct_params({ :change_id => change.display_id, :type => "itil_changes" }, params.merge(params_hash)))
      assert_response(400)
    end
    it("update errors") do
      ts = create_time_sheet(:timer_running => true, :module => "change")
      allow_any_instance_of(Itil::TimeSheet).to(receive(:update).and_return(false))
      allow_any_instance_of(Itil::TimeSheet).to(receive(:errors).and_return(:error => "Error in saving data"))
      put(:update, construct_params({ :id => ts.id, :change_id => ts.workable.display_id, :type => "itil_changes" }, :time_spent => "09:00", :timer_running => false, :billable => true, :agent_id => @agent.id))

      assert_response(400)
      data = JSON.parse(response.body)
      expect("Validation failed").to(eq(data["description"]))
    end
    it("time entries with pagination") do
      begin
        (change = create_change
        35.times { create_time_sheet(:module => "change", :id => change.id) }
        get(:index, controller_params(:type => "itil_changes", :change_id => change.display_id, :per_page => 30, :page => 1))
        assert_response(200)
        expect((JSON.parse(response.body)["time_entries"].count == 30)).to(be_truthy)
        get(:index, controller_params(:type => "itil_changes", :change_id => change.display_id, :per_page => 30, :page => 2))
        assert_response(200)
        expect((JSON.parse(response.body)["time_entries"].count == 5)).to(be_truthy))
      ensure
        change.destroy
      end
    end
    it("index with pagination exceeds limit") do
      begin
        (change = create_change
        get(:index, controller_params(:type => "itil_changes", :per_page => 101, :change_id => change.display_id))
        assert_response(400))
      ensure
        change.destroy
      end
    end
    it("create errors") do
      create_time_sheet(:timer_running => true, :module => "change")
      allow_any_instance_of(Itil::TimeSheet).to(receive(:save).and_return(false))
      allow_any_instance_of(Itil::TimeSheet).to(receive(:errors).and_return(:error => "Error in saving data"))
      params = { :note => "test", :billable => true, :timer_running => false, :time_spent => "04:00", :executed_at => Time.now.iso8601 }
      post(:create, construct_params({ :change_id => change.display_id, :type => "itil_changes" }, params.merge(params_hash)))

      assert_response(400)
      data = JSON.parse(response.body)
      expect("Validation failed").to(eq(data["description"]))
    end

    describe '#private API' do
      before(:each) do
        set_private_api
      end

      after(:each) do
        set_public_api
      end

      context '#toggle_timer' do
        it 'should start a timer' do
          chg = change
          time_sheet = create_time_sheet({ module: 'change', id: chg.id, timer_running: false })
          put :toggle_timer, controller_params({ id: time_sheet.id, change_id: chg.display_id, type: 'itil_changes' })
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
          response_hash = JSON.parse(response.body)
          expect(response_hash['time_entry']['timer_running']).to be_eql(true)
          time_sheet = @account.time_sheets.find_by(workable_id: chg.id)
          expect(response_hash).to match_json_expression(Helpdesk::TimeSheetBlueprint.render_as_json(time_sheet, { view: :private_index, root: :time_entry }))
        ensure
          chg&.destroy
        end

        it 'should stop a timer' do
          chg = change
          time_sheet = create_time_sheet({ module: 'change', id: chg.id })
          put :toggle_timer, controller_params({ id: time_sheet.id, change_id: chg.display_id, type: 'itil_changes' })
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
          response_hash = JSON.parse(response.body)
          expect(response_hash['time_entry']['timer_running']).to be_eql(false)
          time_sheet = @account.time_sheets.find_by(workable_id: chg.id)
          expect(response_hash).to match_json_expression(Helpdesk::TimeSheetBlueprint.render_as_json(time_sheet, { view: :private_index, root: :time_entry }))
        ensure
          chg&.destroy
        end

        it 'should throw error if additional params sent' do
          chg = change
          time_sheet = create_time_sheet({ module: 'change', id: chg.id })
          put :toggle_timer, construct_params({ id: time_sheet.id, change_id: chg.display_id, type: 'itil_changes', additional_params: 'test' })
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
          expect(JSON.parse(response.body)['code']).to be_eql('no_content_required')
        ensure
          chg&.destroy
        end

        it 'should throw error if invalid id passed' do
          chg = change
          put :toggle_timer, construct_params({ id: 7654352411456432, change_id: chg.display_id, type: 'itil_changes' })
          expect(response).to have_http_status(404)
        ensure
          chg&.destroy
        end

        it 'should fail for agent with invalid privilege' do
          begin
            chg = change
            test_agent = add_agent(@account, role_ids: [@account.roles.agent_role.id], active: 1)
            ts = create_time_sheet({ module: 'change', id: chg.id, timer_running: false, agent_id: User.first.id })
            allow_any_instance_of(User).to(receive(:privilege?).and_return(true))
            allow_any_instance_of(Change::TimeEntriesController).to receive(:current_user).and_return(test_agent)
            allow_any_instance_of(Change::TimeEntriesController).to receive(:validatable_workspace_id).and_return(Workspace.current.id)
            allow_any_instance_of(User).to receive(:current).and_return(test_agent)
            allow_any_instance_of(User).to(receive(:privilege?).with(:edit_time_entries, chg, options: { workspace_id: Workspace.current.id }).and_return(false))
            put :toggle_timer, construct_params({ id: ts.id, change_id: ts.workable.display_id, type: 'itil_changes' })
            assert_response(403)
            match_json(request_error_pattern(:access_denied))
          ensure
            chg.destroy
          end
        end

        describe 'time entries privilege check at workspace level' do
          before_all do
            secondary_ws_role = create_role(privilege_list: %w[manage_changes view_time_entries edit_time_entries])
            dummy_workspace = create_workspace({ name: 'Test IT Workspace', template_type: :it})
            Workspace.primary_workspace.make_current
            agent_group = create_group(@account, { name: 'New_Agent_Group' })
            ws_info = {
              workspace_info: [
                { workspace_id: dummy_workspace.display_id, observer_of: [], member_of: [agent_group.id], roles: [{ role_id: secondary_ws_role.id }] }
              ]
            }
            @test_agent = add_test_esm_agent(@account, ws_info)
            @test_change = create_change({ workspace_id: dummy_workspace.display_id })
            @group = create_group(@account, { name: 'New Change Group' })
          end

          context 'when agent without view_time_entries privilege on a workspace tries to get time_entries' do
            it('should return 403 and not allow the agent to create the time entries in other change groups') do
              @test_change.group_id = @group.id
              @test_change.save

              allow_any_instance_of(ApiApplicationController).to(receive(:api_current_user).and_return(@test_agent))
              params = { note: 'test', billable: true, timer_running: false, time_spent: '04:00', executed_at: Time.now.iso8601 }
              post(:create, construct_params({ change_id: @test_change.display_id, type: 'itil_changes' }, params.merge(params_hash)))
              assert_response(403)
              match_json(request_error_pattern(:access_denied))
            end
          end

          context 'when agent without edit_time_entries privilege on a workspace tries to update time_entries' do
            it('should return 403 and not allow the agent to destroy the time entries in other change groups') do
              @test_change.group_id = @group.id
              @test_change.save
              ts = create_time_sheet(id: @test_change.display_id, module: 'change')

              allow_any_instance_of(ApiApplicationController).to(receive(:api_current_user).and_return(@test_agent))
              delete(:destroy, controller_params(id: ts.id, change_id: @test_change.display_id, type: 'itil_changes'))
              assert_response(403)
              match_json(request_error_pattern(:access_denied))
            end
          end
        end
      end
    end
  end
end
