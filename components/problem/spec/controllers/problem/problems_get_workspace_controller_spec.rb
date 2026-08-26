require Rails.root.join('components/problem/spec/spec_helper.rb')
require(Rails.root.join("spec/support/itil/admin_helper.rb"))
require(Rails.root.join("spec/support/workspaces_helper.rb"))
require(Rails.root.join('components/itil/spec/helpers/itil/workspace_helper.rb'))
module Problem
  RSpec.describe ProblemsController, type: :controller, v2_controller: true do
    routes { Problem::Engine.routes }
    include(::Itil::ProblemHelper)
    include(::ProblemTestHelper)
    include(::Ticket::TicketsTestHelper)
    include(::SearchStubHelper)
    include(::AttachmentHelper)
    include(::WorkspacesHelper)
    include(::Itil::AdminHelper)
    include(::Itil::WorkspaceHelper)
    before do
      setup
      Sidekiq::Worker.clear_all
    end
    def single_workspace_setup
      allow(Workspace).to receive(:multi_workspace_mode?).and_return(false)

    end
    it("private api search with workspace") do
      begin
        (
        subject = (Faker::Lorem.word + Time.zone.now.to_s)
        problem = create_problem(:subject => subject, :workspace_id => workspace_display_id)
        stub_search_service_request([problem.id], "problem")
        get(:itil_search, controller_params(:type => "PROBLEM", :q => subject))
        assert_response(200)
        expect(workspace_display_id).to(eq(JSON.parse(response.body)["problems"].first["workspace_id"])))
      ensure
        (
        problem&.destroy)
      end
    end
    it("private api search with workspace single mode") do
      begin
        (single_workspace_setup
        subject = (Faker::Lorem.word + Time.zone.now.to_s)
        problem = create_problem(:subject => subject, :workspace_id => workspace_display_id)
        stub_search_service_request([problem.id], "problem")
        get(:itil_search, controller_params(:type => "PROBLEM", :q => subject))
        assert_response(200)
        expect(JSON.parse(response.body)["problems"].first.key?("workspace_id")).to(eq(true)))
      ensure
        problem&.destroy
      end
    end
    it("private index problem with workspace") do
      begin
        (stub_private_api

        get(:index, controller_params(:type => "PROBLEM"))
        problems = JSON.parse(response.body)["problems"]
        assert_response(200)
        problems.each { |problem| expect(problem.key?("workspace_id")).to(eq(true)) })
      ensure
        (
        stub_public_api)
      end
    end
    it("private index problem with workspace single mode") do
      begin
        (stub_private_api
        single_workspace_setup
        get(:index, controller_params(:type => "PROBLEM"))
        problems = JSON.parse(response.body)["problems"]
        assert_response(200)
        problems.each { |problem| expect(problem.key?("workspace_id")).to(eq(true)) })
      ensure
        stub_public_api
      end
    end
    it("public index problem should not have workspace") do
      begin
        stub_private_api
        primary_workspace = Workspace.primary_workspace
        test_role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: %w[view_problems manage_problems create_problems edit_problems])
        ws_info = {
          workspace_info: [
            { workspace_id: primary_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2  }] }
          ]
        }
        agent = add_test_esm_agent(@account, ws_info)
        log_in(agent)
        get(:index, controller_params(:type => "PROBLEM"))
        problems = JSON.parse(response.body)["problems"]
        assert_response(200)
        problems.each do |problem|
          expect(problem.key?('workspace_id')).to(eq(true))
        end
      ensure

      end
    end
    it("private show with workspace") do
      begin
        (stub_private_api

        add_agent_to_workspace(@agent, :privilege_list => privilege_list("problem", "get"), :workspace_display_id => workspace_display_id)
        problem = create_problem(:workspace_id => workspace_display_id)
        get(:show, controller_params(:type => "PROBLEM", :id => problem.display_id))
        assert_response(200)
        response_problem = JSON.parse(response.body)["problem"]
        expect(workspace_display_id).to(eq(response_problem["workspace_id"])))
      ensure
        (
        problem&.destroy
        stub_public_api)
      end
    end
    it("private show with workspace single mode") do
      begin
        (stub_private_api
        single_workspace_setup
        add_agent_to_workspace(@agent, :privilege_list => privilege_list("problem", "get"), :workspace_display_id => workspace_display_id)
        problem = create_problem(:workspace_id => workspace_display_id)
        get(:show, controller_params(:type => "PROBLEM", :id => problem.display_id))
        assert_response(200)
        expect(JSON.parse(response.body)["problem"].key?("workspace_id")).to(eq(true)))
      ensure
        problem&.destroy
        stub_public_api
      end
    end
    it("public show should not have workspace") do
      begin
        stub_public_api

        add_agent_to_workspace(@agent, :privilege_list => privilege_list("problem", "get"), :workspace_display_id => workspace_display_id)
        problem = create_problem(:workspace_id => workspace_display_id)
        get(:show, controller_params(:type => "PROBLEM", :id => problem.display_id))
        assert_response(200)
        response_problem = JSON.parse(response.body)["problem"]
        expect(response_problem.key?('workspace_id')).to(eq(true))
      ensure
        (
        problem&.destroy)
      end
    end
  end
end
