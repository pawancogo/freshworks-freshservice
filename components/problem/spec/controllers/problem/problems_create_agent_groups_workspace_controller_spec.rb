require Rails.root.join('components/problem/spec/spec_helper.rb')
require(Rails.root.join("spec/support/itil/admin_helper.rb"))
require(Rails.root.join("spec/support/workspaces_helper.rb"))
require(Rails.root.join('components/itil/spec/helpers/itil/workspace_form_fields_helper.rb'))
require(Rails.root.join('components/itil/spec/helpers/itil/workspace_helper.rb'))
module Problem
  RSpec.describe ProblemsController, type: :controller, v2_controller: true do
    routes { Problem::Engine.routes }
    include(::JsonPattern)
    include(::Itil::ProblemHelper)
    include(::ProblemTestHelper)
    include(::Ticket::TicketsTestHelper)
    include(::WorkspacesHelper)
    include(::Itil::AdminHelper)
    include(::Itil::WorkspaceFormFieldsHelper)
    include(::Problem::WorkspaceHelper)
    include(::Itil::WorkspaceHelper)
    include(::Problem::WorkspaceCreateAssertHelper)
    before do
      setup
      Sidekiq::Worker.clear_all
    end
    it("private problem create with agents in same workspace") do
      begin
        (stub_private_api
        workspace_setup("problem")
        post(:create, construct_params({ :type => "PROBLEM" }, problem_params.merge(:agent_id => @agent.id)))
        assert_response(201)
        result = parse_response(@response.body)
        expect(primary_workspace.display_id).to(eq(result["problem"]["workspace_id"]))
        expect(@agent.id).to(eq(result["problem"]["agent_id"])))
      ensure
        (stub_public_api
        )
      end
    end
    it("private problem create with agents across workspace") do
      begin
        stub_private_api
        workspace_setup("problem")
        new_workspace = create_workspace
        user = add_test_agent(@account, role: Role.find_by(name: 'IT Agent').id)
        add_agent_to_workspace(user, :workspace_display_id => new_workspace.display_id, :privilege_list => privilege_list("problem"))
        post(:create, construct_params({ :type => "PROBLEM" }, problem_params.merge(:agent_id => user.id)))
        assert_response(400)
        match_json([bad_request_error_pattern('agent_id', 'Invalid agent_id')])
      ensure
        stub_public_api
        new_workspace&.destroy
        user&.delete
      end
    end
    it("private problem create with groups in same workspace") do
      begin
        (stub_private_api
        workspace_setup("problem")
        group = create_group(@account, :workspace_id => primary_workspace.display_id)
        post(:create, construct_params({ :type => "PROBLEM" }, problem_params.merge(:group_id => group.id)))
        assert_response(201)
        group_agent_assert(group))
      ensure
        (stub_public_api

        group&.destroy)
      end
    end
    it("private problem create with groups across workspace") do
      begin
        (stub_private_api
        workspace_setup("problem")
        new_workspace = create_workspace
        group = create_group(@account, :workspace_id => new_workspace.display_id)
        post(:create, construct_params({ :type => "PROBLEM" }, problem_params.merge(:group_id => group.id)))
        assert_response(400)
        match_json([bad_request_error_pattern("group_id", "Invalid group_id")]))
      ensure
        (stub_public_api

        group&.destroy
        new_workspace&.destroy)
      end
    end
    it("private problem create with agents groups in same workspace") do
      begin
        (stub_private_api
        workspace_setup("problem")
        group = create_group(@account, :workspace_id => primary_workspace.display_id)
        @agent.agent_groups.create(:group_id => group.id, :observer => false, :workspace_id => primary_workspace.display_id)
        post(:create, construct_params({ :type => "PROBLEM" }, problem_params.merge(:group_id => group.id, :agent_id => @agent.id)))
        assert_response(201)
        group_agent_assert(group, @agent))
      ensure
        (stub_public_api

        group&.destroy)
      end
    end
    it("private problem create with agents groups across workspace") do
      begin
        stub_private_api
        workspace_setup("problem")
        new_workspace = create_workspace
        group = create_group(@account, :workspace_id => new_workspace.display_id)
        post(:create, construct_params({ :type => "PROBLEM" }, problem_params.merge(:group_id => group.id, :agent_id => @agent.id)))
        assert_response(400)
        match_json([bad_request_error_pattern('group_id', 'Invalid group_id')])
      ensure
        (stub_public_api

        group&.destroy
        new_workspace&.destroy)
      end
    end
  end
end
