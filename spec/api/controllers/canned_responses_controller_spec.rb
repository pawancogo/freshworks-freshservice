require 'spec_helper'
require_relative("../../../spec/spec_helper")
RSpec.describe CannedResponsesController, type: :controller, v2_controller: true do
  include CannedResponsesHelper
  include UsersHelper
  include WorkspacesHelper
  include TicketHelper
  include ::Itil::ApprovalsMicroserviceHelper
  include ControllerTestHelper
  include ClientHelper

  before do
    setup
  end
  def wrap_cname(params)
    params
  end
  before_all do
    @account.reload
  end

  it 'should not show canned response' do
    test_role1 = create_role(privilege_list: [:manage_tickets])
    workspace1 = @account.workspaces.primary_workspace
    secondary_workspace = create_workspace
    account.clear_workspaces_from_cache
    ws_info = {
        workspace_info: [
          {workspace_id: workspace1.display_id, observer_of: [], member_of: [], roles:[{role_id: test_role1.id}]}
        ]
      }
    agent = add_test_esm_agent(@account, ws_info)
    log_in(agent)
    response = create_response(get_ca_params.merge!(workspace_id: secondary_workspace.display_id))
    get :show, params: controller_params(id: response.id)[:params]
    assert_response(403)
  end

  it 'should not show canned response if user does not have access to ticket' do
    role = create_role(privilege_list: [:view_tickets])
    workspace = Workspace.primary_workspace.make_current
    ws_info = {
      workspace_info: [
        { workspace_id: workspace.display_id, observer_of: [], member_of: [], roles:[{ role_id: role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['assigned_items'] }] }
      ]
    }
    agent = add_test_esm_agent(@account, ws_info)
    log_in(agent)
    ticket = create_ticket
    response = create_response(get_ca_params)

    allow_any_instance_of(User).to receive(:has_ticket_permission?).with(ticket).and_return(false)

    get :show, params: controller_params(id: response.id, ticket_id: ticket.display_id)[:params]

    assert_response(403)
  end

  it 'should throw 404 if ticket id is invalid' do
    role = create_role(privilege_list: [:view_tickets])
    workspace = Workspace.primary_workspace.make_current
    ws_info = {
      workspace_info: [
        { workspace_id: workspace.display_id, observer_of: [], member_of: [], roles:[{ role_id: role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['assigned_items'] }] }
      ]
    }
    agent = add_test_esm_agent(@account, ws_info)
    log_in(agent)
    response = create_response(get_ca_params)

    get :show, params: controller_params(id: response.id, ticket_id: 0)[:params]

    assert_response(404)
  end

  it 'should show canned response if user have access to ticket' do
    role = create_role(privilege_list: [:view_tickets])
    workspace = Workspace.primary_workspace.make_current
    ws_info = {
      workspace_info: [
        { workspace_id: workspace.display_id, observer_of: [], member_of: [], roles:[{ role_id: role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['assigned_items'] }] }
      ]
    }
    agent = add_test_esm_agent(@account, ws_info)
    log_in(agent)
    ticket = create_ticket(responder_id: agent.id)
    response = create_response(get_ca_params)
    get :show, params: controller_params(id: response.id, ticket_id: ticket.display_id)[:params]

    assert_response(200)
  end

  it "show canned response" do
    response = create_response(get_ca_params)
    get(:show, controller_params(:id => response.id))
    assert_response(200)
    result = parse_response(@response.body)
    expect((result["canned_response"]["title"] == response.title)).to be_truthy
  end

  it "show parsed canned response when passing ticket id" do
    message_with_placeholders = "Sample test canned response with placeholders - {{ticket.id}} {{ticket.subject}}"
    response = create_response(get_ca_params(:content_html => message_with_placeholders))
    ticket = @account.tickets.last
    get(:show, controller_params(:id => response.id, :ticket_id => ticket.display_id))
    assert_response(200)
    result = parse_response(@response.body)
    expect(result["canned_response"]["title"]).to(eq(response.title))
    assert_includes(result["canned_response"]["content_html"], ticket.human_display_id)
    assert_includes(result["canned_response"]["content_html"], ticket.subject)
  end
  it "show parsed canned response when associating it with new ticket creation" do
    message_with_placeholders = "Sample test canned response with placeholders - {{ticket.id}} {{ticket.subject}}"
    response = create_response(get_ca_params(:content_html => message_with_placeholders))
    get(:show, controller_params(:id => response.id, :new_ticket => true))
    assert_response(200)
    result = parse_response(@response.body)
    expected_content_html = "<div>Sample test canned response with placeholders -  </div>"
    expect(result["canned_response"]["title"]).to(eq(response.title))
    expect(result["canned_response"]["content_html"]).to(eq(expected_content_html))
  end
  it "show cr 404" do
    get(:show, controller_params(:id => 0))
    assert_response(404)
  end
  it "cr index" do
    get(:index, controller_params)
    assert_response(200)
  end
  it "show cr acl case" do
    response = create_response(get_ca_params)
    allow_any_instance_of(Admin::CannedResponses::Response).to(receive(:visible_to_me?).and_return(false))
    get(:show, controller_params(:id => response.id))
    assert_response(404)

  end
  it "search canned response with public endpoint" do
    stub_public_api
    get(:search, controller_params(:search_string => "Test"))
    assert_response(403)
  end
  it "search canned response" do
    stub_private_api
    cr = create_response(get_ca_params)
    title = cr.title
    get(:search, controller_params(:search_string => title, :version => "_"))
    assert_response(200)
    result = parse_response(response.body).deep_symbolize_keys
    expect(result[:canned_responses].size).to(eq(1))
    expect(result[:canned_responses].first[:title]).to(eq(title))
    expect(result[:canned_responses].first[:has_validation_errors]).to(eq(false))
    expect(result[:meta]).to(eq(:editable_ids => ([cr.id])))
  end
  it "search canned response esm" do
    begin
      (stub_private_api
      cr = create_response(get_ca_params)
      title = cr.title

      get(:search, controller_params(:search_string => title, :version => "_"))
      assert_response(200))
    ensure

    end
  end
  it "search canned response esm2" do
    begin
      (stub_private_api
      cr = create_response(get_ca_params)
      title = cr.title
      allow_any_instance_of(CannedResponsesController).to(receive(:accessible_from_es).and_return([cr]))

      get(:search, controller_params(:search_string => title, :version => "_"))

      assert_response(200))
    ensure

    end
  end
  it "canned response index esm" do
    begin
      (
      get(:index, controller_params)
      assert_response(200))
    ensure

    end
  end
  it "canned response with param index esm" do
    begin

      allow_any_instance_of(User).to(receive(:user_workspaces_exclude_global).and_return([]))
      get(:index, controller_params(:workspace_id => Workspace.primary_workspace.display_id))
      assert_response(400)

    ensure

    end
  end
  it "search cr with missing placeholders" do
    stub_private_api
    cr = create_response(get_ca_params)
    cr.content = "Test - {{helpdesk_name}"
    cr.update_columns(content: cr.content)
    get(:search, controller_params(:search_string => cr.title, :version => "_"))
    assert_response(200)
    result = parse_response(response.body).deep_symbolize_keys
    expect(result[:canned_responses].size).to(eq(1))
    expect(result[:canned_responses].first[:title]).to(eq(cr.title))
    expect(result[:canned_responses].first[:has_validation_errors]).to(eq(true))
    expect(result[:meta]).to(eq(:editable_ids => ([cr.id])))
  end
  it "search cr without manage canned response privilege" do
    stub_private_api
    cr = create_response(get_ca_params)
    role = create_role(:name => Faker::Name.name, :privilege_list => (["manage_tickets"]), :modules_scope => ({ :tickets_scope => 2 }))
    user = add_agent(@account, :name => Faker::Name.name, :active => 1, :role_ids => ([role.id]))
    @request.env["HTTP_AUTHORIZATION"] = ActionController::HttpAuthentication::Basic.encode_credentials(user.single_access_token, "X")
    get(:search, controller_params(:search_string => cr.title, :version => "_"))
    assert_response(200)
    result = parse_response(response.body).deep_symbolize_keys
    expect(result[:canned_responses].size).to(eq(1))
    expect(result[:canned_responses].first[:title]).to(eq(cr.title))
    expect(result[:canned_responses].first[:has_validation_errors]).to(eq(false))
    expect(result[:meta]).to(eq(editable_ids: ([cr.id])))
  end
  it "recently used canned response" do
    stub_private_api
    ids = [create_response(get_ca_params).id, create_response(get_ca_params).id]
    get(:index, controller_params(:recent_ids => ids.join(","), :version => "_"))
    assert_response(200)
    result = parse_response(response.body).deep_symbolize_keys
    expect(result[:canned_responses].size).to(eq(ids.size))
    expect((ids - result[:canned_responses].map { |cr| cr[:id] })).to(be_empty)
  end

  it 'show parsed canned response when passing approval placeholders when approval is present', testID: '61734180' do
    message_with_placeholders = 'Sample test canned response with placeholders -  {{approval.portal_url}} {{ticket.subject}}'
    response = create_response(get_ca_params(content_html: message_with_placeholders))
    ticket = @account.tickets.last
    approval = ::Approval::Record::Base.call(response: scoped_approvals_microservice_base_response(options: { approvable_id: ticket.id, member_id: ticket.requester_id}))
    allow_any_instance_of(Helpdesk::Ticket).to receive(:get_final_approval).and_return(approval)
    get :show, params: controller_params({id: response.id, ticket_id: ticket.display_id})[:params]
    assert_response(200)
    result = parse_response(@response.body)
    expect(result['canned_response']['title']).to(eq(response.title))
    html = result['canned_response']['content_html']
    expect(html).not_to include('{{approval.portal_url}}')
    expect(html).to match(%r{https?://}i)
    assert_includes(result['canned_response']['content_html'], ticket.subject)
  end

  it 'show parsed canned response when passing approval placeholders when approval is absent' do
    message_with_placeholders = 'Sample test canned response with placeholders -  {{approval.portal_url}} {{ticket.subject}}'
    response = create_response(get_ca_params(content_html: message_with_placeholders))
    ticket = @account.tickets.last
    get :show, params: controller_params(id: response.id, ticket_id: ticket.display_id)[:params]
    assert_response(200)
    result = parse_response(@response.body)
    expect(result['canned_response']['title']).to(eq(response.title))
    assert_includes(result['canned_response']['content_html'], ticket.subject)
  end

  it 'show parsed canned response when passing approval placeholders for new ticket creation', testID: '61734180' do
    message_with_placeholders = 'Sample test canned response with placeholders -  {{approval.portal_url}} {{ticket.subject}}'
    response = create_response(get_ca_params(content_html: message_with_placeholders))
    get :show, params: controller_params(id: response.id, new_ticket: true)[:params]
    assert_response(200)
    result = parse_response(@response.body)
    expect(result['canned_response']['title']).to(eq(response.title))
  end

  it 'search API with workspace_id query param should return the respective canned response' do
    allow(Workspace).to receive(:multi_workspace_mode?).and_return(true)
    stub_private_api
    cr = create_response(get_ca_params)
    title = cr.title
    get :search, params: controller_params(search_string: title, version: '_', workspace_id: Workspace.primary_workspace_display_id)[:params]
    assert_response(200)
    result = parse_response(response.body).deep_symbolize_keys
    expect(result[:canned_responses].size).to(eq(1))
    expect(result[:canned_responses].first[:title]).to(eq(title))
    expect(result[:canned_responses].first[:has_validation_errors]).to(eq(false))
    expect(result[:meta]).to(eq(editable_ids: ([cr.id])))
  end

  it 'index API with workspace_id filters responses to that workspace' do
    allow(Workspace).to receive(:multi_workspace_mode?).and_return(true)
    stub_private_api
    workspace1 = @account.workspaces.primary_workspace
    workspace2 = create_workspace
    @account.clear_workspaces_from_cache

    params1 = get_ca_params
    params1[:workspace_id] = workspace1.display_id
    cr1 = create_response(params1)
    params2 = get_ca_params
    params2[:workspace_id] = workspace2.display_id
    cr2 = create_response(params2)

    get :index, params: controller_params(workspace_id: workspace1.display_id)[:params]
    assert_response(200)
    result = parse_response(response.body).deep_symbolize_keys
    ids = result[:canned_responses].map { |cr| cr[:id] }
    expect(ids).to(include(cr1.id))
    expect(ids).not_to(include(cr2.id))
  end

  describe 'MSP Client ACL Access Control', account_mode: :msp do

    before(:each) do
      @account.enable_msp_client_acl!
      stub_private_api
    end

    after(:each) do
      @account.clear_msp_client_acl!
    end

    let(:client1) { create_client(account) }
    let(:client3) { create_client(account) }
    let(:agent_data_role1) { create_role({ role_type: Role::ROLE_TYPES[:data], privilege_list: %w[manage_tickets] }) }
    let!(:agent_with_access) { add_agent(@account, {privilege_list: %w[manage_tickets], role: agent_data_role1.id, user_roles_attributes: [ { role_id: agent_data_role1.id, workspace_id: client1.display_id } ] }) }
    let(:ticket) { create_ticket({ workspace_id: client1.display_id, responder_id: agent_with_access.id }) }
    let(:client1_folder) { create_cr_folder({ workspace_id: client1.display_id }) }
    let(:client3_folder) { create_cr_folder({ workspace_id: client3.display_id }) }
    let(:blank_ws_folder) { create_cr_folder({ workspace_id: nil }) }
    let(:global_folder) { create_cr_folder({ workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }) }
    let!(:accessible_response) { create_response({ title: Faker::Name.name, content_html: Faker::Lorem.sentence, visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents], folder_id: client1_folder.id, workspace_id: client1.display_id }) }
    let!(:inaccessible_response) { create_response({ title: Faker::Name.name, content_html: Faker::Lorem.sentence, visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents], folder_id: client3_folder.id, workspace_id: client3.display_id }) }
    let!(:global_response) { create_response({ title: Faker::Name.name, content_html: Faker::Lorem.sentence, visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents], folder_id: global_folder.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }) }
    let!(:accessible_test_response) { create_response({ title: global_response.title, content_html: Faker::Lorem.sentence, visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents], folder_id: client1_folder.id, workspace_id: client1.display_id }) }
    let(:response_with_unloaded_folder) { create_response({ title: Faker::Name.name, content_html: Faker::Lorem.sentence, visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents], folder_id: client1_folder.id, workspace_id: client1.display_id }) }

    context 'Ticket side panel filtering' do
      before(:each) do
        login_as(agent_with_access)
        # Stub accessible_from_es to return nil so we use accessible_elements
        allow_any_instance_of(CannedResponsesController).to receive(:accessible_from_es).and_return(nil)
      end

      it 'does not show canned responses from inaccessible workspaces when searching from ticket' do
        get :search, params: controller_params(
          search_string: accessible_response.title,
          workspace_id: ticket.workspace_id
        )[:params]

        expect(response).to have_http_status(:ok)
        response_titles = parsed_response['canned_responses'].map { |r| r['title'] }
        expect(response_titles).to include(accessible_response.title)
        expect(response_titles).not_to include(inaccessible_response.title)
      end

      it 'includes global workspace responses when searching' do
        # Search for the common term to get both global and accessible responses
        get :search, params: controller_params(
          search_string: global_response.title,
          workspace_id: ticket.workspace_id
        )[:params]

        expect(response).to have_http_status(:ok)
        response_titles = parsed_response['canned_responses'].map { |r| r['title'] }

        # Verify both global workspace response and accessible response are included
        expect(response_titles).to include(global_response.title)
        expect(response_titles).to include(accessible_test_response.title)
        expect(response_titles).not_to include(inaccessible_response.title)
      end

      it 'filters responses correctly when searching without workspace_id parameter' do
        get :search, params: controller_params(
          search_string: accessible_response.title
        )[:params]

        expect(response).to have_http_status(:ok)
        response_titles = parsed_response['canned_responses'].map { |r| r['title'] }

        expect(response_titles).to include(accessible_response.title)
        expect(response_titles).not_to include(inaccessible_response.title)
      end

      it 'filters responses correctly when searching with partial title match' do
        # Search with partial title (first word) instead of full title
        get :search, params: controller_params(
          search_string: accessible_response.title.split.first,
          workspace_id: ticket.workspace_id
        )[:params]

        expect(response).to have_http_status(:ok)
        response_titles = parsed_response['canned_responses'].map { |r| r['title'] }

        expect(response_titles).to include(accessible_response.title)
        expect(response_titles).not_to include(inaccessible_response.title)
      end

      it 'loads folder association when not already loaded during search filtering' do
        # Ensure folder association is not loaded
        response_with_unloaded_folder.association(:folder).reset

        # Stub accessible_elements to return our response
        allow_any_instance_of(CannedResponsesController).to receive(:accessible_elements).and_return([response_with_unloaded_folder])
        get :search, params: controller_params(
          search_string: Faker::Name.name,
          workspace_id: ticket.workspace_id
        )[:params]

        expect(response).to have_http_status(:ok)
        # Verify folder association was loaded
        expect(response_with_unloaded_folder.association(:folder).loaded?).to be_truthy
      end
    end

    context 'Global workspace canned response access' do
      before(:each) do
        login_as(agent_with_access)
      end

      it 'allows agent to show global canned response with ticket_id' do
        get :show, params: controller_params(id: global_response.id, ticket_id: ticket.display_id)[:params]
        expect(response).to have_http_status(:ok)
        expect(parsed_response['canned_response']['id']).to eq(global_response.id)
      end

      it 'allows agent to show global canned response without ticket_id' do
        get :show, params: controller_params(id: global_response.id)[:params]
        expect(response).to have_http_status(:ok)
        expect(parsed_response['canned_response']['id']).to eq(global_response.id)
      end

      it 'returns 404 when canned response does not exist' do
        get :show, params: controller_params(id: 0)[:params]
        expect(response).to have_http_status(:not_found)
      end
    end
  end
end
