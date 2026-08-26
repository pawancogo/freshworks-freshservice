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
    include(::AttachmentHelper)
    include(::WorkspacesHelper)
    include(::Itil::AdminHelper)
    include(::Itil::WorkspaceFormFieldsHelper)
    include(::Problem::WorkspaceHelper)
    include(::Itil::WorkspaceHelper)
    include(::Problem::WorkspaceCreateAssertHelper)
    include Itil::ModulesAssociationHelper

    before do
      setup
      Sidekiq::Worker.clear_all
    end
    it("public problem create with workspace") do
      begin
        stub_public_api
        workspace_setup("problem")
        post(:create, construct_params({ :type => "PROBLEM" }, problem_params(:workspace_display_id => primary_workspace.display_id)))
        assert_response(201)
        expect(parse_response(@response.body)['problem'].key?('workspace_id')).to(eq(true))
      ensure

      end
    end
    it("private problem create with invalid workspace id") do
      begin
        (stub_private_api
        workspace_setup("problem", false)
        post(:create, construct_params({ :type => "PROBLEM" }, problem_params(:workspace_display_id => Faker::Number.number(digits: 21))))
        assert_response(403))
      ensure
        (stub_public_api
        )
      end
    end
    it("private problem create with invalid workspace id type") do
      begin
        (stub_private_api
        workspace_setup("problem", false)
        post(:create, construct_params({ :type => "PROBLEM" }, problem_params(:workspace_display_id => Faker::Lorem.word)))
        assert_response(403))
      ensure
        (stub_public_api
        )
      end
    end
    it("private problem create without workspace id") do
      begin
        (stub_private_api
        workspace_setup("problem", false)
        params = problem_params.except(:workspace_id)
        post(:create, construct_params({ :type => "PROBLEM" }, params))
        assert_response(201)
        expect(primary_workspace.display_id).to(eq(parse_response(@response.body)["problem"]["workspace_id"])))
      ensure
        (stub_public_api
        )
      end
    end
    it("private problem create in workspace user do not have permission") do
      begin
        (stub_private_api
        workspace_setup("problem", false)
        new_workspace = create_workspace(:name => "IT Equivalent", :template_type => :it)
        post(:create, construct_params({ :type => "PROBLEM" }, problem_params(:workspace_display_id => new_workspace.display_id)))
        assert_response(403))
      ensure
        (stub_public_api
        )
      end
    end
    it("private problem create problem with attachments and workspace") do
      begin
        (stub_private_api
        workspace_setup("problem")
        params = problem_params
        attachment = build_attachment
        params[:attachments] = [attachment&.id]
        post(:create, construct_params({ :type => "PROBLEM" }, params))
        attachment_assert(attachment))
      ensure
        (stub_public_api

        attachment&.destroy)
      end
    end
    it("private problem create problem with cloud attachments and workspace") do
      begin
        (stub_private_api
        workspace_setup("problem")
        params = problem_params
        cloud_hash = { :name => "test1.jpg", :attachment_url => "https://drive.google.com/file/d/test1.jpg", :provider => "google_drive" }
        params[:cloud_attachments] = [cloud_hash]
        post(:create, construct_params({ :type => "PROBLEM" }, params))
        cloud_attachment_assert)
      ensure
        (stub_public_api
        )
      end
    end
    it("private problem create and associate with ticket with workspace") do
      begin
        (stub_private_api
        workspace_setup("problem", true, ["manage_tickets"])
        new_workspace = create_workspace(:name => "IT Equivalent", :template_type => :it)
        add_agent_to_workspace(@agent, :privilege_list => (["manage_tickets"]), :workspace_display_id => new_workspace.display_id)
        ticket = create_ticket(:workspace_id => new_workspace.display_id, :requester_id => @agent.id)
        post(:create, construct_params(ticket_problem_params(primary_workspace, ticket)))
        result = parse_response(@response.body)
        problem = @account.problems.find_by(:display_id => result["problem"]["id"])
        assert_for_create_problem_and_associate_with_ticket(ticket, result, problem))
      ensure
        (stub_public_api

        ticket&.destroy
        problem&.destroy)
      end
    end
    it("private problem create and associate with alert ticket with workspace") do
      begin
        (stub_private_api
        workspace_setup("problem", true, ["manage_tickets"])
        new_workspace = create_workspace(:name => "IT Equivalent", :template_type => :it)
        add_agent_to_workspace(@agent, :privilege_list => (["manage_tickets"]), :workspace_display_id => new_workspace.display_id)
        ticket = create_ticket(:ticket_type => "Alert", :workspace_id => new_workspace.display_id, :requester_id => @agent.id)
        ticket.save!(:validate => false)
        post(:create, construct_params(ticket_problem_params(primary_workspace, ticket)))
        result = parse_response(@response.body)
        problem = @account.problems.find_by(:display_id => result["problem"]["id"])
        assert_for_create_problem_and_associate_with_ticket(ticket, result, problem))
      ensure
        (stub_public_api

        ticket&.destroy
        problem&.destroy)
      end
    end
    it("private problem create with service request with workspace") do
      begin
        (stub_private_api
        workspace_setup("problem", true, ["manage_tickets"])
        service_ticket = create_ticket(:ticket_type => "Service Request", :workspace_id => primary_workspace.display_id, :requester_id => @agent.id)
        post(:create, construct_params(ticket_problem_params(primary_workspace, service_ticket)))
        assert_response(400)
        match_json([bad_request_error_pattern("ticket_id", "Only incident ticket and Alert can be associated with problem")]))
      ensure
        (stub_public_api

        service_ticket&.destroy)
      end
    end
    it("private problem create when already associated with ticket with workspace") do
      begin
        stub_private_api
        workspace_setup("problem", true, ["manage_tickets"])
        ticket = create_ticket(workspace_id: primary_workspace.display_id, requester_id: @agent.id)
        map_itil_records(ticket, @account.problems.first.id, :problem, :link)
        post(:create, construct_params(ticket_problem_params(primary_workspace, ticket)))
        assert_response(400)
        match_json([bad_request_error_pattern('ticket_id', 'Some other problem is associated with this ticket')])
      ensure
        stub_public_api
        ticket&.destroy
      end
    end
    it("private problem create with assets with workspace") do
      begin
        (stub_private_api
        workspace_setup("problem", true, ["view_ci"])
        config_item = config_item_create(:workspace_display_id => primary_workspace.display_id)
        post(:create, construct_params({ :type => "PROBLEM" }, problem_params.merge(:assets => ([{ :display_id => config_item.display_id }]))))
        assert_response(201)
        problem = @account.problems.find_by(:display_id => parse_response(@response.body)["problem"]["id"])
        expect(problem.config_items.include?(config_item)).to(eq(true)))
      ensure
        (stub_public_api

        problem&.destroy
        config_item&.destroy)
      end
    end
    it("private problem create with default fields with workspace") do
      begin
        (stub_private_api
        workspace_setup("problem")
        post(:create, construct_params({ :type => "PROBLEM" }, problem_params(:workspace_display_id => primary_workspace.display_id)))
        assert_response(201)
        expect(primary_workspace.display_id).to(eq(parse_response(@response.body)["problem"]["workspace_id"])))
      ensure
        (stub_public_api
        )
      end
    end
    it('private problem create with default fields with workspace') do
      begin
        stub_private_api
        workspace_setup('problem')
        params = analysis_field_params(primary_workspace)
        post(:create, construct_params({ type: 'PROBLEM' }, params))
        assert_response(201)
      ensure
        stub_public_api
      end
    end
    it('public problem create with analysis fields with workspace') do
      stub_public_api
      workspace_setup('problem')
      params = analysis_field_params(primary_workspace)
      post(:create, construct_params({ type: 'PROBLEM' }, params))
      analysis_fields_assert(params)
    end
  end
end
