
require(Rails.root.join("spec/support/itil/admin_helper.rb"))
require(Rails.root.join("spec/support/workspaces_helper.rb"))
require(Rails.root.join('components/itil/spec/helpers/itil/workspace_helper.rb'))
require(Rails.root.join('components/itil/spec/helpers/itil/workspace_form_fields_helper.rb'))
require_relative '../../spec_helper'

RSpec.describe Change::ChangesController, type: :controller, v2_controller: true do
  routes { Change::Engine.routes }
  include(Itil::ChangeHelper)
  include(JsonPattern)
  include(Itil::AdminHelper)
  include(AttachmentHelper)
  include(Ticket::TicketsTestHelper)
  include(WorkspacesHelper)
  include(Itil::WorkspaceHelper)
  include(Itil::WorkspaceFormFieldsHelper)
  include(Change::WorkspaceHelper)
  include(Change::WorkspaceCreateAssertHelper)
  include Itil::ModulesAssociationHelper

  before do
    setup
    Sidekiq::Worker.clear_all
  end
  after { nil }
  it("public change create with workspace") do
    begin
      stub_public_api
      workspace_setup("change")
      post(:create, construct_params({ :type => "CHANGE" }, change_params(:workspace_display_id => primary_workspace.display_id)))
      assert_response(201)
      expect(parse_response(@response.body)['change'].key?('workspace_id')).to(eq(true))
    end
  end
  it("private change create with invalid workspace id") do
    begin
      (stub_private_api
      workspace_setup("change", false)
      post(:create, construct_params({ :type => "CHANGE" }, change_params(:workspace_display_id => Faker::Number.number(digits: 21))))
      assert_response(403))
    ensure
      (stub_public_api)
    end
  end
  it("private change create with invalid workspace id type") do
    begin
      (stub_private_api
      workspace_setup("change", false)
      post(:create, construct_params({ :type => "CHANGE" }, change_params(:workspace_display_id => Faker::Lorem.word)))
      assert_response(403))
    ensure
      (stub_public_api)
    end
  end
  it("private change create without workspace id") do
    begin
      (stub_private_api
      workspace_setup("change", false)
      params = change_params.except(:workspace_id)
      post(:create, construct_params({ :type => "CHANGE" }, params))
      assert_response(201)
      expect(primary_workspace.display_id).to(eq(parse_response(@response.body)["change"]["workspace_id"])))
    ensure
      (stub_public_api)
    end
  end
  it("private change create in workspace user do not have permission") do
    begin
      (stub_private_api
      workspace_setup("change", false)
      new_workspace = create_workspace(:name => "IT Equivalent", :template_type => :it)
      post(:create, construct_params({ :type => "CHANGE" }, change_params(:workspace_display_id => new_workspace.display_id)))
      assert_response(403))
    ensure
      (stub_public_api)
    end
  end
  it("private change create change with attachments and workspace") do
    begin
      (stub_private_api
      workspace_setup("change")
      params = change_params
      attachment = build_attachment
      params[:attachments] = [attachment&.id]
      post(:create, construct_params({ :type => "CHANGE" }, params))
      attachment_assert(attachment))
    ensure
      (stub_public_api
      attachment&.destroy)
    end
  end
  it("private change create change with cloud attachments and workspace") do
    begin
      (stub_private_api
      workspace_setup("change")
      params = change_params
      cloud_hash = { :name => "test1.jpg", :attachment_url => "https://drive.google.com/file/d/test1.jpg", :provider => "google_drive" }
      params[:cloud_attachments] = [cloud_hash]
      post(:create, construct_params({ :type => "CHANGE" }, params))
      cloud_attachment_assert)
    ensure
      (stub_public_api)
    end
  end
  it("private change create and associate with ticket with workspace") do
    begin
      (stub_private_api
      workspace_setup("change", true, ["manage_tickets"])
      new_workspace = create_workspace(:name => "IT Equivalent", :template_type => :it)
      add_agent_to_workspace(@agent, :privilege_list => (["manage_tickets"]), :workspace_display_id => new_workspace.display_id)
      ticket = create_ticket(:workspace_id => new_workspace.display_id, :requester_id => @agent.id)
      post(:create, construct_params(ticket_change_params(primary_workspace, ticket)))
      result = parse_response(@response.body)
      change = @account.itil_changes.find_by(:display_id => result["change"]["id"])
      assert_for_create_change_and_associate_with_ticket(ticket, result, change))
    ensure
      (stub_public_api
      ticket&.destroy
      change&.destroy)
    end
  end
  it("private change create and associate with alert ticket with workspace") do
    begin
      (stub_private_api
      workspace_setup("change")
      new_workspace = create_workspace(:name => "IT Equivalent", :template_type => :it)
      add_agent_to_workspace(@agent, :privilege_list => (["manage_tickets"]), :workspace_display_id => new_workspace.display_id)
      ticket = create_ticket(:ticket_type => "Alert", :workspace_id => new_workspace.display_id, :requester_id => @agent.id)
      ticket.save!(:validate => false)
      post(:create, construct_params(ticket_change_params(primary_workspace, ticket)))
      result = parse_response(@response.body)
      change = @account.itil_changes.find_by(:display_id => result["change"]["id"])
      assert_for_create_change_and_associate_with_ticket(ticket, result, change))
    ensure
      (stub_public_api
      ticket&.destroy
      change&.destroy)
    end
  end
  it("private change create with service request with workspace") do
    begin
      (stub_private_api
      workspace_setup("change", true, ["manage_tickets"])
      service_ticket = create_ticket(:ticket_type => "Service Request", :workspace_id => primary_workspace.display_id, :requester_id => @agent.id)
      post(:create, construct_params(ticket_change_params(primary_workspace, service_ticket)))
      result = parse_response(@response.body)
      change = @account.itil_changes.find_by(:display_id => result["change"]["id"])
      assert_for_create_change_and_associate_with_ticket(service_ticket, result, change))
    ensure
      (stub_public_api
      service_ticket&.destroy)
    end
  end
  it("private change create when already associated with ticket with workspace") do
    begin
      stub_private_api
      workspace_setup("change", true, ["manage_tickets"])
      ticket = create_ticket(:workspace_id => primary_workspace.display_id, :requester_id => @agent.id)
      map_itil_records(ticket, @account.itil_changes.first.id, Itil::ApiItilConstants::LINK_TYPE_CHANGE.to_sym, :link)
      post(:create, construct_params(ticket_change_params(primary_workspace, ticket)))
      assert_response(400)
      match_json([bad_request_error_pattern('ticket_id', 'Some other Change initiated by the ticket is associated with this ticket')])
    ensure
      (stub_public_api
      ticket&.destroy)
    end
  end
  it("private change create with assets with workspace") do
    begin
      (stub_private_api
      workspace_setup("change", true, ["view_ci"])
      config_item = config_item_create(:workspace_display_id => primary_workspace.display_id)
      post(:create, construct_params({ :type => "CHANGE" }, change_params.merge(:assets => ([{ :display_id => config_item.display_id }]))))
      assert_response(201)
      change = @account.itil_changes.find_by(:display_id => parse_response(@response.body)["change"]["id"])
      expect(change.config_items.include?(config_item)).to(eq(true)))
    ensure
      (stub_public_api
      change&.destroy
      config_item&.destroy)
    end
  end
  it("private change create with default fields with workspace") do
    begin
      (stub_private_api
      workspace_setup("change")
      post(:create, construct_params({ :type => "CHANGE" }, change_params(:workspace_display_id => primary_workspace.display_id)))
      assert_response(201)
      expect(primary_workspace.display_id).to(eq(parse_response(@response.body)["change"]["workspace_id"])))
    ensure
      (stub_public_api)
    end
  end
  it("private change create with default planning fields with workspace") do
    begin
      (stub_private_api
      workspace_setup("change")
      params = default_planning_field_params(primary_workspace)
      post(:create, construct_params({ :type => "CHANGE" }, params))
      default_planning_fields_assert(params))
    ensure
      (stub_public_api)
    end
  end
end
