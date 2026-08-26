require_relative '../../spec_helper'
require_relative(Rails.root.join("spec/support/workspaces_helper.rb"))
require_relative(Rails.root.join("spec/support/workspace_helper.rb"))

module Ticket
  RSpec.describe ProblemsController, type: :controller, v2_controller: true do
    routes { Ticket::Engine.routes }
    include ::Ticket::TicketsTestHelper
    include ::Ticket::TicketFieldsTestHelper
    include ::Ticket::ItilAssociationHelper
    include ::Ticket::ItilCommonConstants
    include(::Itil::ProblemHelper)
    include(::WorkspacesHelper)
    include ::ConversationsTestHelper
    include ::ControllerTestHelper
    include ::GroupHelper
    include ::WorkspaceHelper
    include Itil::ModulesAssociationHelper
    include RolesHelper
    include UsersHelper

    before do
      setup
      @agent.make_current
      @ticket = create_ticket
      @problem = create_problem
      @service_request = create_ticket(:ticket_type => "Service Request")
      @alert = create_ticket(:ticket_type => "Alert")
      @alert.save!(:validate => false)
    end

    describe 'ESM API Case' do

      before_all do
        @global_ws = Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:global])
        @primary_ws = Workspace.primary_workspace
        @new_ws = create_workspaces({template_type: 1})
        @primary_ws.make_current
        @primary_tkt = create_ticket(workspace_id: @primary_ws.display_id)
        @secondary_ws_ticket = create_ticket(workspace_id: @new_ws.display_id)
        @primary_problem = create_problem( { workspace_id: @primary_ws.display_id })
        @secondary_ws_problem = create_problem( { workspace_id: @new_ws.display_id })
        test_role = create_role(privilege_list: %w[manage_tickets edit_ticket_properties])
        @ws_info = {
          role: test_role.id,
          workspace_info: [
            { workspace_id: @new_ws.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk'] }] }
          ]
        }
        @test_esm_agent = add_test_esm_agent(@account, @ws_info)
      end

      it 'should get index' do
        get :index, params: controller_params(ticket_id: @primary_tkt.display_id)[:params]
        response.status.should eql 200
        expect(JSON.parse(response.body)['problems']).to be_empty
      end

      it 'should throw 400 with ivalid filter for get index' do
        get :index, params: controller_params(ticket_id: @primary_tkt.display_id, filter: 'abcd')[:params]
        response.status.should eql 400
      end

      it 'should get index with filter list ESM account' do
        problem_count = @account.problems.permissible(User.current).visible.exclude_archived_ws.size
        has_next = problem_count > 30
        get :index, params: controller_params(ticket_id: @primary_tkt.display_id, filter: 'list', per_page: 30)[:params]
        response.status.should eql 200
        expect(JSON.parse(response.body)['meta']['has_next'].to_s).to(eq(has_next.to_s))
      end

      context 'when agent without view_problems privilege on a workspace tries to get problems of a ticket' do
        it 'should return empty list of problems' do
          login_as(@test_esm_agent)

          get :index, params: controller_params(ticket_id: @secondary_ws_ticket.display_id, filter: 'list', per_page: 30)[:params]

          response.status.should eql 200
          expect(JSON.parse(response.body)['problems']).to be_empty
        end
      end

      it 'should link problem to ticket - no archived ws' do
        put :update, construct_params({type: Ticket::ItilCommonConstants::LINK, ticket_id: @primary_tkt.display_id, id: @primary_problem.display_id})
        response.status.should eql 200
        expect(JSON.parse(response.body)['problems']).not_to be_empty
        original_wrapper = controller.class._wrapper_options
        controller.class.wrap_parameters false
        get :index, params: controller_params(ticket_id: @primary_tkt.display_id)[:params]
        response.status.should eql 200
        controller.class._wrapper_options = original_wrapper
        expect(JSON.parse(response.body)['problems']).not_to be_empty
      end
    end

    after do
      @ticket&.destroy
      @problem&.destroy
      @service_request&.destroy
      @alert&.destroy
    end

    def link_problem(ticket = @ticket)
      map_itil_records(ticket, @problem.id, :problem, :link)
    end
    def unlink_problem(ticket = @ticket)
      map_itil_records(ticket, @problem.id, :problem, :unlink)
    end
    def last_ticket_display_id
      @account.tickets.last.display_id
    end
    def invalid_ticket_display_id
      (last_ticket_display_id + Faker::Number.number(digits: 3).to_i)
    end
    def last_problem_display_id
      @account.problems.last.display_id
    end
    def invalid_problem_display_id
      (last_problem_display_id + Faker::Number.number(digits: 3).to_i)
    end
    def link_params
      { :type => (Ticket::ProblemConstants::LINK) }
    end
    def unlink_params
      { :type => (Ticket::ProblemConstants::UNLINK) }
    end
    def wrap_cname(params = {})
      { :problem => params }
    end
    def workspace_display_id
      @account.workspaces.primary_workspace.display_id
    end
    def workspace_setup
      allow(Workspace).to receive(:current_workspace).and_return(@account.workspaces.primary_workspace)
      add_agent_to_workspace(@agent, :privilege_list => (["manage_tickets"]), :workspace_display_id => workspace_display_id)
      @ws_problem = create_problem(:workspace_id => workspace_display_id)
      @ws_ticket = create_ticket(:workspace_id => workspace_display_id, :requester_id => @agent.id)
      map_itil_records(@ws_ticket, @ws_problem.id, :problem, :link)
      User.current.user_roles.each do |user_role|
        RoleAssignmentService::Update.new(user_role_obj: user_role, user_role_params: {workspace_id: workspace_display_id}).call
      end
      User.current.workspace_privileges.create(:workspace_id => workspace_display_id)
    end
    it("index") do
      begin
        (link_problem
        get(:index, controller_params(:ticket_id => @ticket.display_id))
        assert_response(200)
        index_response = JSON.parse(response.body)
        expect(index_response).to match_json_expression(response_pattern("problems", [@problem])))
      ensure
        unlink_problem
      end
    end
    it("index with workspace id") do
      begin
        (
        workspace_setup
        get(:index, controller_params(:ticket_id => @ws_ticket.display_id))
        assert_response(200)
        index_response = JSON.parse(response.body)
        expect(index_response).to match_json_expression(response_pattern("problems", [@ws_problem])))
      ensure
        (
        unlink_problem(@ws_ticket))
      end
    end
    it("index with workspace single mode") do
      begin
        (allow(Workspace).to(receive(:multi_workspace_mode?).and_return(false))

        workspace_setup
        get(:index, controller_params(:ticket_id => @ws_ticket.display_id))
        assert_response(200)
        index_response = JSON.parse(response.body)
        expect(index_response).to match_json_expression(response_pattern("problems", [@ws_problem])))
      ensure

        unlink_problem(@ws_ticket)
      end
    end
    it("index for alert") do
      begin
        (link_problem(@alert)
        get(:index, controller_params(:ticket_id => @alert.display_id))
        assert_response(200)
        index_response = JSON.parse(response.body)
        expect(index_response).to match_json_expression(response_pattern("problems", [@problem])))
      ensure
        unlink_problem(@alert)
      end
    end
    it("index for deleted ticket") do
      begin
        (ticket = create_ticket
        ticket.update(:deleted => true)
        link_problem(ticket)
        get(:index, controller_params(:ticket_id => ticket.display_id))
        assert_response(200)
        index_response = JSON.parse(response.body)
        expect(index_response).to match_json_expression(response_pattern("problems", [@problem])))
      ensure
        (unlink_problem(ticket)
        ticket&.destroy)
      end
    end
    it("index for spam ticket") do
      begin
        (ticket = create_ticket
        ticket.update(:spam => true)
        link_problem(ticket)
        get(:index, controller_params(:ticket_id => ticket.display_id))
        assert_response(200)
        index_response = JSON.parse(response.body)
        expect(index_response).to match_json_expression(response_pattern("problems", [@problem])))
      ensure
        (unlink_problem(ticket)
        ticket&.destroy)
      end
    end

    it 'index with translations' do
      begin
        link_problem
        @agent.language = 'fr'
        @agent.save
        get(:index, controller_params( ticket_id: @ticket.display_id))
        assert_response(200)
        expect(:fr).to(eq(I18n.locale))
        index_response = JSON.parse(response.body)['problems']
        expect(index_response.first['status_name']).to(be_truthy)
        expect(index_response.first['status_name']).to be_eql(I18n.t('itil.problem.status.open'))
        expect(index_response.first['priority_name']).to(be_truthy)
      ensure
        @agent.language = 'en'
        @agent.save
        I18n.locale = 'en'
        unlink_problem
      end
    end

    it("index with invalid ticket id") do
      begin
        (link_problem
        get(:index, controller_params(:ticket_id => invalid_ticket_display_id))
        assert_response(400)
        match_json([bad_request_error_pattern("ticket_id", "Ticket does not exist for provided display_id")]))
      ensure
        unlink_problem
      end
    end
    it("update with type link") do
      begin
        put :update, construct_params({ ticket_id: @ticket.display_id, id: @problem.display_id }.merge!(link_params), link_params)
        @ticket.reload
        assert_response(200)
        expect(@problem.id).to eq @ticket.problems_attribute_for_getter
      ensure
        unlink_problem
      end
    end
    it("update with type unlink") do
      link_problem
      put(:update, construct_params({ :ticket_id => @ticket.display_id, :id => @problem.display_id }.merge!(unlink_params), unlink_params))
      @ticket.reload
      assert_response(200)
      expect(nil).to(eq(@ticket.itil_ticket.problem_id))
    end
    it('update with type link without ticket edit permission') do
      (allow_any_instance_of(User).to(receive(:privilege?).with(:edit_ticket_properties, @ticket, {options: {account_level_access: false, workspace_id: nil}}).and_return(false))
       put(:update, construct_params({ ticket_id: @ticket.display_id, id: @problem.display_id }.merge!(link_params), link_params))
       @ticket.reload
       assert_response(403))
    end
    it('update with type unlink without ticket edit permission') do
      begin
        link_problem
        allow_any_instance_of(User).to(receive(:privilege?).with(:edit_ticket_properties, @ticket, {options: {account_level_access: false, workspace_id: nil}}).and_return(false))
        put(:update, construct_params({ ticket_id: @ticket.display_id, id: @problem.display_id }.merge!(unlink_params), unlink_params))
        @ticket.reload
        assert_response(403)
      ensure
        unlink_problem
      end
    end
    it("update with type link for alert") do
      begin
        put :update, construct_params({ ticket_id: @alert.display_id, id: @problem.display_id }.merge!(link_params), link_params)
        @alert.reload
        assert_response(200)
        expect(@problem.id).to eq @alert.problems_attribute_for_getter
      ensure
        unlink_problem(@alert)
      end
    end
    it("update with type unlink for alert") do
      link_problem(@alert)
      put(:update, construct_params({ :ticket_id => @alert.display_id, :id => @problem.display_id }.merge!(unlink_params), unlink_params))
      @alert.reload
      assert_response(200)
      expect(nil).to(eq(@alert.itil_ticket.problem_id))
    end
    it("update with invalid type") do
      type = Faker::Lorem.word
      params = { :type => type }
      put(:update, construct_params({ :ticket_id => invalid_ticket_display_id, :id => @problem.display_id }.merge!(params), params))
      assert_response(400)
      match_json([bad_request_error_pattern("type", "#{type} is not a valid type")])
    end
    it("update with invalid ticket display id") do
      put(:update, construct_params({ :ticket_id => invalid_ticket_display_id, :id => @problem.display_id }.merge!(link_params), link_params))
      assert_response(400)
      match_json([bad_request_error_pattern("ticket_id", "Ticket does not exist for provided display_id")])
    end
    it("update with invalid problem display id") do
      put(:update, construct_params({ :ticket_id => @ticket.display_id, :id => invalid_problem_display_id }.merge!(link_params), link_params))
      assert_response(400)
      match_json([bad_request_error_pattern("problem_display_id", "The problem does not exist or user not have permission")])
    end
    it("update when problem already associated") do
      begin
        (link_problem
        problem = create_problem
        put(:update, construct_params({ :ticket_id => @ticket.display_id, :id => problem.display_id }.merge!(link_params), link_params))
        assert_response(400)
        match_json([bad_request_error_pattern("problem_display_id", "Some other problem is associated with this ticket")]))
      ensure
        (unlink_problem
        problem.destroy)
      end
    end
    it("update with service request") do
      put(:update, construct_params({ :ticket_id => @service_request.display_id, :id => @problem.display_id }.merge!(link_params), link_params))
      assert_response(400)
      match_json([bad_request_error_pattern("ticket_display_id", "Only incident ticket and Alert can be associated with problem")])
    end
    it("update without view problems privilege") do
      begin
        (allow_any_instance_of(User).to(receive(:privilege?).and_return(true))
        allow_any_instance_of(User).to(receive(:privilege?).with(:view_problems).and_return(false))
        put(:update, construct_params({ :ticket_id => @ticket.display_id, :id => @problem.display_id }.merge!(link_params), link_params))
        assert_response(403)
        match_json(request_error_pattern(:access_denied)))
      ensure

      end
    end
    it("index when user cannot view all tickets") do
      test_role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: [:view_alerts])
      primary_ws = Workspace.primary_workspace
      ws_info = {
        workspace_info: [
          { workspace_id: primary_ws.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2  }] }
        ]
      }
      agent = add_test_esm_agent(@account, ws_info)
      allow_any_instance_of(Account).to receive(:features_included?).and_return(true)
      allow(controller).to receive(:current_user).and_return(agent)
      allow_any_instance_of(User).to(receive(:can_view_all_tickets?).and_return(false))
      get(:index, controller_params(ticket_id: @ticket.display_id))
      assert_response(400)
      match_json([bad_request_error_pattern('ticket_id', 'Ticket does not exist for provided display_id', code: :invalid_value)])
    end
    it("index without itil module feature") do
      begin
        (@account.remove_feature(:itil_modules)
        get(:index, controller_params(:ticket_id => @ticket.display_id))
        assert_response(403)
        match_json(request_error_pattern("require_feature", :feature => "Itil Modules")))
      ensure
        @account.add_feature(:itil_modules)
      end
    end
  end
end
