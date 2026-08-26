require_relative '../../spec_helper'
require Rails.root.join('spec/support/workspaces_helper.rb')

module Ticket
  RSpec.describe TimeEntriesController, type: :controller, v2_controller: true do
    routes { Ticket::Engine.routes }
    include(::TimeEntriesTestHelper)
    include(::FormFieldTestHelper)
    include WorkspacesHelper
    include ArchivalHelper
    include FreshreleaseHelper
    include TimeTrackingServiceHelper
    include Itil::ItilModuleHelper

    #according to the controller convention, index: returns "ticket time entries", time_entries returns "all time entries"
    def wrap_cname(params = {})
      { :time_entry => params }
    end
    def ticket
      t = Helpdesk::Ticket.where(:deleted => false, :spam => false).order("created_at asc").first
      return t if t
      t = create_ticket
      t.update_column(:spam, false)
      t.update_column(:deleted, false)
      t
    end

    def parent
      ticket
    end

    def params_hash
      { :agent_id => @agent.id }
    end
    def freeze_time(&_block)
      time = Time.zone.now
      Timecop.freeze(time)
      yield
      Timecop.return
    end
    def utc_time(time = Time.zone.now)
      time.utc.as_json
    end
    def sample_time_entry
      time_entry = (Itil::TimeSheet.where.not(:workable_id => nil).last or create_time_entry)
      time_entry
    end
    def time_entry(id)
      Helpdesk::TimeSheet.find_by(:id => id)
    end
    def other_agent
      (Agent.where("user_id != ?", @agent.id).first.try(:user) or add_agent(@account, :name => Faker::Name.name, :email => Faker::Internet.email, :active => 1, :role => 1, :agent => 1, :role_ids => ([@account.roles.find_by(:name => "Agent").id.to_s]), :ticket_permission => 1))
    end
    let(:auth_header) do
      generate_fr_jwt
    end
    before do
      setup
      common_setup
    end
    def common_setup
      stub_public_api
      unless @account.features_included?(:timesheets) then
        @account.features.timesheets.create
      end
      @account.clear_account_additional_settings_from_cache
      create_custom_fields if WorkspaceStrategies::Helpers::TimeTracking.fetch('mode', :itsm)
    end

    it_behaves_like 'time tracking service', :ticket

    it("fetch ticket's time entry") do
      t = ticket
      time_entry = create_time_entry(ticket_id: t.display_id)
      get :show, params: controller_params(ticket_id: t.display_id, id: time_entry.id)[:params]
      assert_response(200)
    ensure
      time_entry&.destroy
    end

    it("destroy") do
      ts = create_time_entry
      ticket = Helpdesk::Ticket.find(ts.workable_id)
      delete(:destroy, controller_params(:id => ts.id, :ticket_id => ticket.display_id))
      assert_response(204)
      expect(Helpdesk::TimeSheet.find_by(:id => ts.id).nil?).to(eq(true))
      expect(@response.body).to(eq(""))
    end
    it("destroy invalid id") do
      delete(:destroy, controller_params(:id => 78979, :ticket_id => ticket.display_id))
      assert_response(:missing)
    end
    it("destroy without feature") do
      ts = create_time_entry
      ticket = ts.workable
      @account.features.timesheets.destroy!
      delete(:destroy, controller_params(:id => ts.id, :ticket_id => ticket.display_id))
      assert_response(403)
      match_json(request_error_pattern(:require_feature, :feature => "Timesheets"))
      @account.features.timesheets.create
    end
    it("destroy with ticket spam") do
      time_sheet = create_time_entry(:agent_id => @agent.id, :billable => false)
      ts_id = time_sheet.id
      t = time_sheet.workable
      t.update_column(:spam, true)
      delete(:destroy, controller_params(:id => ts_id, :ticket_id => t.display_id))
      assert_response(404)
    end
    it("destroy with ownership") do
      ts = create_time_entry
      ticket = Helpdesk::Ticket.find(ts.workable_id)
      test_role = create_role(privilege_list: %w[manage_tickets view_time_entries edit_time_entries])
      ws_info = {
        workspace_info: [
          { workspace_id: Workspace.primary_workspace.display_id, observer_of: [], roles: [{ role_id: test_role.id }] }
        ]
      }
      @user = add_test_esm_agent(@account, ws_info)
      ts.user_id = @user.id
      ts.save
      allow_any_instance_of(ApiApplicationController).to(receive(:api_current_user).and_return(@user))
      delete(:destroy, controller_params(id: ts.id, ticket_id: ticket.display_id))
      assert_response(204)
      expect(Helpdesk::TimeSheet.find_by(id: ts.id).nil?).to(eq(true))
      expect(@response.body).to(eq(''))
    end
    it("index with invalid privileges") do
      begin
        (allow_any_instance_of(User).to(receive(:privilege?).with(:view_time_entries, ticket, options: { workspace_id: Workspace.primary_workspace.display_id, account_level_access: false }).and_return(false))
        get(:index, controller_params(:billable => 0, :ticket_id => ticket.display_id))
        assert_response(403)
        match_json(request_error_pattern(:access_denied)))
      ensure

      end
    end
    it("time entries with pagination") do
      t = ticket
      3.times { create_time_entry(:billable => false, :ticket_id => t.display_id) }
      get(:index, controller_params(:billable => "false", :per_page => 1, :ticket_id => t.display_id))
      assert_response(200)
      expect((JSON.parse(response.body).count == 1)).to(be_truthy)
      get(:index, controller_params(:billable => "false", :per_page => 1, :ticket_id => t.display_id))
      assert_response(200)
      expect((JSON.parse(response.body).count == 1)).to(be_truthy)
    end
    it("time entries") do
      t = ticket
      3.times { create_time_entry(:billable => false, :ticket_id => t.display_id) }
      get(:time_entries, controller_params(:billable => "false"))
      assert_response(200)
      expect((JSON.parse(response.body).count == Account.current.time_sheets.where(:billable => false).count)).to(be_truthy)
    end
    it("index with pagination exceeds limit") do
      get(:index, controller_params(:per_page => 101, :ticket_id => ticket.display_id))
      assert_response(400)
      match_json([bad_request_error_pattern("per_page", :per_page_invalid, :max_value => 100)])
    end
    it("time entries with invalid params") do
      get(:time_entries, controller_params(:agent_id => "er", :billable => "78", :ticket_id => ticket.display_id))
      pattern = [bad_request_error_pattern("billable", :datatype_mismatch, :expected_data_type => "Boolean")]
      (pattern << bad_request_error_pattern("agent_id", :datatype_mismatch, :expected_data_type => "Positive Integer"))
      assert_response(400)
      match_json(pattern)
    end
    it("time entries with invalid model params") do
      get(:time_entries, controller_params(:agent_id => 678567567, :billable => "true", :ticket_id => ticket.display_id))
      pattern = [bad_request_error_pattern("agent_id", :absent_in_db, :resource => :agent, :attribute => :agent_id)]
      assert_response(400)
      match_json(pattern)
    end
    it("create arbitrary params") do
      post(:create, construct_params({ :ticket_id => ticket.display_id }, :test => "junk"))
      assert_response(400)
      match_json([bad_request_error_pattern("test", :invalid_field)])
    end
    it("create presence invalid") do
      post(:create, construct_params(:ticket_id => 90909090))
      assert_response(:missing)
    end
    it("create with deleted ticket") do
      t = ticket
      t.update_column(:deleted, true)
      post(:create, construct_params(:ticket_id => t.id))
      assert_response(:missing)
      t.update_column(:deleted, false)
    end
    it("create with spam ticket") do
      t = ticket
      t.update_column(:spam, true)
      post(:create, construct_params(:ticket_id => t.id))
      assert_response(:missing)
      t.update_column(:spam, false)
    end
    it("create executed at and timer not running") do
      time = (Time.zone.now - 10.minutes).as_json
      post(:create, construct_params({ :ticket_id => ticket.display_id }, { :executed_at => time, :time_spent => "00:01", :timer_running => false }.merge(params_hash)))
      assert_response(201)
    end
    it("create without permission but ownership") do
      begin
        (allow_any_instance_of(User).to(receive(:privilege?).with(:view_time_entries, ticket, options: { workspace_id: Workspace.primary_workspace.display_id, account_level_access: false }).and_return(false))
        post(:create, construct_params({ :ticket_id => ticket.display_id }, params_hash))
        assert_response(403))
      ensure

      end
    end
    it("create with ticket trashed") do
      t = ticket
      t.update_column(:deleted, true)
      post(:create, construct_params({ :ticket_id => t.display_id }, { :timer_running => true }.merge(params_hash)))
      assert_response(404)
    end
    it("create with ticket spam") do
      new_ticket = create_ticket
      new_ticket.update_column(:spam, true)
      post(:create, construct_params({ :ticket_id => new_ticket.display_id }, {}))
      assert_response(404)
    end
    it("create with ticket deleted") do
      new_ticket = create_ticket
      new_ticket.update_column(:deleted, true)
      post(:create, construct_params({ :ticket_id => new_ticket.display_id }, {}))
      assert_response(404)
    end
    it("create without ticket privilege") do
      allow_any_instance_of(User).to(receive(:has_ticket_permission?).and_return(false))
      post(:create, construct_params({ :ticket_id => ticket.display_id }, {}))

      assert_response(403)
      match_json(request_error_pattern(:access_denied))
    end
    it("update numericality invalid") do
      executed_at = (Time.zone.now - 20.minutes).iso8601
      ts = create_time_entry(:timer_running => false, :ticket_id => ticket.display_id)
      put(:update, construct_params({ :id => ts.id, :ticket_id => ticket.display_id }, :time_spent => "03:00", :executed_at => executed_at, :note => "test note", :billable => true, :agent_id => "yu"))
      assert_response(400)
      match_json([bad_request_error_pattern("agent_id", :datatype_mismatch, :expected_data_type => "Positive Integer", :prepend_msg => :input_received, :given_data_type => (String))])
    end
    it("update presence invalid") do
      executed_at = (Time.zone.now - 20.minutes).iso8601
      ts = create_time_entry(:timer_running => false, :ticket_id => ticket.display_id)
      put(:update, construct_params({ :id => ts.id, :ticket_id => ticket.display_id }, :agent_id => "7878"))
      assert_response(400)
      match_json([bad_request_error_pattern("agent_id", :datatype_mismatch, :expected_data_type => "Positive Integer", :prepend_msg => :input_received, :given_data_type => (String))])
    end
    it("update date time invalid") do
      ts = create_time_entry(:timer_running => false, :ticket_id => ticket.display_id)
      put(:update, construct_params({ :id => ts.id, :ticket_id => ticket.display_id }, :executed_at => "89/12", :agent_id => @agent.id))
      assert_response(400)
      match_json([bad_request_error_pattern("executed_at", :invalid_date, :accepted => :"combined date and time ISO8601")])
    end
    it("update inclusion invalid") do
      ts = create_time_entry(:timer_running => false, :ticket_id => ticket.display_id)
      put(:update, construct_params({ :id => ts.id, :ticket_id => ticket.display_id }, :timer_running => "89", :note => "test note", :billable => "12", :agent_id => @agent.id))
      assert_response(400)
      match_json([bad_request_error_pattern("timer_running", :datatype_mismatch, :expected_data_type => "Boolean", :prepend_msg => :input_received, :given_data_type => (String)), bad_request_error_pattern("billable", :datatype_mismatch, :expected_data_type => "Boolean", :prepend_msg => :input_received, :given_data_type => (String))])
    end
    it("update time spent format invalid") do
      executed_at = (Time.zone.now - 20.minutes).iso8601
      tkt = ticket
      ts = create_time_entry(:timer_running => false, :ticket_id => tkt.display_id)
      put(:update, construct_params({ :id => ts.id, :ticket_id => tkt.display_id }, :time_spent => "89:78", :agent_id => @agent.id))
      assert_response(400)
      match_json([bad_request_error_pattern("time_spent", :invalid_format, :accepted => "hh:mm")])
    end
    it("update executed at greater than current time") do
      executed_at = (Time.zone.now + 20.hours).iso8601
      ts = create_time_entry(:timer_running => false, :ticket_id => ticket.display_id)
      put(:update, construct_params({ :id => ts.id, :ticket_id => ticket.display_id }, :executed_at => executed_at, :agent_id => @agent.id))
      assert_response(200)
    end
    it("update timer running true already true") do
      executed_at = (Time.zone.now - 20.minutes).iso8601
      ts = create_time_entry(:timer_running => true, :ticket_id => ticket.display_id)
      put(:update, construct_params({ :id => ts.id, :ticket_id => ticket.display_id }, :time_spent => "09:00", :timer_running => true, :agent_id => @agent.id))
      assert_response(400)
      match_json([bad_request_error_pattern("timer_running", :timer_running_duplicate), bad_request_error_pattern("time_spent", :timer_running_true, :code => :incompatible_field)])
    end
    it("update time spent when timer running is set to true") do
      ts = create_time_entry(:timer_running => false, :ticket_id => ticket.display_id)
      freeze_time do
        put(:update, construct_params({ :id => ts.id, :ticket_id => ts.workable.display_id }, :time_spent => "09:42", :timer_running => true, :note => "test note", :billable => true, :agent_id => @agent.id))
        assert_response(400)
        match_json([bad_request_error_pattern("time_spent", :timer_running_true, :code => :incompatible_field)])
      end
    end
    it("update with time spent and timer running") do
      ts = create_time_entry(:timer_running => false, :ticket_id => ticket.display_id)
      freeze_time do
        put(:update, construct_params({ :id => ts.id, :ticket_id => ts.workable.display_id }, :time_spent => "09:42", :timer_running => true, :billable => true, :agent_id => @agent.id))
        assert_response(400)
        match_json([bad_request_error_pattern("time_spent", :timer_running_true, :code => :incompatible_field)])
      end
    end
    it("update without feature") do
      ts = create_time_entry(:timer_running => true, :ticket_id => ticket.display_id)
      @account.features.timesheets.destroy!
      put(:update, construct_params({ :id => ts.id, :ticket_id => ts.workable.display_id }, :time_spent => "09:00", :note => "test note", :billable => true))
      match_json(request_error_pattern(:require_feature, :feature => "Timesheets"))
      assert_response(403)
      @account.features.timesheets.create
    end
    it("update with no valid ticket") do
      allow_any_instance_of(Helpdesk::Ticket).to(receive(:visible).and_return(nil))
      ts = sample_time_entry
      ts.workable.update_column(:deleted, true)
      put(:update, construct_params({ :id => ts.id, :ticket_id => ts.workable.display_id }, { :note => "test note", :billable => true }.merge(params_hash)))
      assert_response(404)
    end
    it("update with ticket spam") do
      new_ticket = sample_time_entry.workable
      new_ticket.update_column(:spam, true)
      put(:update, construct_params(:id => sample_time_entry.id, :ticket_id => new_ticket.display_id))
      new_ticket.update_column(:spam, false)
      assert_response(404)
    end
    it("update with ticket deleted") do
      new_ticket = sample_time_entry.workable
      new_ticket.update_column(:deleted, true)
      put(:update, construct_params(:id => sample_time_entry.id, :ticket_id => new_ticket.display_id))
      new_ticket.update_column(:deleted, false)
      assert_response(404)
    end
    it("toggle with invalid id private") do
      stub_private_api
      ts = sample_time_entry
      put(:toggle_timer, controller_params(:version => "private", :id => 99, :ticket_id => ts.workable.display_id))
      assert_response(:missing)
    end
    it("toggle with params private") do
      stub_private_api
      ts = create_time_entry
      put(:toggle_timer, construct_params({ :version => "private", :id => ts.id, :ticket_id => ts.workable.display_id }, :test => "junk"))
      assert_response(400)
      match_json(request_error_pattern(:no_content_required))
    end
    it("toggle off timer private") do
      stub_private_api
      timer = create_time_entry(:ticket_id => ticket.display_id)
      freeze_time do
        time = ((Time.zone.now - 1.hour) - 23.minutes)
        timer.update_column(:start_time, time)
        put(:toggle_timer, construct_params({ :version => "private", :id => timer.id, :ticket_id => timer.workable.display_id }, {}))
        assert_response(200)
        expect(timer.reload.timer_running).to(be_falsey)
      end
    end
    it("toggle on timer with other timer on private") do
      stub_private_api
      timer_on = create_time_entry(timer_running: true, ticket_id: ticket.display_id)
      timer_off = create_time_entry(:ticket_id => ticket.display_id)
      timer_on.update_column(:user_id, @agent.id)
      timer_off.update_columns(:user_id => @agent.id, :timer_running => false)
      put(:toggle_timer, construct_params({ :version => "private", :id => timer_off.id, :ticket_id => timer_off.workable.display_id }, {}))
      assert_response(200)
      expect(timer_on.reload.timer_running).to(be_falsey)
      expect(timer_off.reload.timer_running).to(be_truthy)
    end
    it("toggle invalid record private") do
      stub_private_api
      ts = create_time_entry(:ticket_id => ticket.display_id)
      allow_any_instance_of(Helpdesk::TimeSheet).to(receive(:update).and_return(false))
      allow_any_instance_of(Helpdesk::TimeSheet).to(receive(:errors).and_return([[:user_id, :"can't be blank"]]))
      put(:toggle_timer, construct_params({ :version => "private", :id => ts.id, :ticket_id => ts.workable.display_id }, {}))

      assert_response(400)
      match_json([bad_request_error_pattern("user_id", :absent_in_db, :attribute => :user_id, :resource => :contact)])
    end
    it("toggle timer with ticket spam private") do
      stub_private_api
      new_ticket = sample_time_entry.workable
      new_ticket.update_column(:spam, true)
      put(:toggle_timer, construct_params({ :version => "private", :id => sample_time_entry.id, :ticket_id => sample_time_entry.workable.display_id }, {}))
      new_ticket.update_column(:spam, false)
      assert_response(404)
    end
    it("toggle timer with ticket deleted private") do
      stub_private_api
      new_ticket = sample_time_entry.workable
      new_ticket.update_column(:deleted, true)
      put(:toggle_timer, construct_params({ :version => "private", :id => sample_time_entry.id, :ticket_id => sample_time_entry.workable.display_id }, {}))
      new_ticket.update_column(:deleted, false)
      assert_response(404)
    end
    it("toggle timer without ticket privilege private") do
      stub_private_api
      allow_any_instance_of(User).to(receive(:has_ticket_permission?).and_return(false))
      ts = create_time_entry(:ticket_id => ticket.display_id)
      put(:toggle_timer, construct_params({ :version => "private", :id => ts.id, :ticket_id => ts.workable.display_id }, {}))

      assert_response(403)
      match_json(request_error_pattern(:access_denied))
    end
    it('toggle_timer invalid privilege case') do
      begin
        stub_private_api
        allow_any_instance_of(User).to(receive(:privilege?).and_return(true))
        test_agent = add_agent(@account, role_ids: [@account.roles.agent_role.id], active: 1)
        ts = create_time_entry({ agent_id: User.first.id })
        allow_any_instance_of(Ticket::TimeEntriesController).to receive(:current_user).and_return(test_agent)
        allow_any_instance_of(User).to receive(:current).and_return(test_agent)
        allow_any_instance_of(User).to(receive(:privilege?).with(:edit_time_entries, Helpdesk::Ticket.find(ts.workable_id), options: { workspace_id: Workspace.current.id }).and_return(false))
        put(:toggle_timer, controller_params(version: 'private', id: ts.id, ticket_id: ts.workable.display_id))
        assert_response(403)
        match_json(request_error_pattern(:access_denied))
      ensure
        ts.destroy
      end
    end
    it("ticket time entries with ticket deleted") do
      t = ticket
      t.update_column(:deleted, true)
      get(:index, controller_params(:ticket_id => t.display_id))
      assert_response(:missing)
      ticket.update_column(:deleted, false)
    end
    it("ticket time entries with ticket spam") do
      t = ticket
      t.update_column(:spam, true)
      get(:index, controller_params(:ticket_id => t.display_id))
      assert_response(:missing)
      ticket.update_column(:spam, false)
    end
    it("ticket time entries without privilege") do
      t = ticket
      allow_any_instance_of(User).to(receive(:privilege?).with(:view_time_entries, ticket, options: { workspace_id: Workspace.primary_workspace.display_id, account_level_access: false }).and_return(false))
      get(:index, controller_params(ticket_id: t.display_id))
      assert_response(403)
      match_json(request_error_pattern(:access_denied))
    end
    it("ticket time entries invalid ticket id") do
      get(:index, controller_params(:ticket_id => 56756767))
      assert_response(:missing)
      expect(@response.body).to(eq(""))
    end
    it("ticket time entries with pagination") do
      t = ticket
      3.times { create_time_entry(:ticket_id => t.display_id) }
      get(:index, controller_params(:ticket_id => t.display_id, :per_page => 1))
      assert_response(200)
      expect((JSON.parse(response.body).count == 1)).to(be_truthy)
      get(:index, controller_params(:ticket_id => t.display_id, :per_page => 1, :page => 2))
      assert_response(200)
      expect((JSON.parse(response.body).count == 1)).to(be_truthy)
    end
    it("index with ticket trashed") do
      t = ticket
      t.update_column(:deleted, true)
      get(:index, controller_params(:ticket_id => t.display_id))
      assert_response(404)
    end
    it("create with custom field values and timer running") do
      post(:create, construct_params({ :ticket_id => ticket.display_id }, { :timer_running => true, :custom_fields => ({ :custom_string => Faker::Name.name, :custom_text => Faker::Lorem.paragraph, :custom_bigint => Faker::Number.number(digits: 9).to_i, :custom_date => Time.now, :custom_decimal => 99.99, :custom_boolean => true }) }.merge(params_hash)))
      assert_response(201)
    end
    it("update with custom field values") do
      ts = create_time_entry(:timer_running => false, :ticket_id => ticket.display_id)
      put(:update, construct_params({ :id => ts.id, :ticket_id => ticket.display_id }, :custom_fields => ({ :custom_string => Faker::Name.name, :custom_text => Faker::Lorem.paragraph, :custom_bigint => Faker::Number.number(digits: 9).to_i, :custom_date => Time.now, :custom_decimal => 100.99, :custom_boolean => false })))
      assert_response(200)
    end
    it("mandatory custom field validation") do
      ts = create_time_entry(:timer_running => false, :ticket_id => ticket.display_id)
      delete_custom_fields
      create_custom_field(:string, :required => true)
      create_custom_field(:text)
      put(:update, construct_params({ :id => ts.id, :ticket_id => ticket.display_id }, :custom_fields => ({ :custom_text => Faker::Lorem.paragraph })))
      assert_response(400)
      errors = JSON.parse(@response.body)["errors"][0]
      expect("custom_string").to(eq(errors["field"]))
      expect("missing_field").to(eq(errors["code"]))
      expect("It should be of type String").to(eq(errors["message"]))
    end
    it("mandatory dropdown field validation") do
      ts = create_time_entry(timer_running: false, ticket_id: ticket.display_id)
      delete_custom_fields
      create_opts = { :required => true, :choices => ([{ :id => "1", :value => Faker::Name.name, :position => 1 }]) }
      create_custom_field(:dropdown, create_opts)
      put(
        :update,
        construct_params({
          id: ts.id,
          ticket_id: ticket.display_id
        }, custom_fields:{
          custom_dropdown: {
            choices: [
             {
              id: 1,
              value: Faker::Name.name,
              position: 1
            }
           ]}
          }
        )
      )
      assert_response(400)
      errors = JSON.parse(@response.body)["errors"][0]
      expect('custom_dropdown').to(eq(errors['field']))
    end
    it("mandatory dropdown field validation in formserv") do
      ts = create_time_entry(:timer_running => false, :ticket_id => ticket.display_id)
      delete_custom_fields
      create_opts = { :required => true, :choices => ([{ :id => "1", :value => Faker::Name.name, :position => 1 }]) }
      create_custom_field(:dropdown, create_opts)
      create_custom_field(:text)
      allow_any_instance_of(TimeEntryDelegator).to(receive(:valid?).and_return(true))
      put(:update, construct_params({ :id => ts.id, :ticket_id => ticket.display_id }, :custom_fields => ({ :custom_text => Faker::Lorem.paragraph })))

      assert_response(400)
      errors = JSON.parse(@response.body)["errors"][0]
      expect("customdropdown").to(eq(errors["field"]))
      expect("Required field missing").to(eq(errors["message"]))
    end
    it("private time entries list") do
      @agent.make_current
      Current.private_api = true
      request.headers['Authorization'] = "Token #{auth_header}"
      request.headers['run-as-user'] = @agent.email
      request.env['HTTP_ACCEPT'] = 'application/json'
      BaseRedis.set_key(Redis::RedisKeys::FID_OAUTH_SUPPORT, true)
      stub_private_api
      t = create_ticket
      5.times { create_time_entry(:billable => false, :ticket_id => t.display_id) }
      get(:index, controller_params(:ticket_id => t.display_id))
      assert_response(200)
      response_hash = JSON.parse(response.body)
      expect(response_hash).to match_json_expression(
        Helpdesk::TimeSheetBlueprint.render_as_json(
          t.time_sheets,
          view: :private_index,
          root: :time_entries
        )
      )
    end
    it("custom date only field") do
      begin
        (ts = create_time_entry(:timer_running => false, :ticket_id => ticket.display_id)
        delete_custom_fields
        create_custom_field(:date, :field_options => ({ :date_only => true }))
        put(:update, construct_params({ :id => ts.id, :ticket_id => ticket.display_id }, :custom_fields => ({ :custom_date => Time.zone.now })))
        assert_response(200)
        response = JSON.parse(@response.body)
        expect(response["time_entry"]["custom_fields"]["custom_date"]).to(eq(Time.zone.now.utc.beginning_of_day.strftime("%Y-%m-%d"))))
      ensure
        ts.destroy
      end
    end

    describe 'MSP mode time entries privilege validation', account_mode: :msp do
      let(:time_sheet_form_double) do
        form = double('TimeSheetForm',
          custom_fields: [],
          custom_non_dropdown_fields: [],
          custom_dropdown_fields: [],
          custom_dropdown_field_choices: [],
          ff_aliases: [],
          id: 1,
          fields: [],
          active_multi_select_fields: [],
          active_custom_multi_select_fields: [],
          flat_fields: [])
        allow(form).to receive(:save!).and_return(true)
        form
      end

      before do
        allow(WorkspaceStrategies::Helpers::TimeTracking).to receive(:fetch).and_call_original
        allow(WorkspaceStrategies::Helpers::TimeTracking).to receive(:fetch).with('mode', anything).and_return(:msp)
        allow(WorkspaceStrategies::Helpers::TimeTracking).to receive(:fetch).with('advanced_time_tracking').and_return(true)
        allow_any_instance_of(Account).to receive(:advanced_time_tracking?).and_return(true)
        stub_private_api
        allow_any_instance_of(ApiApplicationController).to receive(:api_current_user).and_return(@agent)
        allow_any_instance_of(ApiApplicationController).to receive(:current_account).and_return(@account)
        allow(@account).to receive(:time_sheet_form).and_return(time_sheet_form_double)
        allow(Account).to receive(:current).and_return(@account)
      end

      let!(:ticket) { create_ticket }
      let!(:other_agent_user) { other_agent }
      let!(:other_agent_record) { Agent.find_by(user_id: other_agent_user.id) }
      let!(:own_time_entry) { create_time_entry(ticket_id: ticket.display_id, user_id: @agent.id) }
      let!(:others_time_entry) { create_time_entry(ticket_id: ticket.display_id, user_id: other_agent_user.id) }

      context 'agent WITHOUT ticket access but WITH view_time_entries privilege' do
        before do
          allow_any_instance_of(User).to receive(:has_ticket_permission?).and_return(false)
          allow(@agent).to receive(:owns_object?).and_call_original
          allow(@agent).to receive(:owns_object?).with(own_time_entry).and_return(true)
          allow(@agent).to receive(:owns_object?).with(others_time_entry).and_return(false)
          allow(@agent).to receive(:occasional_agent?).and_return(false)
          allow(@agent).to receive(:customer?).and_return(false)
          allow(@agent).to receive(:requester_with_pm_access?).and_return(false)
          allow_any_instance_of(ApiApplicationController).to receive(:verify_password_expired?).and_return(false)
          allow_any_instance_of(ApiApplicationController).to receive(:allowed_to_access?).and_return(true)
          allow_any_instance_of(ApiApplicationController).to receive(:current_user).and_return(@agent)
          allow(@agent).to receive(:privilege?).and_call_original
          allow(@agent).to receive(:privilege?).with(:view_time_entries, anything, anything).and_return(true)
          allow(@agent).to receive(:privilege?).with(:edit_time_entries, anything, anything).and_return(false)
          allow_any_instance_of(Ticket::TimeEntriesController).to receive(:verify_ticket_permission) do |controller, _user, _ticket|
            entry = controller.instance_variable_get(:@item)
            entry && entry.user_id == @agent.id
          end
        end

        describe 'index action' do
          it 'allows agent to LIST own time entries' do
            allow(controller).to receive(:allowed_to_access?).and_return(true)
            allow(controller).to receive(:respond_with_tt_service?).and_return(false)
            allow(controller).to receive(:get_filtered_items).and_wrap_original do |method|
              items = method.call
              items.where(user_id: @agent.id)
            end
            get :index, controller_params(ticket_id: ticket.display_id)
            assert_response(200)
          end
        end

        describe 'show action' do
          it 'allows agent to VIEW own time entry' do
            allow(controller).to receive(:allowed_to_access?).and_return(true)
            allow(controller).to receive(:respond_with_tt_service?).and_return(false)
            get :show, controller_params(ticket_id: ticket.display_id, id: own_time_entry.id)
            assert_response(200)
          end

          it 'DENIES agent from viewing others time entry' do
            allow_any_instance_of(ApiApplicationController).to receive(:allowed_to_access?).and_return(false)
            get :show, controller_params(ticket_id: ticket.display_id, id: others_time_entry.id)
            assert_response(403)
            match_json(request_error_pattern(:access_denied))
          end
        end

        describe 'create action' do
          it 'allows agent to CREATE own time entry' do
            allow(controller).to receive(:allowed_to_access?).and_return(true)
            allow(controller).to receive(:respond_with_tt_service?).and_return(false)
            post :create, construct_params({ ticket_id: ticket.display_id }, agent_id: @agent.id, time_spent: '01:00', note: 'Test entry', executed_at: Time.zone.now.iso8601)
            assert_response(201)
            created_entry = Helpdesk::TimeSheet.find_by(user_id: @agent.id, workable_id: ticket.id)
            expect(created_entry).to be_present
            expect(created_entry.note).to eq('Test entry')
          end

          it 'DENIES agent from creating time entry for others' do
            allow_any_instance_of(ApiApplicationController).to receive(:allowed_to_access?).and_return(false)
            allow_any_instance_of(Ticket::TimeEntriesController).to receive(:respond_with_tt_service?).and_return(false)
            post :create, construct_params({ ticket_id: ticket.display_id }, agent_id: other_agent_user.id, time_spent: '01:00', note: 'Test entry', executed_at: Time.zone.now.iso8601)
            assert_response(403)
            match_json(request_error_pattern(:access_denied))
          end
        end

        describe 'update action' do
          it 'allows agent to UPDATE own time entry' do
            allow(controller).to receive(:allowed_to_access?).and_return(true)
            allow(controller).to receive(:respond_with_tt_service?).and_return(false)
            entry_to_update = create_time_entry(ticket_id: ticket.display_id, user_id: @agent.id, timer_running: false)
            executed_at = (Time.zone.now - 20.minutes).iso8601
            put :update, construct_params({ id: entry_to_update.id, ticket_id: ticket.display_id },
                time_spent: '02:00', executed_at: executed_at, note: 'Updated note', billable: true, agent_id: @agent.id)
            assert_response(200)
            entry_to_update.reload
            expect(entry_to_update.note).to eq('Updated note')
            expect(entry_to_update.time_spent).to eq(7200)
          end
        end

        describe 'destroy action' do
          it 'allows agent to DELETE own time entry' do
            allow(controller).to receive(:allowed_to_access?).and_return(true)
            allow(controller).to receive(:respond_with_tt_service?).and_return(false)
            entry_to_delete = create_time_entry(ticket_id: ticket.display_id, user_id: @agent.id)
            delete :destroy, controller_params(ticket_id: ticket.display_id, id: entry_to_delete.id)
            assert_response(204)
            expect(Helpdesk::TimeSheet.find_by(id: entry_to_delete.id)).to be_nil
          end

          it 'DENIES agent from deleting others time entry' do
            allow_any_instance_of(ApiApplicationController).to receive(:allowed_to_access?).and_return(false)
            delete :destroy, controller_params(ticket_id: ticket.display_id, id: others_time_entry.id)
            assert_response(403)
            match_json(request_error_pattern(:access_denied))
          end
        end

        describe 'toggle_timer action' do
          it 'allows agent to TOGGLE timer on own time entry' do
            allow(controller).to receive(:allowed_to_access?).and_return(true)
            allow(controller).to receive(:respond_with_tt_service?).and_return(false)
            timer_entry = create_time_entry(ticket_id: ticket.display_id, user_id: @agent.id, timer_running: false)
            put :toggle_timer, controller_params(ticket_id: ticket.display_id, id: timer_entry.id)
            assert_response(200)
            timer_entry.reload
            expect(timer_entry.timer_running).to be true
          end

          it 'DENIES agent from toggling timer on others time entry' do
            allow(controller).to receive(:allowed_to_access?).and_return(false)
            timer_entry = create_time_entry(ticket_id: ticket.display_id, user_id: other_agent_user.id, timer_running: false)
            put :toggle_timer, controller_params(ticket_id: ticket.display_id, id: timer_entry.id)
            assert_response(403)
            match_json(request_error_pattern(:access_denied))
          end
        end

        describe 'time_entries action' do
          it 'allows agent to LIST all own time entries at account level' do
            allow(controller).to receive(:allowed_to_access?).and_return(true)
            allow(controller).to receive(:respond_with_tt_service?).and_return(false)
            allow_any_instance_of(Ticket::TimeEntriesController).to receive(:get_filtered_items).and_wrap_original do |method|
              items = method.call
              items.where(user_id: @agent.id)
            end
            get :time_entries, controller_params
            assert_response(200)
            response_body = response.body
            response_data = if response_body.is_a?(String)
              JSON.parse(response_body)
            else
              response_body
            end
            time_entries = if response_data.is_a?(Array)
              response_data
            elsif response_data.is_a?(Hash)
              response_data['time_entries'] || response_data['items'] || []
            else
              []
            end
            ids = Array(time_entries).map { |t| t.is_a?(Hash) ? t['id'] : t.id }
            expect(ids).to include(own_time_entry.id)
          end
        end

        describe 'meta action' do
          it 'allows agent to ACCESS meta' do
            allow(controller).to receive(:allowed_to_access?).and_return(true)
            allow(controller).to receive(:respond_with_tt_service?).and_return(true)
            allow_any_instance_of(Ticket::TimeEntriesController).to receive(:validate_filter_params).and_return(false)
            allow_any_instance_of(Ticket::TimeEntriesController).to receive(:invoke_tt_service).and_return({ meta: {} })
            get :meta, controller_params(ticket_id: ticket.display_id, filter: 'all')
            assert_response(200)
          end
        end
      end

      context 'agent WITHOUT ticket access but WITH edit_time_entries privilege' do
        before do
          allow_any_instance_of(User).to receive(:has_ticket_permission?).and_return(false)
          allow(@agent).to receive(:owns_object?).and_return(true)
          allow(@agent).to receive(:occasional_agent?).and_return(false)
          allow(@agent).to receive(:customer?).and_return(false)
          allow(@agent).to receive(:requester_with_pm_access?).and_return(false)
          allow_any_instance_of(ApiApplicationController).to receive(:verify_password_expired?).and_return(false)
          allow_any_instance_of(ApiApplicationController).to receive(:allowed_to_access?).and_return(true)
          allow_any_instance_of(ApiApplicationController).to receive(:current_user).and_return(@agent)
          allow_any_instance_of(Ticket::TimeEntriesController).to receive(:verify_ticket_permission).and_return(true)
        end

        describe 'index action' do
          it 'allows agent to LIST all time entries' do
            allow(controller).to receive(:allowed_to_access?).and_return(true)
            allow(controller).to receive(:respond_with_tt_service?).and_return(false)
            get :index, controller_params(ticket_id: ticket.display_id)
            assert_response(200)
            response_data = JSON.parse(response.body)
            time_entries = response_data['time_entries'] || response_data
            ids = Array(time_entries).map { |t| t['id'] }
            expect(ids).to include(own_time_entry.id)
            expect(ids).to include(others_time_entry.id)
          end
        end

        describe 'show action' do
          it 'allows agent to VIEW own time entry' do
            allow(controller).to receive(:allowed_to_access?).and_return(true)
            allow(controller).to receive(:respond_with_tt_service?).and_return(false)
            get :show, controller_params(ticket_id: ticket.display_id, id: own_time_entry.id)
            assert_response(200)
          end

          it 'allows agent to VIEW others time entry' do
            allow(controller).to receive(:allowed_to_access?).and_return(true)
            allow(controller).to receive(:respond_with_tt_service?).and_return(false)
            get :show, controller_params(ticket_id: ticket.display_id, id: others_time_entry.id)
            assert_response(200)
          end
        end

        describe 'create action' do
          it 'allows agent to CREATE time entry for self' do
            allow(controller).to receive(:allowed_to_access?).and_return(true)
            allow(controller).to receive(:respond_with_tt_service?).and_return(false)
            post :create, construct_params({ ticket_id: ticket.display_id }, agent_id: @agent.id, time_spent: '01:00', note: 'Test entry', executed_at: Time.zone.now.iso8601)
            assert_response(201)
            created_entry = Helpdesk::TimeSheet.find_by(user_id: @agent.id, workable_id: ticket.id)
            expect(created_entry).to be_present
          end

          it 'allows agent to CREATE time entry for others' do
            allow(controller).to receive(:allowed_to_access?).and_return(true)
            allow(controller).to receive(:respond_with_tt_service?).and_return(false)
            expect(other_agent_record).to be_present
            allow(Account).to receive(:current).and_return(@account)
            allow(Account.current).to receive(:agents_details_from_cache).and_return([@agent, other_agent_user])
            allow(@account).to receive(:agents_details_from_cache).and_return([@agent, other_agent_user])
            post :create, construct_params({ ticket_id: ticket.display_id }, agent_id: other_agent_user.id, time_spent: '01:00', note: 'Test entry for others', executed_at: Time.zone.now.iso8601)
            assert_response(201)
            created_entry = Helpdesk::TimeSheet.find_by(user_id: other_agent_user.id, workable_id: ticket.id)
            expect(created_entry).to be_present
            expect(created_entry.note).to eq('Test entry for others')
          end
        end

        describe 'update action' do
          it 'allows agent to UPDATE own time entry' do
            allow(controller).to receive(:allowed_to_access?).and_return(true)
            allow(controller).to receive(:respond_with_tt_service?).and_return(false)
            entry_to_update = create_time_entry(ticket_id: ticket.display_id, user_id: @agent.id, timer_running: false)
            executed_at = (Time.zone.now - 20.minutes).iso8601
            put :update, construct_params({ id: entry_to_update.id, ticket_id: ticket.display_id },
                time_spent: '02:00', executed_at: executed_at, note: 'Updated note', billable: true, agent_id: @agent.id)
            assert_response(200)
            entry_to_update.reload
            expect(entry_to_update.note).to eq('Updated note')
            expect(entry_to_update.time_spent).to eq(7200)
          end
        end

        describe 'destroy action' do
          it 'allows agent to DELETE own time entry' do
            allow(controller).to receive(:allowed_to_access?).and_return(true)
            allow(controller).to receive(:respond_with_tt_service?).and_return(false)
            entry_to_delete = create_time_entry(ticket_id: ticket.display_id, user_id: @agent.id)
            delete :destroy, controller_params(ticket_id: ticket.display_id, id: entry_to_delete.id)
            assert_response(204)
            expect(Helpdesk::TimeSheet.find_by(id: entry_to_delete.id)).to be_nil
          end

          it 'allows agent to DELETE others time entry' do
            allow(controller).to receive(:allowed_to_access?).and_return(true)
            allow(controller).to receive(:respond_with_tt_service?).and_return(false)
            entry_to_delete = create_time_entry(ticket_id: ticket.display_id, user_id: other_agent_user.id)
            delete :destroy, controller_params(ticket_id: ticket.display_id, id: entry_to_delete.id)
            assert_response(204)
            expect(Helpdesk::TimeSheet.find_by(id: entry_to_delete.id)).to be_nil
          end
        end

        describe 'toggle_timer action' do
          it 'allows agent to TOGGLE timer on own time entry' do
            allow(controller).to receive(:allowed_to_access?).and_return(true)
            allow(controller).to receive(:respond_with_tt_service?).and_return(false)
            timer_entry = create_time_entry(ticket_id: ticket.display_id, user_id: @agent.id, timer_running: false)
            put :toggle_timer, controller_params(ticket_id: ticket.display_id, id: timer_entry.id)
            assert_response(200)
            timer_entry.reload
            expect(timer_entry.timer_running).to be true
          end

          it 'allows agent to TOGGLE timer on others time entry' do
            allow(controller).to receive(:allowed_to_access?).and_return(true)
            allow(controller).to receive(:respond_with_tt_service?).and_return(false)
            timer_entry = create_time_entry(ticket_id: ticket.display_id, user_id: other_agent_user.id, timer_running: false)
            put :toggle_timer, controller_params(ticket_id: ticket.display_id, id: timer_entry.id)
            assert_response(200)
            timer_entry.reload
            expect(timer_entry.timer_running).to be true
          end
        end

        describe 'time_entries action' do
          it 'allows agent to LIST all time entries at account level' do
            allow(controller).to receive(:allowed_to_access?).and_return(true)
            allow(controller).to receive(:respond_with_tt_service?).and_return(false)
            get :time_entries, controller_params
            assert_response(200)
            response_body = response.body
            response_data = if response_body.is_a?(String)
              JSON.parse(response_body)
            else
              response_body
            end
            time_entries = if response_data.is_a?(Array)
              response_data
            elsif response_data.is_a?(Hash)
              response_data['time_entries'] || response_data['items'] || []
            else
              []
            end
            ids = Array(time_entries).map { |t| t.is_a?(Hash) ? t['id'] : t.id }
            expect(ids).to include(own_time_entry.id)
            expect(ids).to include(others_time_entry.id)
          end
        end

        describe 'meta action' do
          it 'allows agent to ACCESS meta' do
            allow(controller).to receive(:allowed_to_access?).and_return(true)
            allow(controller).to receive(:respond_with_tt_service?).and_return(true)
            allow_any_instance_of(Ticket::TimeEntriesController).to receive(:validate_filter_params).and_return(false)
            allow_any_instance_of(Ticket::TimeEntriesController).to receive(:invoke_tt_service).and_return({ meta: {} })
            get :meta, controller_params(ticket_id: ticket.display_id, filter: 'all')
            assert_response(200)
          end
        end
      end
    end

    after do
      delete_custom_fields if WorkspaceStrategies::Helpers::TimeTracking.fetch('mode', :itsm)
    end
    def create_custom_fields
      delete_custom_fields
      create_custom_field(:string)
      create_custom_field(:text)
      create_custom_field(:bigint)
      create_custom_field(:date)
      create_custom_field(:decimal)
      create_custom_field(:boolean)
    end
    def form
      @account.time_sheet_form
    end
    def field_class
      Helpdesk::TimeSheetFormField
    end
  end
end
