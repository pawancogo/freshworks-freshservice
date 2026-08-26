require_relative '../../spec_helper'
require(Rails.root.join('components/itil/spec/helpers/itil/time_entries_test_helper.rb'))
module Release
  RSpec.describe TimeEntriesController, type: :controller, v2_controller: true do
    routes { Release::Engine.routes }
    include(::Itil::TimeEntriesTestHelper)
    include(::Itil::ReleaseHelper)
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
    def release
      create_release
    end
    def time_sheet(id)
      @account.time_sheets.find_by(:id => id)
    end
    def params_hash
      { :agent_id => @agent.id }
    end
    def sample_time_entry
      (@account.time_sheets.where.not(:workable_id => nil).last or create_time_sheet(:module => "release"))
    end
    it("destroy") do
      timesheet = create_time_sheet(:module => "release")
      release = @account.releases.find_by(:id => timesheet.workable_id)
      delete(:destroy, controller_params(:id => timesheet.id, :release_id => release.display_id, :type => "itil_releases"))
      response.body
      assert_response(204)
    end
    it("invalid destroy") do
      timesheet = create_time_sheet(:module => "release")
      delete(:destroy, controller_params(:id => timesheet.id, :release_id => Faker::Number.number(digits: 21), :type => "itil_releases"))
      assert_response(404)
    end
    it("destroy deleted release") do
      timesheet = create_time_sheet(:module => "release")
      release = @account.releases.find_by(:id => timesheet.workable_id)
      release.update(:deleted => true)
      delete(:destroy, controller_params(:id => timesheet.id, :release_id => release.display_id, :type => "itil_releases"))
      assert_response(404)
    end
    it("index") do
      get(:index, controller_params(:release_id => release.display_id, :type => "itil_releases"))
      assert_response(200)
    end
    it('public - index should not load list for deleted release') do
      begin
        set_public_api
        obj = release
        obj.deleted = true
        obj.save!
        get(:index, controller_params(release_id: obj.display_id, type: 'itil_releases'))
        assert_response(404)
      ensure
        obj.destroy
      end
    end
    it('private - index should load list for deleted release') do
      begin
        set_private_api
        obj = release
        2.times { create_time_sheet(module: 'release', id: obj.id) }
        obj.deleted = true
        obj.save!
        get(:index, controller_params(release_id: obj.display_id, type: 'itil_releases'))
        assert_response(200)
        expect((JSON.parse(response.body)['time_entries'].count == 2)).to(be_truthy)
      ensure
        obj.destroy
        set_public_api
      end
    end
    it("index with invalid id") do
      get(:index, controller_params(:release_id => Faker::Number.number(digits: 21), :type => "itil_releases"))
      assert_response(404)
    end
    it("create") do
      params = { :note => "test", :billable => true, :timer_running => false, :time_spent => "04:00", :executed_at => Time.now.iso8601 }
      post(:create, construct_params({ :release_id => release.display_id, :type => "itil_releases" }, params.merge(params_hash)))
      assert_response(201)
    end
    it("create with json match") do
      params = { :agent_id => @agent.id, :note => "test", :billable => true, :timer_running => true }
      post(:create, construct_params({ :release_id => release.display_id, :type => "itil_releases" }, params))
      result = time_sheet(parse_response(response.body)["time_entry"]["id"])
      match_json(time_entry_pattern(result))
      assert_response(201)
    end
    it("create invalid field") do
      params = { :agent_id => @agent.id, :note => "test", :billable => true, :timer_running => true, :test => true }
      post(:create, construct_params({ :release_id => release.display_id, :type => "itil_releases" }, params))
      assert_response(400)
    end
    it("create with all fields") do
      params = { :time_spent => "04:00", :executed_at => Time.now.iso8601, :note => "test", :billable => true }
      post(:create, construct_params({ :release_id => release.display_id, :type => "itil_releases" }, params.merge(params_hash)))
      assert_response(201)
    end
    it("update") do
      timesheet = create_time_sheet(:timer_running => true, :module => "release")
      put(:update, construct_params({ :id => timesheet.id, :release_id => timesheet.workable.display_id, :type => "itil_releases" }, :time_spent => "03:00", :timer_running => false, :agent_id => @agent.id))
      assert_response(200)
    end
    it("invalid update") do
      timesheet = create_time_sheet(:timer_running => true, :module => "release")
      put(:update, construct_params({ :id => timesheet.id, :release_id => timesheet.workable.display_id, :type => "itil_releases" }, :time_spent => "03:00", :timer_running => false, :agent_id => "test"))
      assert_response(400)
    end
    it("invalid field update") do
      timesheet = create_time_sheet(:timer_running => true, :module => "release")
      put(:update, construct_params({ :id => timesheet.id, :release_id => timesheet.workable.display_id, :type => "itil_releases" }, :time_spent => "03:00", :timer_running => false, :agentsss_id => "test"))
      assert_response(400)
    end
    it("update date time invalid") do
      timesheet = create_time_sheet(:timer_running => false, :module => "release")
      put(:update, construct_params({ :id => timesheet.id, :release_id => timesheet.workable.display_id, :type => "itil_releases" }, :executed_at => "11-12", :agent_id => @agent.id))
      assert_response(400)
    end
    it("update executed at greater current time") do
      executed_at = (Time.zone.now + 20.hours).iso8601
      timesheet = create_time_sheet(:timer_running => false, :module => "release")
      put(:update, construct_params({ :id => timesheet.id, :release_id => timesheet.workable.display_id, :type => "itil_releases" }, :executed_at => executed_at, :agent_id => @agent.id))
      assert_response(200)
    end
    it("update time spent when timer running") do
      timesheet = create_time_sheet(:timer_running => true, :module => "release")
      put(:update, construct_params({ :id => timesheet.id, :release_id => timesheet.workable.display_id, :type => "itil_releases" }, :time_spent => "09:00", :agent_id => @agent.id))
      assert_response(400)
    end
    it("update time spent when timer running is set to false") do
      timesheet = create_time_sheet(:timer_running => true, :module => "release")
      put(:update, construct_params({ :id => timesheet.id, :release_id => timesheet.workable.display_id, :type => "itil_releases" }, :time_spent => "09:00", :timer_running => false, :billable => true, :agent_id => @agent.id))
      assert_response(200)
      match_json(time_entry_pattern({ :time_spent => "09:00" }, timesheet.reload))
    end
    it("create with invalid task id") do
      params = { :note => "test", :billable => true, :timer_running => true, :task_id => 111 }
      post(:create, construct_params({ :release_id => release.display_id, :type => "itil_releases" }, params.merge(params_hash)))
      assert_response(400)
    end
    it("update errors") do
      ts = create_time_sheet(:timer_running => true, :module => "release")
      allow_any_instance_of(Itil::TimeSheet).to(receive(:update).and_return(false))
      allow_any_instance_of(Itil::TimeSheet).to(receive(:errors).and_return(:error => "Error in saving data"))
      put(:update, construct_params({ :id => ts.id, :release_id => ts.workable.display_id, :type => "itil_releases" }, :time_spent => "09:00", :timer_running => false, :billable => true, :agent_id => @agent.id))

      assert_response(400)
      data = JSON.parse(response.body)
      expect("Validation failed").to(eq(data["description"]))
    end
    it("create errors") do
      create_time_sheet(:timer_running => true, :module => "release")
      allow_any_instance_of(Itil::TimeSheet).to(receive(:save).and_return(false))
      allow_any_instance_of(Itil::TimeSheet).to(receive(:errors).and_return(:error => "Error in saving data"))
      params = { :note => "test", :billable => true, :timer_running => false, :time_spent => "04:00", :executed_at => Time.now.iso8601 }
      post(:create, construct_params({ :release_id => release.display_id, :type => "itil_releases" }, params.merge(params_hash)))

      assert_response(400)
      data = JSON.parse(response.body)
      expect("Validation failed").to(eq(data["description"]))
    end
    it("time entries with pagination") do
      begin
        (release = create_release
        35.times { create_time_sheet(:module => "release", :id => release.id) }
        get(:index, controller_params(:type => "itil_releases", :release_id => release.display_id, :per_page => 30, :page => 1))
        assert_response(200)
        expect((JSON.parse(response.body)["time_entries"].count == 30)).to(be_truthy)
        get(:index, controller_params(:type => "itil_releases", :release_id => release.display_id, :per_page => 30, :page => 2))
        assert_response(200)
        expect((JSON.parse(response.body)["time_entries"].count == 5)).to(be_truthy))
      ensure
        release.destroy
      end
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
          new_release = release
          time_sheet = create_time_sheet({ module: 'release', id: new_release.id, timer_running: false })
          put :toggle_timer, controller_params({ id: time_sheet.id, release_id: new_release.display_id, type: 'itil_releases' })
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
          response_hash = JSON.parse(response.body)
          expect(response_hash['time_entry']['timer_running']).to be_eql(true)
          time_sheet = @account.time_sheets.find_by(workable_id: new_release.id)
          expect(response_hash).to match_json_expression(Helpdesk::TimeSheetBlueprint.render_as_json(time_sheet, { view: :private_index, root: :time_entry }))
        ensure
          new_release.destroy
        end

        it 'should stop a timer' do
          new_release = release
          time_sheet = create_time_sheet({ module: 'release', id: new_release.id})
          put :toggle_timer, controller_params({ id: time_sheet.id, release_id: new_release.display_id, type: 'itil_releases' })
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
          response_hash = JSON.parse(response.body)
          expect(response_hash['time_entry']['timer_running']).to be_eql(false)
          time_sheet = @account.time_sheets.find_by(workable_id: new_release.id)
          expect(response_hash).to match_json_expression(Helpdesk::TimeSheetBlueprint.render_as_json(time_sheet, { view: :private_index, root: :time_entry }))
        ensure
          new_release.destroy
        end

        it 'should stop previous timer if new one is invoked' do
          new_release = release
          time_sheet_1 = create_time_sheet({ module: 'release', id: new_release.id, timer_running: false })
          put :toggle_timer, controller_params({ id: time_sheet_1.id, release_id: new_release.display_id, type: 'itil_releases' })
          time_sheet_2 = create_time_sheet({ module: 'release', id: new_release.id, timer_running: false })
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
          response_hash = JSON.parse(response.body)
          expect(response_hash['time_entry']['timer_running']).to be_eql(true)  # timer 1 is running

          put :toggle_timer, controller_params({ id: time_sheet_2.id, release_id: new_release.display_id, type: 'itil_releases' })
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
          response_hash = JSON.parse(response.body)
          expect(response_hash['time_entry']['timer_running']).to be_eql(true) # timer 2 is running

          time_sheet_1.reload
          time_sheet_2.reload
          expect(time_sheet_1.timer_running).to be_eql(false)  # previous timer should be stopped
          expect(time_sheet_2.timer_running).to be_eql(true)  # current timer should be running
        ensure
          new_release.destroy
        end

        it 'should throw error if additional params sent' do
          new_release = release
          time_sheet = create_time_sheet({ module: 'release', id: new_release.id })
          put :toggle_timer, construct_params({ id: time_sheet.id, release_id: new_release.display_id, type: 'itil_releases', additional_params: 'test' })
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
          expect(JSON.parse(response.body)['code']).to be_eql('no_content_required')
        ensure
          new_release.destroy
        end

        it 'should throw error if invalid timesheet id is passed' do
          new_release = release
          put :toggle_timer, construct_params({ id: 7654352411456432, release_id: new_release.display_id, type: 'itil_releases' })
          expect(response).to have_http_status(404)
        ensure
          new_release.destroy
        end

        it 'should fail for agent with invalid privilege' do
          begin
            new_release = release
            test_agent = add_agent(@account, role_ids: [@account.roles.agent_role.id], active: 1)
            time_sheet = create_time_sheet({ module: 'release', id: new_release.id, timer_running: false, agent_id: User.first.id })
            allow_any_instance_of(User).to(receive(:privilege?).and_return(true))
            allow_any_instance_of(Release::TimeEntriesController).to receive(:current_user).and_return(test_agent)
            allow_any_instance_of(Release::TimeEntriesController).to receive(:validatable_workspace_id).and_return(Workspace.current.id)
            allow_any_instance_of(User).to(receive(:privilege?).with(:edit_time_entries, new_release, options: { workspace_id: Workspace.current.id }).and_return(false))
            put :toggle_timer, construct_params({ id: time_sheet.id, release_id: time_sheet.workable.display_id, type: 'itil_releases' })
            assert_response(403)
            match_json(request_error_pattern(:access_denied))
          ensure
            new_release.destroy
          end
        end

        describe 'time entries privilege check at workspace level' do
          before_all do
            secondary_ws_role = create_role(privilege_list: %w[manage_releases view_time_entries edit_time_entries])
            dummy_workspace = create_workspace({ name: 'Test IT Workspace', template_type: :it })
            Workspace.primary_workspace.make_current
            agent_group = create_group(@account, { name: 'New_Agent_Group' })
            ws_info = {
              workspace_info: [
                { workspace_id: dummy_workspace.display_id, observer_of: [], member_of: [agent_group.id], roles: [{ role_id: secondary_ws_role.id }] }
              ]
            }
            @test_agent = add_test_esm_agent(@account, ws_info)
            @test_release = create_release({ workspace_id: dummy_workspace.display_id })
            @group = create_group(@account, { name: 'New Release group' })
          end

          context 'when agent without view_time_entries privilege on a workspace tries to get time_entries' do
            it('should return 403 and not allow the agent to create the time entries in other change groups') do
              @test_release.group_id = @group.id
              @test_release.save

              allow_any_instance_of(ApiApplicationController).to(receive(:api_current_user).and_return(@test_agent))
              params = { note: 'test', billable: true, timer_running: false, time_spent: '04:00', executed_at: Time.now.iso8601 }
              post(:create, construct_params({ release_id: @test_release.display_id, type: 'itil_releases' }, params.merge(params_hash)))
              assert_response(403)
              match_json(request_error_pattern(:access_denied))
            end
          end

          context 'when agent without edit_time_entries privilege on a workspace tries to update time_entries' do
            it('should return 403 and not allow the agent to destroy the time entries in other groups') do
              @test_release.group_id = @group.id
              @test_release.save
              ts = create_time_sheet(id: @test_release.display_id, module: 'release')

              allow_any_instance_of(ApiApplicationController).to(receive(:api_current_user).and_return(@test_agent))
              delete(:destroy, controller_params(id: ts.id, release_id: @test_release.display_id, type: 'itil_releases'))
              assert_response(403)
              match_json(request_error_pattern(:access_denied))
            end
          end
        end
      end
    end
  end
end
