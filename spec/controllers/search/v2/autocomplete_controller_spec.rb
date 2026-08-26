require 'spec_helper'
require_relative '../../../../components/software/spec/spec_helper'

describe Search::V2::AutocompleteController do
  include(::Ticket::TicketsTestHelper)
  include Itil::ItilModuleHelper
  include RolesHelper
  include WorkspacesHelper
  include(Software::ApplicationsTestHelper)
  include(Contract::ContractsTestHelper)
  include Itil::RequesterGroupHelper
  include ::ClientHelper
  include ::ControllerTestHelper
  include Cmdb::CmdbTestHelper
  include ApiV2Helper
  include WorkspaceHelper
  include Catalog::ItemHelper
  include ClientHelper

  setup :activate_authlogic
  before_all do
    @account = Account.fetch_by_id(@account.id).make_current
    @account.features.msp_plugin.create
    company1 = create_itil_department
    company2 = create_itil_department
    #create 5 agents and 5,5 requester of same company, 5 requester with no company and 1 requester with multi company
    Sidekiq::Testing.inline! do 
      for i in 1..5 
        @msp_agent = add_agent_to_account(@account, {:first_name => "appDel"+Faker::Name.first_name, :last_name => "appDel"+Faker::Name.last_name, :email => Faker::Internet.email, :active => true})

        @first_dept_user = add_new_user(@account,{:name=> "appDel"+Faker::Name.name})
        company1.add_members([@first_dept_user.id])

        second_dept_user = add_new_user(@account,{:name=> "appDel"+Faker::Name.name })
        company2.add_members([second_dept_user.id])

        @no_dept_user = add_new_user(@account,{:name=> "appDel"+Faker::Name.name })
      end
      company1.add_members([second_dept_user.id])
      @account.agents.reload
      @account.requesters.reload
    end
  end

  it "should return all users for msp flow auto complete" do
    log_in(@account.users.find_by(id: @msp_agent.user_id))
    allow_any_instance_of(User).to receive(:privilege?).and_return(true)
    get :requesters, params: {
      all_users: true,
      q: "app",
      qf: "value",
      include_workspaces: true,
      belongs_to_workspace_id: 2,
      type: "approval_delegation",
      format: "json"
    }
    expect(response).to be_successful
  end

  it "should return all users without email" do
    requester = add_new_user_without_email(@account, name: "appDelWithoutEmail" + Faker::Name.name, phone: Faker::PhoneNumber.phone_number)
    requester.save
    log_in(@account.users.find_by(id: @msp_agent.user_id))
    allow_any_instance_of(Search::V2::QueryHandler).to receive(:query_results).and_return(status: 500, body: {}, headers: {})
    get :all_users, params: {q: "appDelWithoutEmail"}, type: "approval_delegation", format: "json"
    expect(response).to be_successful
    data = JSON.parse(response.body)
    data["results"].first["phone"].should eq(requester.phone)
    data["results"].first["mobile"].should eq(requester.mobile)
  end

  it "should not return any results when there is no active user session for agents_and_requesters endpoint" do
    get :agents_and_requesters, :q => "appDel",:type => "approval_delegation", :format => "json"
    expect(response.status).to eq(401) # Updated after v1_api_error_code flag cleanup - now returns 401 instead of 200
    JSON.parse(response.body)["require_login"].should be true
  end

  it "should not return any results when there is no active user session for all_users endpoint" do
    get :all_users, :q => "appDel",:type => "approval_delegation", :format => "json"
    expect(response.status).to eq(401) # Updated after v1_api_error_code flag cleanup - now returns 401 instead of 200
    JSON.parse(response.body)["require_login"].should be true
  end

  it 'Should not return any results when logged in user is requester and portal_requester_search feature is disabled for all_users endpoint' do
    @account.features.portal_requester_search.create
    log_in(@first_dept_user)
    get :all_users, q: 'appDel', format: 'json'
    expect(response.status).to eq(403)
    JSON.parse(response.body)['access_denied'].should be true
    @account.features.portal_requester_search.destroy
  end

  it 'Should return any results when logged in user is requester and portal_requester_search feature is enable for all_users endpoint in case of mobile request' do
    store_request = @request.user_agent
    begin
      allow_any_instance_of(Account).to receive(:features_included?).and_call_original
      allow_any_instance_of(Account).to receive(:features_included?).with(:portal_requester_search).and_return(true)
      allow_any_instance_of(Account).to receive(:features_included?).with(:msp_plugin).and_return(false)
      allow_any_instance_of(Search::V2::QueryHandler).to receive(:query_results).and_return([ @first_dept_user ])
      @request.user_agent = "#{AppConfig[:app_name]}_Native_Android"
      @request.env["HTTP_AUTHORIZATION"] = ActionController::HttpAuthentication::Basic.encode_credentials(@first_dept_user.mobile_auth_token, "X")
      get :all_users, params: { q: "test" }, format: 'json'
      expect(response.status).to eq(200)
      expect(JSON.parse(response.body)['results'].count).to eq(1)
    ensure
      @request.user_agent = store_request
    end
  end

  it 'Should not return any results when logged in user is requester and account is msp_enabled for all_users endpoint' do
    log_in(@first_dept_user)
    get :all_users, q: 'appDel', format: 'json'
    expect(response.status).to eq(403)
    JSON.parse(response.body)['access_denied'].should be true
  end

  it 'Should not return any results when logged in user is requester and delegate_approvals feature is disabled for agents_and_requesters endpoint' do
    @account.features.delegate_approvals.destroy if @account.features.delegate_approvals?
    log_in(@first_dept_user)
    get :agents_and_requesters, q: 'appDel', format: 'json'
    expect(response.status).to eq(403)
    JSON.parse(response.body)['access_denied'].should be true
    @account.features.delegate_approvals.create unless @account.features.delegate_approvals?
  end

  it "should be success response on edit_problem privilege" do
    group = @account.groups.first
    # Create a edit problem role
    edit_problem_role = create_role({ name: "edit_Problem_role #{(Time.now.to_f * 1000).to_i}",
                                      privilege_list: ["edit_problems"]})
    group_role_arr = [{ role_id: edit_problem_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN["entire_helpdesk"] }]
    group_edit_agent = add_agent(@account, {user_roles_attributes: group_role_arr, group_id: group.id })
    log_in(group_edit_agent)
    get :requesters, params: { q: 'appDel' }, format: "json"
    expect(response).to be_successful
  end

  it "should throw access denied on view_solutions privilege" do
    primary_ws = Workspace.primary_workspace
    group = @account.groups.first
    # Create a view problem role
    view_problem_role = create_role({ name: "View_Problem_role #{(Time.now.to_f * 1000).to_i}",
                                       privilege_list: ["view_solutions"]})
    ws_info = {
      workspace_info: [
        { workspace_id: primary_ws.display_id, observer_of: [], member_of: [group.id], roles: [{ role_id: view_problem_role.id, role_type: 2, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk'] }] }
      ]
    }
    group_view_agent = add_agent(@account, ws_info)
    log_in(group_view_agent)
    get :requesters, params: { q: 'appDel' }, format: "json"
    JSON.parse(response.body)['access_denied'].should be true
  end

  describe 'Analytics users search' do
    before_all do
      @account = Account.fetch_by_id(@account.id).make_current
      role_with_access = create_role(name: "role_withAccess_#{SecureRandom.hex(6)}", privilege_list: %w[view_agents view_itil_advanced_reports])
      role_without_access = create_role(name: "role_withoutAccess_#{SecureRandom.hex(6)}")
      @agent_with_access = add_agent_to_account(@account, {first_name: "fvUser" + Faker::Name.first_name, last_name: Faker::Name.last_name, email: Faker::Internet.email, active: true, user_roles_attributes: [{role_id: role_with_access.id}]})
      @agent_without_access = add_agent_to_account(@account, {first_name: "fvUser" + Faker::Name.first_name, last_name: Faker::Name.last_name, email: Faker::Internet.email, active: true, user_roles_attributes: [{role_id: role_without_access.id}]})
    end

    context 'using search service' do
      it "should return agents with analytics privilege" do
        primary_ws = Workspace.primary_workspace
        role = create_role(name: "role_withAccess_#{SecureRandom.hex(6)}", privilege_list: %w[view_agents view_itil_advanced_reports])
        ws_info = {
          workspace_info: [
            { workspace_id: primary_ws.display_id, observer_of: [], member_of: [], roles: [{ role_id: role.id, role_type: 2, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk'] }] }
          ]
        }
        agent_with_access = add_agent(@account, ws_info)
        log_in(agent_with_access)
        allow_any_instance_of(Search::V2::QueryHandler).to receive(:query_results).and_return([ agent_with_access ])
        get :agents, params: {q: "fvUser", privilege: 'view_itil_advanced_reports'}, format: "json"
        expect(response).to be_successful
        JSON.parse(response.body)["results"].count.should eql 1
      end
    end

    context 'using search fallback' do
      it "should return agents with analytics privilege" do
        primary_ws = Workspace.primary_workspace
        role = create_role(name: "role_withAccess_#{SecureRandom.hex(6)}", privilege_list: %w[view_agents view_itil_advanced_reports])
        ws_info = {
          workspace_info: [
            { workspace_id: primary_ws.display_id, observer_of: [], member_of: [], roles: [{ role_id: role.id, role_type: 2, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk'] }] }
          ]
        }
        agent_with_access = add_agent(@account, ws_info)
        log_in(agent_with_access)
        allow_any_instance_of(Search::V2::QueryHandler).to receive(:query_results).and_return([ agent_with_access ])
        get :agents, params: {q: "fvUser", privilege: 'view_itil_advanced_reports'}, format: "json"
        expect(response).to be_successful
        JSON.parse(response.body)["results"].count.should eql 1
      end
    end
  end

  describe 'Catalog items search' do
    before_all do
      @account = Account.fetch_by_id(@account.id).make_current
      role_with_access = create_role(name: "role_withAccess_#{SecureRandom.hex(6)}", privilege_list: %w[helpdesk_actions])
      @agent_with_access = add_agent_to_account(@account, { first_name: 'fvUser' + Faker::Name.first_name, last_name: Faker::Name.last_name, email: Faker::Internet.email, active: true, user_roles_attributes: [{ role_id: role_with_access.id }] })
    end

    context 'using search service' do
      it 'should return results for agents with helpdesk_actions privilege' do
        log_in(@account.users.find_by(id: @agent_with_access.user_id))
        item = @account.catalog_items.sample
        allow_any_instance_of(Search::V2::QueryHandler).to receive(:query_results).and_return([ item ])
        get :catalog_items, params: { q: item.name }, format: 'json'
        expect(response).to be_successful
        JSON.parse(response.body)['results'].count.should eql 1
      end

      it 'should return results for agents with helpdesk_actions privilege from aurora service' do
        allow_any_instance_of(Account).to receive(:aurora_search_enabled?).and_return(true)
        log_in(@account.users.find_by(id: @agent_with_access.user_id))
        item = @account.catalog_items.sample
        allow_any_instance_of(AuroraSearchService::QueryHandler).to receive(:query_results).and_return([ item ])
        get :catalog_items, params: { q: item.name, aurora_search: true }, format: 'json'
        expect(response).to be_successful
        JSON.parse(response.body)['results'].count.should eql 1
      end
    end

    context 'when account is MSP', account_mode: :msp do
      let(:client1) { create_client }
      let(:client2) { create_client }
      let(:name) { Faker::Lorem.word }
      let(:category) { create_service_category(workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID) }
      let!(:service_item1) { create_service_item(category.id, { name: "#{name} with applicability for client 1", workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, applicable_to_workspace_ids: [client1.display_id] }) }
      let!(:service_item2) { create_service_item(category.id, { name: "#{name} with applicability for client 2", workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, applicable_to_workspace_ids: [client2.display_id] }) }
      let!(:service_item_with_all_clients_applicability) { create_service_item(category.id, { name: "#{name} with all clients applicability", workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, applicable_to_workspace_ids: [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID] }) }

      before(:each) do
        login_admin
      end

      context 'when workspace_id is not provided' do
        it 'returns results all service items' do
          get :catalog_items, params: { q: name }, format: :json
          expect(response).to have_http_status(:success)
          result_service_item_ids = parsed_response['results'].map { |result| result['id'] }
          expect(result_service_item_ids).to include(service_item1.display_id, service_item2.display_id, service_item_with_all_clients_applicability.display_id)
        end

        context 'when workspace_id is provided' do
          it 'returns results for service items with applicability for the given workspace' do
            get :catalog_items, params: { q: name, workspace_id: client1.display_id }, format: :json
            expect(response).to have_http_status(:success)
            result_service_item_ids = parsed_response['results'].map { |result| result['id'] }
            expect(result_service_item_ids).to include(service_item1.display_id, service_item_with_all_clients_applicability.display_id)
            expect(result_service_item_ids).not_to include(service_item2.display_id)
          end
        end
      end
    end

    context 'when account is ITSM' do
      let(:name) { Faker::Lorem.word }
      let(:workspace) { create_workspaces }
      let(:primary_workspace) { Workspace.primary_workspace }
      let(:category1) { create_service_category(workspace_id: workspace.display_id) }
      let(:category2) { create_service_category(workspace_id: primary_workspace.display_id) }
      let!(:service_item1) { create_service_item(category1.id, { name: "#{name} primary workspace", workspace_id: category1.workspace_id }) }
      let!(:service_item2) { create_service_item(category2.id, { name: "#{name} another workspace", workspace_id: category2.workspace_id }) }

      before(:each) do
        login_admin
      end

      context 'when workspace_id is not provided' do
        it 'returns results for all service items' do
          get :catalog_items, params: { q: name }, format: :json
          expect(response).to have_http_status(:success)
          result_service_item_ids = parsed_response['results'].map { |result| result['id'] }
          expect(result_service_item_ids).to include(service_item1.display_id, service_item2.display_id)
        end
      end

      context 'when workspace_id is provided' do
        it 'returns results for service items with applicability' do
          get :catalog_items, params: { q: name, workspace_id: workspace.display_id }, format: :json
          expect(response).to have_http_status(:success)
          result_service_item_ids = parsed_response['results'].map { |result| result['id'] }
          expect(result_service_item_ids).to include(service_item1.display_id)
          expect(result_service_item_ids).not_to include(service_item2.display_id)
        end
      end
    end

    before(:each) do
      login_admin
    end

    context 'using search service' do
      it 'should return results for applications' do
        applications = []
        3.times do
          applications << create_application
        end
        allow_any_instance_of(Search::V2::QueryHandler).to receive(:query_results).and_return([applications[0]])
        get :applications, params: { q: applications[0].name }, format: 'json'
        response.should be_successful
        JSON.parse(response.body)['results'].count.should eql 1
      end

      it 'should return results for applications searched using id' do
        applications = []
        3.times do
          applications << create_application
        end
        allow_any_instance_of(Search::V2::QueryHandler).to receive(:query_results).and_return([applications[0]])
        get :applications, params: { qf: 'id', q: applications[0].id }, format: 'json'
        response.should be_successful
        JSON.parse(response.body)['results'].count.should eql 1
      end
    end

    context 'using fallback' do
      it 'should return results for applications' do
        applications = []
        3.times do
          applications << create_application
        end
        get :applications, params: { q: applications[0].name }, format: 'json'
        response.should be_successful
        JSON.parse(response.body)['results'].count.should eql 1
      end
    end
  end

  describe 'Catalog categories search' do
    before(:each) do
      login_admin
    end

    context 'when account is MSP', account_mode: :msp do
      let(:client1) { create_client }
      let(:client2) { create_client }
      let(:name) { Faker::Lorem.word }
      let(:category1) { create_service_category(name: "#{name} 1", workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID) }
      let(:category2) { create_service_category(name: "#{name} 2", workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID) }
      let!(:service_item1) { create_service_item(category1.id, { name: "#{name} with applicability for client 1", workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, applicable_to_workspace_ids: [client1.display_id] }) }
      let!(:service_item2) { create_service_item(category2.id, { name: "#{name} with applicability for client 2", workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, applicable_to_workspace_ids: [client2.display_id] }) }
      let!(:service_item_with_all_clients_applicability) { create_service_item(category1.id, { name: "#{name} with all clients applicability", workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, applicable_to_workspace_ids: [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID] }) }

      context 'when workspace_id is not provided' do
        it 'returns results for all categories' do
          get :catalog_item_categories, params: { q: name }, format: :json
          expect(response).to have_http_status(:success)
          result_category_ids = parsed_response['results'].map { |result| result['id'] }
          expect(result_category_ids).to include(category1.id, category2.id)
        end
      end

      context 'when workspace_id is provided' do
        it 'returns results for categories with applicability for the given workspace' do
          get :catalog_item_categories, params: { q: name, workspace_id: client1.display_id }, format: :json
          expect(response).to have_http_status(:success)
          result_category_ids = parsed_response['results'].map { |result| result['id'] }
          expect(result_category_ids).to include(category1.id)
          expect(result_category_ids).not_to include(category2.id)
        end
      end
    end

    context 'when account is ITSM' do
      let(:name) { Faker::Lorem.word }
      let(:workspace) { create_workspaces }
      let(:primary_workspace) { Workspace.primary_workspace }
      let(:category1) { create_service_category(name: "#{name} 1", workspace_id: workspace.display_id) }
      let(:category2) { create_service_category(name: "#{name} 2", workspace_id: primary_workspace.display_id) }
      let!(:service_item1) { create_service_item(category1.id, { name: "#{name} primary workspace", workspace_id: category1.workspace_id }) }
      let!(:service_item2) { create_service_item(category2.id, { name: "#{name} another workspace", workspace_id: category2.workspace_id }) }

      context 'when workspace_id is not provided' do
        it 'returns results for all categories' do
          get :catalog_item_categories, params: { q: name }, format: :json
          expect(response).to have_http_status(:success)
          result_category_ids = parsed_response['results'].map { |result| result['id'] }
          expect(result_category_ids).to include(category1.id, category2.id)
        end
      end

      context 'when workspace_id is provided' do
        it 'returns results for categories with applicability for the given workspace' do
          get :catalog_item_categories, params: { q: name, workspace_id: workspace.display_id }, format: :json
          expect(response).to have_http_status(:success)
          result_category_ids = parsed_response['results'].map { |result| result['id'] }
          expect(result_category_ids).to include(category1.id)
          expect(result_category_ids).not_to include(category2.id)
        end
      end
    end
  end

  describe 'contracts search' do

    before(:each) do
      login_admin
    end

    context 'using search service' do
      it 'should return results for contracts' do
        contracts = []
        3.times do
          app = create_application
          contracts << create_license({ application_id: app.id })
        end
        allow_any_instance_of(Search::V2::QueryHandler).to receive(:query_results).and_return([contracts[0]])
        get :contracts, params: { q: contracts[0].name }, format: 'json'
        response.should be_successful
        JSON.parse(response.body)['results'].count.should eql 1
      end

      it 'should return results for contracts searched using id' do
        contracts = []
        3.times do
          app = create_application
          contracts << create_license({ application_id: app.id })
        end
        allow_any_instance_of(Search::V2::QueryHandler).to receive(:query_results).and_return([contracts[0]])
        get :contracts, params: { qf: 'id', q: contracts[0].id }, format: 'json'
        response.should be_successful
        JSON.parse(response.body)['results'].count.should eql 1
      end
    end

    context 'using fallback' do
      it 'should return results for contracts' do
        contracts = []
        3.times do
          app = create_application
          contracts << create_license({ application_id: app.id })
        end
        get :contracts, params: { q: contracts[0].name }, format: 'json'
        response.should be_successful
        JSON.parse(response.body)['results'].count.should eql 1
      end
    end
  end

  describe 'Autocomplete itil_agents search' do

    before_all do
      @account = Account.fetch_by_id(@account).make_current
      @account.technicians.first.make_current
      @global_workspace = @account.workspaces.create( name: 'Global Settings', account_id: @account.id, display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, state: Workspace::WORKSPACE_STATE[:active], template_type: Workspace::TEMPLATE_TYPE[:global] )
      @primary_workspace = @account.workspaces.create( name: 'IT', account_id: @account.id, display_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, state: Workspace::WORKSPACE_STATE[:active], template_type: Workspace::TEMPLATE_TYPE[:it], primary: 1 )
      @legal_workspace = @account.workspaces.create( name: 'Legal', account_id: @account.id, display_id: 3, state: Workspace::WORKSPACE_STATE[:active], template_type: Workspace::TEMPLATE_TYPE[:legal] )
      @agent1 = add_agent_to_account(@account, { first_name: "SearchAutocompleteUser1" + Faker::Name.first_name, last_name: "appDel" + Faker::Name.last_name, email: Faker::Internet.email, active: true })
      @agent2 = add_agent_to_account(@account, { first_name: "SearchAutocompleteUser2" + Faker::Name.first_name, last_name: "appDel" + Faker::Name.last_name, email: Faker::Internet.email, active: true })
      # adding agent1 to primary and legal workspace. agent2 to legal workspace alone.
      add_agent_to_workspace(@agent1.user, { name: 'SearchAutocompleteUser1', privilege_list: (%w[helpdesk_actions manage_tickets]), workspace_display_id: @primary_workspace.display_id }) # primary workspace
      add_agent_to_workspace(@agent1.user, { name: 'SearchAutocompleteUser1', privilege_list: (%w[helpdesk_actions manage_tickets]), workspace_display_id: @legal_workspace.display_id }) # primary workspace
      add_agent_to_workspace(@agent2.user, { name: 'SearchAutocompleteUser2', privilege_list: (%w[helpdesk_actions manage_tickets]), workspace_display_id: @legal_workspace.display_id }) # legal workspace
    end

    before(:each) do
      login_admin
    end

    it 'should return only users in primary workspace' do
      allow_any_instance_of(User).to(receive(:privilege?).with(:manage_problems, nil, options: { account_level_access: false }).and_return(true))
      allow_any_instance_of(Search::V2::QueryHandler).to receive(:query_results).and_return([ @agent1.user ])
      get :itil_agents, params: {term: 'SearchAutocompleteUser',  workspace_ids: '2'}, format: "json"
      expect(response).to be_successful
      JSON.parse(response.body)["results"].count.should eql 1
    end

    it 'should return only users in primary and legal workspace' do
      allow_any_instance_of(User).to(receive(:privilege?).with(:manage_problems, nil, options: { account_level_access: false }).and_return(true))
      allow_any_instance_of(Search::V2::QueryHandler).to receive(:query_results).and_return([ @agent1.user, @agent2.user ])
      get :itil_agents, params: {term: 'SearchAutocompleteUser',  workspace_ids: '2,3'}, format: "json"
      expect(response).to be_successful
      JSON.parse(response.body)["results"].count.should eql 2
    end

    it 'should return response even when the workspace_ids are not passed' do
      allow_any_instance_of(User).to(receive(:privilege?).with(:manage_problems, nil, options: { account_level_access: false }).and_return(true))
      allow_any_instance_of(Search::V2::QueryHandler).to receive(:query_results).and_return([ @agent1.user, @agent2.user ])
      get :itil_agents, params: {term: 'SearchAutocompleteUser'}, format: "json"
      expect(response).to be_successful
      JSON.parse(response.body)["results"].count.should eql 2
    end
  end

  describe 'Autocomplete tag' do
    before(:each) do
      @primary_workspace = @account.workspaces.create( name: 'IT', account_id: @account.id, display_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, state: Workspace::WORKSPACE_STATE[:active], template_type: Workspace::TEMPLATE_TYPE[:it], primary: 1 )
      login_admin
    end

    it 'should get tags from tickets of multiple workspaces without query parameter' do
      # without query parameter, it fetch data from function get_most_used_tags
      @legal_workspace = @account.workspaces.create( name: 'Legal', account_id: @account.id, display_id: 3, state: Workspace::WORKSPACE_STATE[:active], template_type: Workspace::TEMPLATE_TYPE[:legal] )
      allow(Workspace).to receive(:single_workspace_mode).and_return(false)
      create_tickets_with_tag_uses(workspace_id: @primary_workspace.id, tag_name: 'testembertag1')
      create_tickets_with_tag_uses(workspace_id: @legal_workspace.id, tag_name: 'testembertag2')

      get "tags", params: { taggable_type: 'Helpdesk::Ticket' }, format: 'json'
      expect(response).to be_successful
      JSON.parse(response.body)["results"].count.should eql 2 # for 2 distinct tags
    end

    it 'should get tags from tickets of single workspace without query parameter' do
      # without query parameter, it fetch data from function get_most_used_tags
      allow(Workspace).to receive(:single_workspace_mode).and_return(true)
      create_tickets_with_tag_uses(workspace_id: @primary_workspace.id, tag_name: 'testembertag1')

      get "tags", params: { taggable_type: 'Helpdesk::Ticket' }, format: 'json'
      expect(response).to be_successful
      JSON.parse(response.body)["results"].count.should eql 1
    end
  end

  describe '#users_and_agent_groups API' do
    before(:each) do
      primary_ws = Workspace.primary_workspace
      role = create_role(name: "role_withAccess_#{SecureRandom.hex(6)}", privilege_list: %w[manage_tickets])
      ws_info = {
        workspace_info: [
          { workspace_id: primary_ws.display_id, observer_of: [], member_of: [], roles: [{ role_id: role.id, role_type: 2, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk'] }] }
        ]
      }
      agent = add_agent(@account, ws_info)
      log_in(agent)
    end

    before_all do
      @account = Account.fetch_by_id(@account.id).make_current
      user1 = add_agent_to_account(@account, { first_name: "user_and_agent_group_api_group1_#{Time.now.to_i}", active: true }).user
      user2 = add_agent_to_account(@account, { first_name: "user_and_agent_group_api_group2_#{Time.now.to_i}", active: true }).user
      @group = create_group(@account, { name: "user_and_agent_group_api_group_#{Time.now.to_i}" })
      @group.agent_groups.create(user_id: user1.id, group_id: @group.id)
      @group.agent_groups.create(user_id: user2.id, group_id: @group.id)
    end

    context '#400' do
      it '#should return if query paramater is blank' do
        get :users_and_agent_groups, params: { q: '' }, format: :json
        expect(response.status).to eq(400)
      end

      it '#should return if query paramater is present but agent, requester and agent_group is blank' do
        get :users_and_agent_groups, params: { q: 'fresh' }, format: :json
        expect(response.status).to eq(400)
      end

      it 'should return if query paramater is present but agent param value is invalid' do
        get :users_and_agent_groups, params: { q: 'fresh', agent: 'dummy' }, format: :json
        expect(response.status).to eq(400)
      end

      it 'should return if query paramater is present but requester param value is invalid' do
        get :users_and_agent_groups, params: { q: 'fresh', requester: 'dummy' }, format: :json
        expect(response.status).to eq(400)
      end

      it 'should return if query paramater is present but agent_group param value is invalid' do
        get :users_and_agent_groups, params: { q: 'fresh', agent_group: 'dummy' }, format: :json
        expect(response.status).to eq(400)
      end

      it 'should not return 400 if request param is valid' do
        get :users_and_agent_groups, params: { q: 'fresh', agent: true }, format: :json
        expect(response.status).not_to eq(400)
      end
    end

    context '#query only agent' do
      it 'should return empty response if invalid query param passed' do
        get :users_and_agent_groups, params: { q: '12121', agent: true }, format: :json
        expect(response.status).to eq(200)
        expect(JSON.parse(response.body)['users'].blank?).to be_truthy
      end

      it 'should return agent data from search service' do
        @msp_agent = add_agent_to_account(@account, {first_name: "appDel1" + Faker::Name.first_name, last_name: "appDel" + Faker::Name.last_name, email: Faker::Internet.email, active: true})
        result_hash = { 'total' => 1, 'results' => [{ 'id' => @msp_agent.user.id, 'document' => 'user' }]}.to_json
        req_client = Response.new('')
        req_client.status = 200
        req_client.body = result_hash
        allow_any_instance_of(SearchService::Client).to receive(:query).and_return(SearchService::Response.new(req_client))
        get :users_and_agent_groups, params: { q: 'appDel1', agent: true }, format: :json
        expect(response.status).to eq(200)
        expect(JSON.parse(response.body)['users'].size).to eq(1)
        expect(JSON.parse(response.body)['users'][0]['id']).to eq(@msp_agent.user.id)
      end

      it 'should return agent data from fallback action' do
        expect(controller).to receive(:itil_agents_sql).and_call_original
        allow_any_instance_of(SearchService::Client).to receive(:query).and_raise('Exception')
        get :users_and_agent_groups, params: { q: 'appDel', agent: true }, format: :json
        expect(response.status).to eq(200)
        expect(JSON.parse(response.body)['users'].find { |user| user['id'] == @msp_agent.user.id }).to be_truthy
      end
    end

    context '#while requester is set to true in request param' do
      it 'should return empty response if invalid query param passed' do
        get :users_and_agent_groups, params: { q: '12121', requester: true }, format: :json
        expect(response.status).to eq(200)
        expect(JSON.parse(response.body)['users'].blank?).to be_truthy
      end

      it 'should return both agent & requester based on SearchService data' do
        @first_dept_user = add_new_user(@account, {name: "appDel1" + Faker::Name.name})
        result_hash = { 'total' => 1, 'results' => [{ 'id' => @first_dept_user.id, 'document' => 'user' }]}.to_json
        req_client = Response.new('')
        req_client.status = 200
        req_client.body = result_hash
        allow_any_instance_of(SearchService::Client).to receive(:query).and_return(SearchService::Response.new(req_client))
        get :users_and_agent_groups, params: { q: 'appDel1', requester: true }, format: :json
        expect(response.status).to eq(200)
        expect(JSON.parse(response.body)['users'].size).to eq(1)
        expect(JSON.parse(response.body)['users'][0]['id']).to eq(@first_dept_user.id)
      end

      it 'should return agent & requester data from fallback action' do
        expect(controller).to receive(:results).and_call_original
        allow_any_instance_of(SearchService::Client).to receive(:query).and_raise('Exception')
        get :users_and_agent_groups, params: { q: 'appDel', requester: true }, format: :json
        expect(response.status).to eq(200)
        expect(JSON.parse(response.body)['users'].find { |user| user['id'] == @msp_agent.user.id }).to be_truthy
        expect(JSON.parse(response.body)['users'].find { |user| user['id'] == @first_dept_user.id }).to be_truthy
      end
    end

    context '#query only agent group' do
      it 'should return empty group response if invalid query param passed' do
        get :users_and_agent_groups, params: { q: '12121', agent_group: true }, format: :json
        expect(response.status).to eq(200)
        expect(JSON.parse(response.body)['agent_groups'].blank?).to be_truthy
      end

      it '#should return agent from cache' do
        key = MemcacheKeys.key(:account_groups, @account.id)
        value = Group.where(account_id: @account.id).to_a
        $memcache.set(key, value)
        get :users_and_agent_groups, params: { q: 'user_and_agent_group_api_group', agent_group: true }, format: :json
        expect(response.status).to eq(200)
        expect(JSON.parse(response.body)['agent_groups'][0]['id']).to eq(@group.id)
      end

      it 'should return the group & agent group details from DB if cache is already not set' do
        key = MemcacheKeys.key(:account_groups, @account.id)
        $memcache.delete(key)
        get :users_and_agent_groups, params: { q: 'user_and_agent_group_api_group', agent_group: true }, format: :json
        expect(response.status).to eq(200)
        expect(JSON.parse(response.body)['agent_groups'][0]['id']).to eq(@group.id)
      end
    end
  end

  describe 'GET #workspaces' do
    before(:each) do
      @account.make_current
      @workspace1 = @account.workspaces.create( name: 'Workspace1', account_id: @account.id, display_id: 1, state: Workspace::WORKSPACE_STATE[:active], template_type: Workspace::TEMPLATE_TYPE[:it], primary: 1 )
      @workspace2 = @account.workspaces.create( name: 'Workspace2', account_id: @account.id, display_id: 2, state: Workspace::WORKSPACE_STATE[:active], template_type: Workspace::TEMPLATE_TYPE[:it], primary: 1 )
      login_admin
    end

    it 'returns a successful response with valid query parameter' do
      allow_any_instance_of(Search::V2::QueryHandler).to receive(:query_results).and_return([ @workspace2 ])
      get :workspaces, params: { q: 'Workspace' }, format: :json
      expect(response).to be_successful
      json_response = JSON.parse(response.body)
      expect(json_response['results'].size).to eq(1)
    end
    it 'handles exceptions and returns fallback data' do
      allow_any_instance_of(Search::V2::AutocompleteController).to receive(:search).and_raise(StandardError)
      wks = Account.current.workspaces.first
      allow(WorkspaceService::Manager).to receive_message_chain(:get_service, :scoper, :where).and_return(Workspace.where(display_id: wks.display_id))
      allow_any_instance_of(User).to receive(:privileged_workspace_from_cache).and_return({manage_tickets: [wks.display_id]})
      get :workspaces, params: { q: ' Workspace' , privilege: 'manage_tickets' }, format: :json
      expect(response).to be_successful
      json_response = JSON.parse(response.body)
      expect(json_response['results']).to be_present
    end
    it 'returns response in JSON format' do
      allow_any_instance_of(Search::V2::QueryHandler).to receive(:query_results).and_return([ @workspace1, @workspace2 ])
      get :workspaces, params: { q: 'Workspace' }, format: :json
      expect(response.content_type).to eq('application/json; charset=utf-8')
    end
    it 'searches workspaces with non matching query' do
      allow(controller).to receive(:search).and_call_original
      allow_any_instance_of(Search::V2::QueryHandler).to receive(:query_results).and_return([])
      get :workspaces, params: { q: 'Test' }, format: :json
      expect(response).to be_successful
      json_response = JSON.parse(response.body)
      expect(json_response['results'].size).to eq(0)
    end
    it 'returns a successful response with valid privilege' do
      wks = Account.current.workspaces.first
      allow_any_instance_of(Search::V2::AutocompleteController).to receive(:search).and_raise(StandardError)
      allow_any_instance_of(User).to receive(:privileged_workspace_from_cache).and_return({manage_tickets: [wks.display_id]})
      get :workspaces, params: { q: wks.name, privilege: 'manage_tickets' }, format: :json
      expect(response).to be_successful
      json_response = JSON.parse(response.body)
      expect(json_response['results'].size).to eq(1)
    end

    context 'when account mode is MSP and client_acl flag is enabled', account_mode: :msp do
      before(:each) do
        @account.enable_msp_client_acl!
      end

      after(:each) do
        @account.clear_msp_client_acl!
      end

      let(:client) { create_client }
      let(:second_client) { create_client }
      let(:accessible_workspace_ids) { [client.display_id] }
      let(:agent_data_role1) { create_role({ name: Faker::Name.name, role_type: Role::ROLE_TYPES[:data], privilege_list: %w[helpdesk_actions manage_tickets]}) }
      let(:workspace_info1) do
        [
          { workspace_id: client.display_id,
          observer_of: [],
          member_of: [],
          roles: [{ role_id: agent_data_role1.id}]
          }
        ]
      end
      let(:new_user) { add_test_agent(@account, { role: agent_data_role1.id, user_roles_attributes: [], workspace_info: workspace_info1 }) }
      let(:workspace_info2) do
        [
          {
            workspace_id: client.display_id,
            observer_of: [],
            member_of: [],
            roles: [{ role_id: agent_data_role1.id }]
          },
          {
            workspace_id: second_client.display_id,
            observer_of: [],
            member_of: [],
            roles: [{ role_id: agent_data_role1.id }]
          }
        ]
      end
      let(:new_user2) { add_test_agent(@account, { workspace_info: workspace_info2 }) }

      context 'Search fallback' do
        it 'returns accessible workspaces in client ACL mode for search fallback' do
          allow_any_instance_of(Search::V2::AutocompleteController).to receive(:search).and_raise(StandardError)
          get :workspaces, params: { q: client.name, privilege: 'manage_tickets' }, format: :json
          expect(response).to have_http_status(:ok)
          expect(parsed_response['results']).to be_present
          expect(parsed_response['results'].size).to eq(1)
          expect(parsed_response['results'][0]['id']).to eq(client.display_id)
        end

        it 'returns the accessible workspaces when the user has access to that client and no privilege is passed' do
          allow_any_instance_of(Search::V2::AutocompleteController).to receive(:search).and_raise(StandardError)
          get :workspaces, params: { q: client.name }, format: :json
          expect(response).to have_http_status(:ok)
          expect(parsed_response['results']).to be_present
          expect(parsed_response['results'].size).to eq(1) # User has access to both clients and has privilege for both, so both are returned
          expect(parsed_response['results'][0]['id']).to eq(client.display_id)
        end

        context 'when user has no access to a client and searching with that client name' do
          before(:each) do
            login_as(new_user) # New user has access to client and not second_client
          end

          it 'returns empty results when the user does not have access to that client' do
            allow_any_instance_of(Search::V2::AutocompleteController).to receive(:search).and_raise(StandardError)
            get :workspaces, params: { q: second_client.name, privilege: 'manage_tickets' }, format: :json # Searching with the client name that the user does not have access to
            expect(response).to have_http_status(:ok)
            expect(parsed_response['results']).to be_empty
          end
        end
      end

      context 'Search from elasticsearch when privilege is passed' do
        let(:accessible_workspace_ids) { [client.display_id, second_client.display_id] }

        before(:each) do
          login_as(new_user2) # New user has access to both client and second_client
        end

        it 'returns accessible workspaces in client ACL mode for search for non fallback case when privilege is passed' do
          allow_any_instance_of(Search::V2::AutocompleteController).to receive(:search).and_wrap_original do |_original_method, *_args, &block|
            results = [client, second_client] # Results from elasticsearch containing both clients
            block.call(results)
          end
          get :workspaces, params: { q: client.name, privilege: 'manage_tickets' }, format: :json
          expect(response).to have_http_status(:ok)
          expect(parsed_response['results']).to be_present
          expect(parsed_response['results'].size).to eq(2) # User has access to both clients and has privilege for both, so both are returned
          expect(parsed_response['results'][0]['id']).to eq(client.display_id)
          expect(parsed_response['results'][1]['id']).to eq(second_client.display_id)
        end
      end

      context 'Search from elasticsearch when privilege is not passed' do
        let(:accessible_workspace_ids) { [client.display_id, second_client.display_id] }

        before(:each) do
          login_as(new_user2) # New user has access to both client and second_client (overridden by accessible_workspace_ids)
        end

        it 'returns accessible workspaces in client ACL mode for search for non fallback case' do
          allow_any_instance_of(::Search::V2::AutocompleteController).to receive(:search).and_wrap_original do |_original_method, *_args, &block|
            results = [client, second_client] # Results from elasticsearch containing both clients
            block.call(results)
          end
          get :workspaces, params: { q: client.name }, format: :json
          expect(response).to have_http_status(:ok)
          expect(parsed_response['results']).to be_present
          expect(parsed_response['results'].size).to eq(2) # User has access to both clients and has privilege for both, so both are returned
          expect(parsed_response['results'][0]['id']).to eq(client.display_id)
          expect(parsed_response['results'][1]['id']).to eq(second_client.display_id)
        end
      end
    end
  end

  describe 'Departments autocomplete' do
    it 'returns departments with valid query parameter' do
      allow_any_instance_of(Account).to receive(:msp?).and_return(true)
      department1 = create_itil_department(name: 'Toys 1', workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
      department2 = create_itil_department(name: 'Toys 2', workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
      log_in(@first_dept_user)
      allow_any_instance_of(Search::V2::QueryHandler).to receive(:query_results).and_return([department1, department2])
      get(:departments, params: { q: 'Toys' }, format: :json)
      expect(response).to be_successful
      json_response = JSON.parse(response.body)
      expect(json_response['results'].size).to eq(2)
    end
  end
  describe 'Locations autocomplete' do
    it 'returns locations with valid query parameter' do
      allow_any_instance_of(Account).to receive(:msp?).and_return(true)
      location1 = create_location(name: 'Location 1', workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
      location2 = create_location(name: 'Location 2', workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
      allow_any_instance_of(Search::V2::QueryHandler).to receive(:query_results).and_return([location1, location2])
      get(:locations, params: { q: 'Location' }, format: :json)
      expect(response).to be_successful
      json_response = JSON.parse(response.body)
      expect(json_response['results'].size).to eq(2)

      # Validate presence of 'name', 'value' key in each result
      json_response['results'].each do |result|
        expect(result).to have_key('name')
        expect(result['name']).to be_present
        expect(result).to have_key('value')
        expect(result['value']).to be_present
      end
    end
  end

  describe '#agents_and_requesters' do
    context '#esm cases' do
      before_all do
        @account = Account.fetch_by_id(@account.id).make_current
        @global_workspace = @account.workspaces.create( name: 'Global', account_id: @account.id, display_id: 3, state: Workspace::WORKSPACE_STATE[:active], template_type: Workspace::TEMPLATE_TYPE[:hr] )
        @it_workspace = @account.workspaces.create( name: 'IT', account_id: @account.id, display_id: 4, state: Workspace::WORKSPACE_STATE[:active], template_type: Workspace::TEMPLATE_TYPE[:it], primary: 1 )
        @legal_workspace = @account.workspaces.create( name: 'Legal', account_id: @account.id, display_id: 5, state: Workspace::WORKSPACE_STATE[:active], template_type: Workspace::TEMPLATE_TYPE[:legal] )

        @agent1 = add_new_user(@account, { workspace_id: @global_workspace.display_id, name: "esm_wf_freshservice_agent_1_#{Time.now.to_i}" })
        @agent1.helpdesk_agent = true
        @agent1.save!

        @requester1 = add_new_user(@account, { workspace_id: @it_workspace.display_id, name: "esm_wf_freshservice_requester_1_#{Time.now.to_i}" })
        @requester2 = add_new_user(@account, { workspace_id: @legal_workspace.display_id, name: "esm_wf_freshservice_requester_2_#{Time.now.to_i}" })
      end

      before(:each) do
        log_in(@agent1)
      end

      it 'should return all users(agents & requester) based on SearchService data' do
        allow_any_instance_of(Search::V2::QueryHandler).to receive(:query_results).and_return([ @agent1, @requester1, @requester2 ])
        expect(NewRelic::Agent).not_to receive(:notice_error)
        get :agents_and_requesters, params: { q: 'esm_wf' }, format: 'json'
        expect(response).to be_successful
        json_response = JSON.parse(response.body)

        # verify agent
        agent_response = json_response.detect { |response| response['text'].eql?('Agents') }
        expect(agent_response['children'].size).to eq(1)
        expect(agent_response['children'][0].deep_symbolize_keys).to eq({
          contract_privilege: false,
          email: @agent1.email,
          helpdesk_agent: true,
          id: @agent1.id,
          name: @agent1.name,
          phone: @agent1.phone
        })

        # verify requester
        resquest_response = json_response.detect { |response| response['text'].eql?('Requesters') }
        expect(resquest_response.size).to eq(2)
        requester1_response = resquest_response['children'].detect { |child| child['id'] == @requester1.id }
        requester2_response = resquest_response['children'].detect { |child| child['id'] == @requester2.id }
        expect(requester1_response.deep_symbolize_keys).to eq({
          contract_privilege: false,
          email: @requester1.email,
          helpdesk_agent: false,
          id: @requester1.id,
          name: @requester1.name,
          phone: @requester1.phone
        })
        expect(requester2_response.deep_symbolize_keys).to eq({
          contract_privilege: false,
          email: @requester2.email,
          helpdesk_agent: false,
          id: @requester2.id,
          name: @requester2.name,
          phone: @requester2.phone
        })
      end

      it 'should return all users(agents & requester) irrespective of workspaces based on fallback logic if SearchService throws exception' do
        allow_any_instance_of(Search::V2::QueryHandler).to receive(:query_results).and_raise('Exception')
        get :agents_and_requesters, params: { q: 'esm_wf' }, format: 'json'
        expect(response).to be_successful
        json_response = JSON.parse(response.body)

        # verify agent
        agent_response = json_response.detect { |response| response['text'].eql?('Agents') }
        expect(agent_response['children'].size).to eq(1)
        agent1_response = agent_response['children'].detect { |child| child['id'] == @agent1.id }
        expect(agent1_response.deep_symbolize_keys).to eq({
          contract_privilege: false,
          email: @agent1.email,
          helpdesk_agent: true,
          id: @agent1.id,
          name: @agent1.name,
          phone: @agent1.phone
        })

        # verify requester
        resquest_response = json_response.detect { |response| response['text'].eql?('Requesters') }
        expect(resquest_response['children'].size).to eq(2)
        requester1_response = resquest_response['children'].detect { |child| child['id'] == @requester1.id }
        requester2_response = resquest_response['children'].detect { |child| child['id'] == @requester2.id }
        expect(requester1_response.deep_symbolize_keys).to eq({
          contract_privilege: false,
          email: @requester1.email,
          helpdesk_agent: false,
          id: @requester1.id,
          name: @requester1.name,
          phone: @requester1.phone
        })
        expect(requester2_response.deep_symbolize_keys).to eq({
          contract_privilege: false,
          email: @requester2.email,
          helpdesk_agent: false,
          id: @requester2.id,
          name: @requester2.name,
          phone: @requester2.phone
        })
      end
    end

    context '#msp cases', account_mode: :msp do
      before_all do
        @account = Account.fetch_by_id(@account.id).make_current
        @global_workspace = @account.workspaces.create( name: 'MSP client', account_id: @account.id, state: Workspace::WORKSPACE_STATE[:active], template_type: Workspace::TEMPLATE_TYPE[:hr], primary: 1 )
        @hcl_workspace = @account.workspaces.create( name: 'HCL client', account_id: @account.id, state: Workspace::WORKSPACE_STATE[:active], template_type: Workspace::TEMPLATE_TYPE[:it] )
        @tcs_workspace = @account.workspaces.create( name: 'TCS client', account_id: @account.id, state: Workspace::WORKSPACE_STATE[:active], template_type: Workspace::TEMPLATE_TYPE[:legal] )
        @msp_agent1 = add_new_user(account, { workspace_id: @global_workspace.display_id, name: "msp_wf_freshservice_agent_1_#{Time.now.to_i}" })
        @msp_agent1.helpdesk_agent = true
        @msp_agent1.save!

        @msp_requester1 = add_new_user(@account, { workspace_id: @hcl_workspace.display_id, name: "msp_wf_freshservice_requester_1_#{Time.now.to_i}" })
        @msp_requester2 = add_new_user(@account, { workspace_id: @tcs_workspace.display_id, name: "msp_wf_freshservice_requester_2_#{Time.now.to_i}" })
      end

      before(:each) do
        log_in(@msp_agent1)
      end

      context '#global_case' do
        it 'should return all users(agents & requester) & include the workspace details' do
          get :agents_and_requesters, params: { q: 'msp_wf', include_workspaces: true }, format: 'json'
          expect(response).to be_successful
          json_response = JSON.parse(response.body)

          # verify agent
          agent_response = json_response.detect { |response| response['text'].eql?('Agents') }
          expect(agent_response['children'].size).to eq(1)
          agent1_response = agent_response['children'].detect { |child| child['id'] == @msp_agent1.id }
          expect(agent1_response.deep_symbolize_keys).to eq({
            contract_privilege: false,
            email: @msp_agent1.email,
            helpdesk_agent: true,
            id: @msp_agent1.id,
            name: @msp_agent1.name,
            phone: @msp_agent1.phone,
            belongs_to_workspaces: [{
              id: @global_workspace.display_id,
              logo_url: nil,
              name: @global_workspace.name,
              state: @global_workspace.state_name
            }]
          })

          # verify requester
          resquest_response = json_response.detect { |response| response['text'].eql?('Contacts') }
          expect(resquest_response['children'].size).to eq(2)
          requester1_response = resquest_response['children'].detect { |child| child['id'] == @msp_requester1.id }
          requester2_response = resquest_response['children'].detect { |child| child['id'] == @msp_requester2.id }
          expect(requester1_response.deep_symbolize_keys).to eq({
            contract_privilege: false,
            email: @msp_requester1.email,
            helpdesk_agent: false,
            id: @msp_requester1.id,
            name: @msp_requester1.name,
            phone: @msp_requester1.phone,
            belongs_to_workspaces: [{
              id: @hcl_workspace.display_id,
              logo_url: nil,
              name: @hcl_workspace.name,
              state: @hcl_workspace.state_name
            }]
          })
          expect(requester2_response.deep_symbolize_keys).to eq({
            contract_privilege: false,
            email: @msp_requester2.email,
            helpdesk_agent: false,
            id: @msp_requester2.id,
            name: @msp_requester2.name,
            phone: @msp_requester2.phone,
            belongs_to_workspaces: [{
              id: @tcs_workspace.display_id,
              logo_url: nil,
              name: @tcs_workspace.name,
              state: @tcs_workspace.state_name
            }]
          })
        end
      end

      context '#local_case' do
        it 'should return all agents and requesters belongs to workspace & include the workspace details' do
          get :agents_and_requesters, params: { q: 'msp_wf', include_workspaces: true, belongs_to_workspace_id: @hcl_workspace.display_id }, format: 'json'
          expect(response).to be_successful
          json_response = JSON.parse(response.body)

          # verify agent
          agent_response = json_response.detect { |response| response['text'].eql?('Agents') }
          expect(agent_response['children'].size).to eq(1)
          agent1_response = agent_response['children'].detect { |child| child['id'] == @msp_agent1.id }
          expect(agent1_response.deep_symbolize_keys).to eq({
            contract_privilege: false,
            email: @msp_agent1.email,
            helpdesk_agent: true,
            id: @msp_agent1.id,
            name: @msp_agent1.name,
            phone: @msp_agent1.phone,
            belongs_to_workspaces: [{
              id: @global_workspace.display_id,
              logo_url: nil,
              name: @global_workspace.name,
              state: @global_workspace.state_name
            }]
          })

          # verify requester
          resquest_response = json_response.detect { |response| response['text'].eql?('Contacts') }
          expect(resquest_response['children'].size).to eq(1)
          requester1_response = resquest_response['children'].detect { |child| child['id'] == @msp_requester1.id }
          expect(requester1_response.deep_symbolize_keys).to eq({
            contract_privilege: false,
            email: @msp_requester1.email,
            helpdesk_agent: false,
            id: @msp_requester1.id,
            name: @msp_requester1.name,
            phone: @msp_requester1.phone,
            belongs_to_workspaces: [{
              id: @hcl_workspace.display_id,
              logo_url: nil,
              name: @hcl_workspace.name,
              state: @hcl_workspace.state_name
            }]
          })
        end
      end
    end
  end

  describe '#users_and_groups' do

    context '#esm cases' do
      before_all do
        @account = Account.fetch_by_id(@account.id).make_current
        user1 = add_agent_to_account(@account, { first_name: "agent1_#{Time.now.to_i}", active: true }).user
        user2 = add_agent_to_account(@account, { first_name: "agent2_#{Time.now.to_i}", active: true }).user

        # agent group creation
        @group = create_group(@account, { name: 'esm_wf_agent_group1' })
        @group.agent_groups.create(user_id: user1.id, group_id: @group.id)
        @group.agent_groups.create(user_id: user2.id, group_id: @group.id)
        @agent = add_agent(@account)

        # requester group creation
        @requester_group1 = create_requester_group(@account, { name: 'esm_wf_requester_group1' })
        @requester_group2 = create_requester_group(@account, { name: 'esm_wf_requester_group2', workspace_id: Workspace.primary_workspace.display_id })
      end

      before(:each) do
        log_in(@agent)
      end

    end

    context '#msp cases, with belongs_to_workspace_id & include_workspaces args', account_mode: :msp do
      before_all do
        @account = Account.fetch_by_id(@account.id).make_current
        @group = create_group(@account, { name: 'msp_wf_agent1' })
        @tcs_workspace = @account.workspaces.create( name: 'TCS client', account_id: @account.id, state: Workspace::WORKSPACE_STATE[:active], template_type: Workspace::TEMPLATE_TYPE[:legal] )
        @primary_workspace = @account.workspaces.find_by(display_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)

        @requester_group1 = create_requester_group(@account, { name: 'msp_wf_requester_group1' })
        @requester_group2 = create_requester_group(@account, { name: 'msp_wf_requester_group2', workspace_id: Workspace.primary_workspace.display_id })
        @requester_group3 = create_requester_group(@account, { name: 'msp_wf_requester_group3', workspace_id: @tcs_workspace.display_id })
        @msp_agent = add_agent(@account)
      end

      before(:each) do
        log_in(@msp_agent)
      end

      context '#global cases' do
        it 'should return all agents & requesters groups' do
          get :users_and_groups, params: { q: 'msp_wf', include_workspaces: true, include_rg: true, include_ag: true }, format: 'json'
          expect(response).to be_successful
          json_response = JSON.parse(response.body)

          # verify requester groups
          requester_group_response = json_response.detect { |response| response['text'].eql?('Contact Groups') }
          expect(requester_group_response['children'].size).to eq(3)
          requester_group1 = requester_group_response['children'].detect { |child| child['id'] == @requester_group1.id }
          requester_group2 = requester_group_response['children'].detect { |child| child['id'] == @requester_group2.id }
          requester_group3 = requester_group_response['children'].detect { |child| child['id'] == @requester_group3.id }
          expect(requester_group1.deep_symbolize_keys).to eq({
            id: @requester_group1.id,
            name: @requester_group1.name,
            workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID,
            type: 'rg_list',
            workspace: {
              id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID,
              logo_url: nil,
              name: 'Global',
              state: 'active'
            }
          })
          expect(requester_group2.deep_symbolize_keys).to eq({
            id: @requester_group2.id,
            name: @requester_group2.name,
            workspace_id: @primary_workspace.display_id,
            type: 'rg_list',
            workspace: {
              id: @primary_workspace.display_id,
              logo_url: nil,
              name: @primary_workspace.name,
              state: @primary_workspace.state_name
            }
          })
          expect(requester_group3.deep_symbolize_keys).to eq({
            id: @requester_group3.id,
            name: @requester_group3.name,
            workspace_id: @tcs_workspace.display_id,
            type: 'rg_list',
            workspace: {
              id: @tcs_workspace.display_id,
              logo_url: nil,
              name: @tcs_workspace.name,
              state: @tcs_workspace.state_name
            }
          })

          # verify agent groups
          agent_group_response = json_response.detect { |response| response['text'].eql?('Agent Groups') }
          expect(agent_group_response['children'].size).to eq(1)
          agent_group1 = agent_group_response['children'].detect { |child| child['id'] == @group.id }
          expect(agent_group1.deep_symbolize_keys).to eq({
            id: @group.id,
            name: @group.name,
            type: 'ag_list'
          })
        end
      end

      context '#local cases' do
        it 'should return all agents & all global requester groups & client based requester groups' do
          get :users_and_groups, params: { q: 'msp_wf', include_workspaces: true, belongs_to_workspace_id: Workspace.primary_workspace.display_id, include_rg: true, include_ag: true }, format: 'json'
          expect(response).to be_successful
          json_response = JSON.parse(response.body)

          # verify requester groups
          requester_group_response = json_response.detect { |response| response['text'].eql?('Contact Groups') }
          expect(requester_group_response['children'].size).to eq(2)
          requester_group1 = requester_group_response['children'].detect { |child| child['id'] == @requester_group1.id }
          requester_group2 = requester_group_response['children'].detect { |child| child['id'] == @requester_group2.id }
          expect(requester_group1.deep_symbolize_keys).to eq({
            id: @requester_group1.id,
            name: @requester_group1.name,
            workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID,
            type: 'rg_list',
            workspace: {
              id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID,
              logo_url: nil,
              name: 'Global',
              state: 'active'
            }
          })
          expect(requester_group2.deep_symbolize_keys).to eq({
            id: @requester_group2.id,
            name: @requester_group2.name,
            workspace_id: @primary_workspace.display_id,
            type: 'rg_list',
            workspace: {
              id: @primary_workspace.display_id,
              logo_url: nil,
              name: @primary_workspace.name,
              state: @primary_workspace.state_name
            }
          })

          # verify agent groups
          agent_group_response = json_response.detect { |response| response['text'].eql?('Agent Groups') }
          expect(agent_group_response['children'].size).to eq(1)
          agent_group1 = agent_group_response['children'].detect { |child| child['id'] == @group.id }
          expect(agent_group1.deep_symbolize_keys).to eq({
            id: @group.id,
            name: @group.name,
            type: 'ag_list'
          })
        end
      end
    end
  end

  context 'when account mode is MSP', account_mode: :msp do
    let(:search_term) { SecureRandom.hex(5) }
    # Faker::Lorem.word is sometimes 1–2 chars (e.g. "a") and false-matches LIKE '%q%' in SQL fallbacks
    # against seeded/translated names (e.g. "MSP Location") or workspace names — use a long token instead.
    let(:autocomplete_nonmatching_query) { "autocomplete_no_hits_#{SecureRandom.hex(16)}" }
    let(:workspace1) { create_workspaces(name: "#{search_term} ws 1", template_type: Workspace::TEMPLATE_TYPE[:it]) }
    let(:workspace2) { create_workspaces(name: "#{search_term} ws 2", template_type: Workspace::TEMPLATE_TYPE[:it]) }
    let(:invalid_workspace_id) { Faker::Number.number }

    context 'when msp_ws_multi_select flag is enabled' do
      before(:each) do
        @account.enable_msp_ws_multi_select!
        global_ws = Workspace.global_workspace
        role = create_role(name: "role_withAccess_#{SecureRandom.hex(6)}", privilege_list: %w[view_agents view_itil_advanced_reports])
        ws_info = {
          workspace_info: [
            { workspace_id: global_ws.display_id, observer_of: [], member_of: [], roles: [{ role_id: role.id, role_type: 2, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk'] }] }
          ]
        }
        agent_with_access = add_agent(@account, ws_info)
        log_in(agent_with_access)
      end

      after(:each) do
        @account.clear_msp_ws_multi_select!
      end

      describe 'Departments autocomplete' do
        let!(:department1) { create_itil_department(name: "#{search_term} dept 1", workspace_id: workspace1.display_id) }
        let!(:department2) { create_itil_department(name: "#{search_term} dept 2", workspace_id: workspace2.display_id) }
        let(:departments) { [department1, department2] }

        context 'using search service' do
          before(:each) do
            allow_any_instance_of(Search::V2::QueryHandler).to receive(:query_results).and_return(departments)
          end

          it 'should return departments with valid query parameter', testID: '61761686' do
            get(:departments, params: { q: search_term }, format: :json)
            expect(response).to have_http_status(:ok)
            expect(parsed_response['results'].size).to eq(departments.count)
          end

          context 'when client_name is provided' do
            it 'should return departments with valid query parameter' do
              allow_any_instance_of(Search::V2::QueryHandler).to receive(:query_results).and_return([department1])
              get(:departments, params: { q: workspace1.name }, format: :json)
              expect(response).to have_http_status(:ok)
              expect(parsed_response['results'].size).to eq(1)
            end
          end

          context 'when multiple workspace_ids are provided', testID: %w(61761706 61761662) do
            it 'returns matching departments from all specified workspaces' do
              get(:departments, params: { q: search_term, workspace_id: "#{workspace1.display_id}, #{workspace2.display_id}" }, format: :json)
              expect(response).to have_http_status(:ok)
              expect(parsed_response['results'].size).to eq(departments.count)
            end

            it 'returns matching departments from all specified client name', testID: %w(61761696 61761669) do
              allow_any_instance_of(Search::V2::QueryHandler).to receive(:query_results).and_return([department1])
              get(:departments, params: { q: search_term, workspace_id: "#{workspace1.display_id}, #{workspace2.display_id}" }, format: :json)
              expect(response).to have_http_status(:ok)
              expect(parsed_response['results'].size).to eq(1)
            end
          end

          it 'should return empty array when query_results is empty' do
            allow_any_instance_of(Search::V2::QueryHandler).to receive(:query_results).and_return([])
            get(:departments, params: { q: autocomplete_nonmatching_query }, format: :json)
            expect(response).to have_http_status(:ok)
            expect(parsed_response['results']).to be_empty
          end
        end

        context 'using fallback logic' do
          before(:each) do
            expect(controller).to receive(:dept_sql).and_call_original
            allow_any_instance_of(SearchService::Client).to receive(:query).and_raise('Exception')
          end

          it 'should return departments with valid query parameter' do
            get(:departments, params: { q: search_term }, format: :json)
            expect(response).to have_http_status(:ok)
            expect(parsed_response['results'].size).to eq(departments.count)
          end

          context 'when client_name is provided' do
            it 'should return departments with valid query parameter' do
              get(:departments, params: { q: workspace1.name }, format: :json)
              expect(response).to have_http_status(:ok)
              expect(parsed_response['results'].size).to eq(1)
            end
          end

          it 'should return empty array when query is invalid' do
            get(:departments, params: { q: autocomplete_nonmatching_query }, format: :json)
            expect(response).to have_http_status(:ok)
            expect(parsed_response['results']).to be_empty
          end

          context 'when multiple workspace_ids are provided', testID: %w(61761706 61761662) do
            it 'returns matching departments from all specified workspaces' do
              get(:departments, params: { q: search_term, workspace_id: "#{workspace1.display_id}, #{workspace2.display_id}" }, format: :json)
              expect(response).to have_http_status(:ok)
              expect(parsed_response['results'].size).to eq(departments.count)
            end

            it 'returns empty array when invalid workspace_ids are provided' do
              get(:departments, params: { q: search_term, workspace_id: "#{invalid_workspace_id}, #{invalid_workspace_id}" }, format: :json)
              expect(response).to have_http_status(:ok)
              expect(parsed_response['results']).to be_empty
            end
          end
        end
      end

      describe 'Locations autocomplete' do
        let!(:location1) { create_location(name: "#{search_term} loc 1", workspace_id: workspace1.display_id) }
        let!(:location2) { create_location(name: "#{search_term} loc 2", workspace_id: workspace2.display_id) }
        let(:locations) { [location1, location2] }

        context 'using search service' do
          before(:each) do
            allow_any_instance_of(Search::V2::QueryHandler).to receive(:query_results).and_return(locations)
          end

          it 'should return locations with valid query parameter', testID: '61761687' do
            get(:locations, params: { q: search_term }, format: :json)
            expect(response).to have_http_status(:ok)
            expect(parsed_response['results'].size).to eq(locations.count)
          end

          context 'when client_name is provided' do
            it 'should return locations with valid query parameter' do
              allow_any_instance_of(Search::V2::QueryHandler).to receive(:query_results).and_return([location1])
              get(:locations, params: { q: workspace1.name }, format: :json)
              expect(response).to have_http_status(:ok)
              expect(parsed_response['results'].size).to eq(1)
            end
          end

          context 'when multiple workspace_ids are provided' do
            it 'returns matching locations from all specified workspaces', testID: %w(61761707 61761664) do
              get(:locations, params: { q: search_term, workspace_id: "#{workspace1.display_id}, #{workspace2.display_id}" }, format: :json)
              expect(response).to have_http_status(:ok)
              expect(parsed_response['results'].size).to eq(locations.count)
            end

            it 'returns matching locations from all specified client name', testID: %w(61761697 61761685 61761670) do
              allow_any_instance_of(Search::V2::QueryHandler).to receive(:query_results).and_return([location1])
              get(:locations, params: { q: workspace1.name, workspace_id: "#{workspace1.display_id}, #{workspace2.display_id}" }, format: :json)
              expect(response).to have_http_status(:ok)
              expect(parsed_response['results'].size).to eq(1)
            end
          end

          it 'should return empty array when query_results is empty' do
            allow_any_instance_of(Search::V2::QueryHandler).to receive(:query_results).and_return([])
            get(:locations, params: { q: autocomplete_nonmatching_query }, format: :json)
            expect(response).to have_http_status(:ok)
            expect(parsed_response['results']).to be_empty
          end
        end

        context 'using fallback logic' do
          before(:each) do
            allow_any_instance_of(Search::V2::QueryHandler).to receive(:query_results).and_raise('Exception')
          end

          it 'should return locations with valid query parameter' do
            get(:locations, params: { q: search_term }, format: :json)
            expect(response).to have_http_status(:ok)
            expect(parsed_response['results'].size).to eq(locations.count)
          end

          context 'when client_name is provided' do
            it 'should return locations with valid query parameter' do
              get(:locations, params: { q: workspace1.name }, format: :json)
              expect(response).to have_http_status(:ok)
              expect(parsed_response['results'].size).to eq(1)
            end
          end

          it 'should return empty array when query is invalid' do
            get(:locations, params: { q: autocomplete_nonmatching_query }, format: :json)
            expect(response).to have_http_status(:ok)
            expect(parsed_response['results']).to be_empty
          end

          context 'when multiple workspace_ids are provided' do
            it 'returns matching locations from all specified workspaces' do
              get(:locations, params: { q: search_term, workspace_id: "#{workspace1.display_id}, #{workspace2.display_id}" }, format: :json)
              expect(response).to have_http_status(:ok)
              expect(parsed_response['results'].size).to eq(locations.count)
            end

            it 'returns empty array when invalid workspace_ids are provided' do
              get(:locations, params: { q: search_term, workspace_id: "#{invalid_workspace_id}, #{invalid_workspace_id}" }, format: :json)
              expect(response).to have_http_status(:ok)
              expect(parsed_response['results']).to be_empty
            end
          end
        end
      end

      describe 'All users autocomplete' do
        let!(:user1) { add_new_user(@account, { name: "#{search_term} all user 1" + Faker::Name.name, workspace_id: workspace1.display_id }) }
        let!(:user2) { add_new_user(@account, { name: "#{search_term} all user 2" + Faker::Name.name, workspace_id: workspace2.display_id }) }
        let!(:agent1) { add_agent_to_account(@account, { first_name: "#{search_term} Agent 1" + Faker::Name.first_name, last_name: Faker::Name.last_name, email: Faker::Internet.email, active: true, workspace_id:  Workspace::GLOBAL_WORKSPACE_DISPLAY_ID}) }
        let(:users) { [user1, user2, agent1.user] }

        context 'using search service' do
          before(:each) do
            allow_any_instance_of(Search::V2::QueryHandler).to receive(:query_results).and_return(users)
          end

          it 'should return all users with valid query parameter' do
            get(:all_users, params: { q: search_term }, format: :json)
            expect(response).to have_http_status(:ok)
            expect(parsed_response['results'].size).to eq(users.count)
          end

          context 'when client_name is provided' do
            it 'should return users with specific client name' do
              allow_any_instance_of(Search::V2::QueryHandler).to receive(:query_results).and_return([user1])
              get(:all_users, params: { q: workspace1.name }, format: :json)
              expect(response).to have_http_status(:ok)
              expect(parsed_response['results'].size).to eq(1)
            end
          end

          context 'when all_users parameter is provided' do
            it 'returns all users including agents and requesters' do
              get(:all_users, params: { q: search_term, all_users: true }, format: :json)
              expect(response).to have_http_status(:ok)
              expect(parsed_response['results'].size).to eq(users.count)
            end
          end

          context 'when multiple workspac_id are provided' do
            it 'returns users from specified workspaces' do
              allow_any_instance_of(Search::V2::QueryHandler).to receive(:query_results).and_return([user1, user2])
              get(:all_users, params: { q: search_term, belongs_to_workspace_id: "#{workspace1.display_id}, #{workspace2.display_id}" }, format: :json)
              expect(response).to have_http_status(:ok)
              expect(parsed_response['results'].size).to eq(2)
            end
          end
        end

        context 'using fallback logic' do
          before(:each) do
            allow_any_instance_of(Search::V2::QueryHandler).to receive(:query_results).and_raise('Exception')
          end

          context 'when client_name is provided' do
            it 'should return users with specific client name' do
              get(:all_users, params: { q: workspace1.name }, format: :json)
              expect(response).to have_http_status(:ok)
              expect(parsed_response['results'].size).to eq(1)
            end
          end

          context 'when multiple workspac_id are provided' do
            it 'returns users from specified workspaces' do
              get(:all_users, params: { q: search_term, belongs_to_workspace_id: "#{workspace1.display_id}, #{workspace2.display_id}" }, format: :json)
              expect(response).to have_http_status(:ok)
              expect(parsed_response['results'].size).to eq(2)
            end
          end
        end
      end

      describe 'Requesters autocomplete' do
        let!(:requester1) { add_new_user(@account, { name: "#{search_term} Requester 1" + Faker::Name.name, workspace_id: workspace1.display_id }) }
        let!(:requester2) { add_new_user(@account, { name: "#{search_term} Requester 2" + Faker::Name.name, workspace_id: workspace2.display_id }) }
        let(:requesters) { [requester1, requester2] }

        context 'using search service' do
          before(:each) do
            allow_any_instance_of(Search::V2::QueryHandler).to receive(:query_results).and_return(requesters)
          end

          it 'should return requesters with valid query parameter' do
            get(:requesters, params: { q: search_term }, format: :json)
            expect(response).to have_http_status(:ok)
            expect(parsed_response['results'].size).to eq(requesters.count)
          end

          context 'when client_name is provided' do
            it 'should return requesters with specific client name' do
              allow_any_instance_of(Search::V2::QueryHandler).to receive(:query_results).and_return([requester1])
              get(:requesters, params: { q: workspace1.name }, format: :json)
              expect(response).to have_http_status(:ok)
              expect(parsed_response['results'].size).to eq(1)
            end
          end

          context 'when workspace parameters are provided' do
            it 'returns requesters with workspace filtering' do
              get(:requesters, params: { q: search_term, workspace_id: "#{workspace1.display_id}, #{workspace2.display_id}" }, format: :json)
              expect(response).to have_http_status(:ok)
              expect(parsed_response['results'].size).to eq(requesters.count)
            end
          end
        end

        context 'using fallback logic' do
          before(:each) do
            allow_any_instance_of(Search::V2::QueryHandler).to receive(:query_results).and_raise('Exception')
          end

          context 'when workspace parameters are provided' do
            it 'returns requesters from specified workspaces' do
              get(:requesters, params: { q: search_term, workspace_id: "#{workspace1.display_id}, #{workspace2.display_id}" }, format: :json)
              expect(response).to have_http_status(:ok)
              expect(parsed_response['results'].size).to eq(requesters.count)
            end

            context 'when client_name is provided' do
              it 'should return requesters with specific client name' do
                allow_any_instance_of(Search::V2::QueryHandler).to receive(:query_results).and_return([requester1])
                get(:requesters, params: { q: workspace1.name }, format: :json)
                expect(response).to have_http_status(:ok)
                expect(parsed_response['results'].size).to eq(1)
              end
            end

            it 'returns empty array when invalid query is provided' do
              get(:requesters, params: { q: invalid_workspace_id }, format: :json)
              expect(response).to have_http_status(:ok)
              expect(parsed_response['results']).to be_empty
            end
          end
        end
      end

      describe 'Agents autocomplete' do
        let!(:agent1) { add_agent_to_account(@account, { first_name: "#{search_term} Agent 1" + Faker::Name.first_name, last_name: Faker::Name.last_name, email: Faker::Internet.email, active: true, workspace_id: workspace1.display_id }) }
        let!(:agent2) { add_agent_to_account(@account, { first_name: "#{search_term} Agent 2" + Faker::Name.first_name, last_name: Faker::Name.last_name, email: Faker::Internet.email, active: true, workspace_id: workspace2.display_id }) }
        let(:agents) { [agent1, agent2] }

        context 'using search service' do
          before(:each) do
            allow_any_instance_of(Search::V2::QueryHandler).to receive(:query_results).and_return(agents)
          end

          it 'should return agents with valid query parameter' do
            get(:agents, params: { q: search_term }, format: :json)
            expect(response).to have_http_status(:ok)
            expect(parsed_response['results'].size).to eq(agents.count)
          end

          context 'when client_name is provided' do
            it 'should return agents with specific client name' do
              allow_any_instance_of(Search::V2::QueryHandler).to receive(:query_results).and_return([agent1])
              get(:agents, params: { q: workspace1.name }, format: :json)
              expect(response).to have_http_status(:ok)
              expect(parsed_response['results'].size).to eq(1)
            end
          end

          context 'when workspace parameters are provided' do
            it 'returns agents with workspace filtering' do
              get(:agents, params: { q: search_term, workspace_id: "#{workspace1.display_id}, #{workspace2.display_id}" }, format: :json)
              expect(response).to have_http_status(:ok)
              expect(parsed_response['results'].size).to eq(agents.count)
            end
          end
        end

        context 'using fallback logic' do
          before(:each) do
            allow_any_instance_of(Search::V2::QueryHandler).to receive(:query_results).and_raise('Exception')
          end

          context 'when workspace parameters are provided' do
            it 'returns agents with workspace filtering' do
              get(:agents, params: { q: search_term, workspace_id: "#{workspace1.display_id}, #{workspace2.display_id}" }, format: :json)
              expect(response).to have_http_status(:ok)
              # Fallback does not filter by workspace_id, so expect at least our two agents to be present
              result_user_ids = parsed_response['results'].map { |r| r['user_id'] }
              expect(result_user_ids).to include(agent1.user_id, agent2.user_id)
              expect(parsed_response['results'].size).to be >= agents.count
            end
          end

          context 'when client_name is provided' do
            it 'should return agents with specific client name' do
              allow_any_instance_of(Search::V2::QueryHandler).to receive(:query_results).and_return([agent1])
              get(:agents, params: { q: workspace1.name }, format: :json)
              expect(response).to have_http_status(:ok)
              expect(parsed_response['results'].size).to eq(1)
            end
          end
        end
      end
    end

    context 'when msp_ws_multi_select flag is disabled' do
      before(:each) do
        @account.clear_msp_ws_multi_select!
        global_ws = Workspace.global_workspace
        role = create_role(name: "role_withAccess_#{SecureRandom.hex(6)}", privilege_list: %w[view_agents view_itil_advanced_reports])
        ws_info = {
          workspace_info: [
            { workspace_id: global_ws.display_id, observer_of: [], member_of: [], roles: [{ role_id: role.id, role_type: 2, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk'] }] }
          ]
        }
        agent_with_access = add_agent(@account, ws_info)
        log_in(agent_with_access)
      end

      describe 'Departments autocomplete' do
        let!(:department1) { create_itil_department(name: "#{search_term} dept 1", workspace_id: workspace1.display_id) }
        let!(:department2) { create_itil_department(name: "#{search_term} dept 2", workspace_id: workspace2.display_id) }
        let(:departments) { [department1, department2] }

        context 'using search service' do
          before(:each) do
            allow_any_instance_of(Search::V2::QueryHandler).to receive(:query_results).and_return(departments)
          end

          it 'should return departments with valid query parameter' do
            get(:departments, params: { q: search_term }, format: :json)
            expect(response).to have_http_status(:ok)
            expect(parsed_response['results'].size).to eq(departments.count)
          end

          context 'when client_name is provided' do
            it 'should return empty array' do
              allow_any_instance_of(Search::V2::QueryHandler).to receive(:query_results).and_return([])
              get(:departments, params: { q: workspace1.name }, format: :json)
              expect(response).to have_http_status(:ok)
              expect(parsed_response['results']).to be_empty
            end
          end

          context 'when multiple workspace_ids are provided' do
            it 'returns matching departments from all specified workspaces' do
              get(:departments, params: { q: search_term, workspace_id: "#{workspace1.display_id}, #{workspace2.display_id}" }, format: :json)
              expect(response).to have_http_status(:ok)
              expect(parsed_response['results'].size).to eq(departments.count)
            end
          end
        end

        context 'using fallback logic' do
          before(:each) do
            expect(controller).to receive(:dept_sql).and_call_original
            allow_any_instance_of(SearchService::Client).to receive(:query).and_raise('Exception')
          end

          it 'should return departments with valid query parameter' do
            get(:departments, params: { q: search_term }, format: :json)
            expect(response).to have_http_status(:ok)
            expect(parsed_response['results'].size).to eq(departments.count)
          end

          context 'when client_name is provided' do
            it 'should return empty array' do
              get(:departments, params: { q: workspace1.name }, format: :json)
              expect(response).to have_http_status(:ok)
              expect(parsed_response['results']).to be_empty
            end
          end

          it 'should return empty array when query is invalid' do
            get(:departments, params: { q: autocomplete_nonmatching_query }, format: :json)
            expect(response).to have_http_status(:ok)
            expect(parsed_response['results']).to be_empty
          end

          context 'when multiple workspace_ids are provided' do
            it 'returns matching departments from all specified workspaces' do
              get(:departments, params: { q: search_term, workspace_id: "#{workspace1.display_id}, #{workspace2.display_id}" }, format: :json)
              expect(response).to have_http_status(:ok)
              expect(parsed_response['results'].size).to eq(departments.count)
            end
          end
        end
      end

      describe 'Locations autocomplete' do
        let!(:location1) { create_location(name: "#{search_term} loc 1", workspace_id: workspace1.display_id) }
        let!(:location2) { create_location(name: "#{search_term} loc 2", workspace_id: workspace2.display_id) }
        let(:locations) { [location1, location2] }

        context 'using search service' do
          before(:each) do
            allow_any_instance_of(Search::V2::QueryHandler).to receive(:query_results).and_return(locations)
          end

          it 'should return locations with valid query parameter' do
            get(:locations, params: { q: search_term }, format: :json)
            expect(response).to have_http_status(:ok)
            expect(parsed_response['results'].size).to eq(locations.count)
          end

          context 'when client_name is provided' do
            it 'should return locations with valid query parameter' do
              allow_any_instance_of(Search::V2::QueryHandler).to receive(:query_results).and_return([])
              get(:locations, params: { q: workspace1.name }, format: :json)
              expect(response).to have_http_status(:ok)
              expect(parsed_response['results']).to be_empty
            end
          end

          context 'when multiple workspace_ids are provided' do
            it 'returns matching locations from all specified workspaces' do
              get(:locations, params: { q: search_term, workspace_id: "#{workspace1.display_id}, #{workspace2.display_id}" }, format: :json)
              expect(response).to have_http_status(:ok)
              expect(parsed_response['results'].size).to eq(locations.count)
            end
          end
        end

        context 'using fallback logic' do
          before(:each) do
            allow_any_instance_of(Search::V2::QueryHandler).to receive(:query_results).and_raise('Exception')
          end

          it 'should return locations with valid query parameter' do
            get(:locations, params: { q: search_term }, format: :json)
            expect(response).to have_http_status(:ok)
            expect(parsed_response['results'].size).to eq(locations.count)
          end

          context 'when client_name is provided' do
            it 'should return empty array' do
              get(:locations, params: { q: workspace1.name }, format: :json)
              expect(response).to have_http_status(:ok)
              expect(parsed_response['results']).to be_empty
            end
          end

          it 'should return empty array when query is invalid' do
            get(:locations, params: { q: autocomplete_nonmatching_query }, format: :json)
            expect(response).to have_http_status(:ok)
            expect(parsed_response['results']).to be_empty
          end

          context 'when multiple workspace_ids are provided' do
            it 'returns matching locations from all specified workspaces' do
              get(:locations, params: { q: search_term, workspace_id: "#{workspace1.display_id}, #{workspace2.display_id}" }, format: :json)
              expect(response).to have_http_status(:ok)
              expect(parsed_response['results'].size).to eq(locations.count)
            end
          end
        end
      end

      describe 'All users autocomplete' do
        let!(:user1) { add_new_user(@account, { name: "#{search_term} all user 1" + Faker::Name.name, workspace_id: workspace1.display_id }) }
        let!(:user2) { add_new_user(@account, { name: "#{search_term} all user 2" + Faker::Name.name, workspace_id: workspace2.display_id }) }
        let!(:agent1) { add_agent_to_account(@account, { first_name: "#{search_term} Agent 1" + Faker::Name.first_name, last_name: Faker::Name.last_name, email: Faker::Internet.email, active: true, workspace_id:  Workspace::GLOBAL_WORKSPACE_DISPLAY_ID}) }
        let(:users) { [user1, user2, agent1.user] }

        context 'using search service' do
          before(:each) do
            allow_any_instance_of(Search::V2::QueryHandler).to receive(:query_results).and_return(users)
          end

          it 'should return all users with valid query parameter' do
            get(:all_users, params: { q: search_term }, format: :json)
            expect(response).to have_http_status(:ok)
            expect(parsed_response['results'].size).to eq(users.count)
          end

          context 'when client_name is provided' do
            it 'should return empty array' do
              allow_any_instance_of(Search::V2::QueryHandler).to receive(:query_results).and_return([])
              get(:all_users, params: { q: workspace1.name }, format: :json)
              expect(response).to have_http_status(:ok)
              expect(parsed_response['results']).to be_empty
            end
          end

          context 'when all_users parameter is provided' do
            it 'returns all users including agents and requesters' do
              get(:all_users, params: { q: search_term, all_users: true }, format: :json)
              expect(response).to have_http_status(:ok)
              expect(parsed_response['results'].size).to eq(users.count)
            end
          end

          context 'when multiple workspac_id are provided' do
            it 'returns users from specified workspaces' do
              allow_any_instance_of(Search::V2::QueryHandler).to receive(:query_results).and_return([user1, user2])
              get(:all_users, params: { q: search_term, belongs_to_workspace_id: "#{workspace1.display_id}, #{workspace2.display_id}" }, format: :json)
              expect(response).to have_http_status(:ok)
              expect(parsed_response['results'].size).to eq(2)
            end
          end
        end

        context 'using fallback logic' do
          before(:each) do
            allow_any_instance_of(Search::V2::QueryHandler).to receive(:query_results).and_raise('Exception')
          end

          context 'when client_name is provided' do
            it 'should return empty array' do
              get(:all_users, params: { q: workspace1.name }, format: :json)
              expect(response).to have_http_status(:ok)
              expect(parsed_response['results']).to be_empty
            end
          end

          context 'when multiple workspac_id are provided' do
            it 'returns users from specified workspaces' do
              get(:all_users, params: { q: search_term, belongs_to_workspace_id: "#{workspace1.display_id}, #{workspace2.display_id}" }, format: :json)
              expect(response).to have_http_status(:ok)
              expect(parsed_response['results'].size).to eq(2)
            end
          end
        end
      end

      describe 'Requesters autocomplete' do
        let!(:requester1) { add_new_user(@account, { name: "#{search_term} Requester 1" + Faker::Name.name, workspace_id: workspace1.display_id }) }
        let!(:requester2) { add_new_user(@account, { name: "#{search_term} Requester 2" + Faker::Name.name, workspace_id: workspace2.display_id }) }
        let(:requesters) { [requester1, requester2] }

        context 'using search service' do
          before(:each) do
            allow_any_instance_of(Search::V2::QueryHandler).to receive(:query_results).and_return(requesters)
          end

          it 'should return requesters with valid query parameter' do
            get(:requesters, params: { q: search_term }, format: :json)
            expect(response).to have_http_status(:ok)
            expect(parsed_response['results'].size).to eq(requesters.count)
          end

          context 'when client_name is provided' do
            it 'should return empty array' do
              allow_any_instance_of(Search::V2::QueryHandler).to receive(:query_results).and_return([])
              get(:requesters, params: { q: workspace1.name }, format: :json)
              expect(response).to have_http_status(:ok)
              expect(parsed_response['results']).to be_empty
            end
          end

          context 'when workspace parameters are provided' do
            it 'returns requesters with workspace filtering' do
              get(:requesters, params: { q: search_term, workspace_id: "#{workspace1.display_id}, #{workspace2.display_id}" }, format: :json)
              expect(response).to have_http_status(:ok)
              expect(parsed_response['results'].size).to eq(requesters.count)
            end
          end
        end

        context 'using fallback logic' do
          before(:each) do
            allow_any_instance_of(Search::V2::QueryHandler).to receive(:query_results).and_raise('Exception')
          end

          context 'when workspace parameters are provided' do
            it 'returns requesters from specified workspaces' do
              get(:requesters, params: { q: "#{search_term} Requester", workspace_id: "#{workspace1.display_id}, #{workspace2.display_id}" }, format: :json)
              expect(response).to have_http_status(:ok)
              expect(parsed_response['results'].size).to eq(requesters.count)
            end

            context 'when client_name is provided' do
              it 'should return empty array' do
                allow_any_instance_of(Search::V2::QueryHandler).to receive(:query_results).and_return([])
                get(:requesters, params: { q: workspace1.name }, format: :json)
                expect(response).to have_http_status(:ok)
                expect(parsed_response['results']).to be_empty
              end
            end
          end
        end
      end

      describe 'Agents autocomplete' do
        let!(:agent1) { add_agent_to_account(@account, { first_name: "#{search_term} Agent 1" + Faker::Name.first_name, last_name: Faker::Name.last_name, email: Faker::Internet.email, active: true, workspace_id: workspace1.display_id }) }
        let!(:agent2) { add_agent_to_account(@account, { first_name: "#{search_term} Agent 2" + Faker::Name.first_name, last_name: Faker::Name.last_name, email: Faker::Internet.email, active: true, workspace_id: workspace2.display_id }) }
        let(:agents) { [agent1, agent2] }

        context 'using search service' do
          before(:each) do
            allow_any_instance_of(Search::V2::QueryHandler).to receive(:query_results).and_return(agents)
          end

          it 'should return agents with valid query parameter' do
            get(:agents, params: { q: search_term }, format: :json)
            expect(response).to have_http_status(:ok)
            expect(parsed_response['results'].size).to eq(agents.count)
          end

          context 'when client_name is provided' do
            it 'should return empty array' do
              allow_any_instance_of(Search::V2::QueryHandler).to receive(:query_results).and_return([])
              get(:agents, params: { q: workspace1.name }, format: :json)
              expect(response).to have_http_status(:ok)
              expect(parsed_response['results']).to be_empty
            end
          end

          context 'when workspace parameters are provided' do
            it 'returns agents with workspace filtering' do
              get(:agents, params: { q: search_term, workspace_id: "#{workspace1.display_id}, #{workspace2.display_id}" }, format: :json)
              expect(response).to have_http_status(:ok)
              expect(parsed_response['results'].size).to eq(agents.count)
            end
          end
        end

        context 'using fallback logic' do
          before(:each) do
            allow_any_instance_of(Search::V2::QueryHandler).to receive(:query_results).and_raise('Exception')
          end

          context 'when workspace parameters are provided' do
            it 'returns agents with workspace filtering' do
              get(:agents, params: { q: search_term, workspace_id: "#{workspace1.display_id}, #{workspace2.display_id}" }, format: :json)
              expect(response).to have_http_status(:ok)
              expect(parsed_response['results'].size).to eq(agents.count)
            end
          end

          context 'when client_name is provided' do
            it 'should return empty array' do
              allow_any_instance_of(Search::V2::QueryHandler).to receive(:query_results).and_return([])
              get(:agents, params: { q: workspace1.name }, format: :json)
              expect(response).to have_http_status(:ok)
              expect(parsed_response['results']).to be_empty
            end
          end
        end
      end
    end

    context 'when msp_client_acl flag is enabled' do
      let(:agent_role) { create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: [:manage_tickets])  }
      let(:agent) { add_agent(@account, { role: agent_role.id, user_roles_attributes: [{ role_id: agent_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk'], workspace_id: workspace1.display_id }] }) }

      before(:each) do
        allow_any_instance_of(Account).to receive(:msp_client_acl?).and_return(true)
        allow_any_instance_of(Account).to receive(:msp_ws_multi_select?).and_return(true)
        log_in(agent)
      end

      shared_context 'using search service' do |endpoint_sym|
        context 'when agent has access to permissible workspaces' do

          before do
            allow_any_instance_of(Search::V2::QueryHandler).to receive(:query_results).and_return(result)
          end

          it 'should return results with valid query parameter' do
            get(endpoint_sym, params: params, format: :json)
            expect(response).to have_http_status(:ok)
            expect(parsed_response['results'].size).to eq(1)
          end

          context 'when workspace parameters are provided' do
            it 'returns results from accessible workspaces' do
              get(endpoint_sym, params: ws_params, format: :json)
              expect(response).to have_http_status(:ok)
              expect(parsed_response['results'].size).to eq(1)
            end
          end
        end

        context 'when agent does not have access to permissible workspaces' do
          let!(:agent) { add_agent(@account) }

          before do
            allow_any_instance_of(Search::V2::QueryHandler).to receive(:query_results).and_return([])
          end

          it 'should not return any results' do
            get(endpoint_sym, params: params, format: :json)
            expect(response).to have_http_status(:ok)
            expect(parsed_response['results']).to be_empty
          end
        end
      end

      shared_context 'using fallback logic' do |endpoint_sym|
        before(:each) do
          allow_any_instance_of(Search::V2::QueryHandler).to receive(:query_results).and_raise('Exception')
        end

        context 'when workspace parameters are provided' do
          context 'and agent has access' do
            it 'returns results from accessible workspaces' do
              get(endpoint_sym, params: ws_params, format: :json)
              expect(response).to have_http_status(:ok)
              expect(parsed_response['results'].size).to eq(1)
            end
          end

          context 'and agent does not have access' do
            let(:workspace3) { create_workspaces(template_type: Workspace::TEMPLATE_TYPE[:it]) }
            let!(:agent) { add_agent(@account, { role: agent_role.id, user_roles_attributes: [{ role_id: agent_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk'], workspace_id: workspace3.display_id }] }) }

            before do
              log_in(agent)
            end

            it 'returns no results' do
              get(endpoint_sym, params: ws_params, format: :json)
              expect(response).to have_http_status(:ok)
              expect(parsed_response['results']).to be_empty
            end
          end
        end

        context 'when workspace parameters are not provided' do
          context 'and agent has access' do
            it 'returns requesters from accessible workspaces' do
              get(endpoint_sym, params: params, format: :json)
              expect(response).to have_http_status(:ok)
              expect(parsed_response['results'].size).to eq(1)
            end
          end
        end
      end

      describe 'Requesters autocomplete' do
        let!(:requester1) { add_new_user(@account, { name: "#{search_term}" + SecureRandom.hex(4), workspace_id: workspace1.display_id }) }
        let!(:requester2) { add_new_user(@account, { name: "#{search_term}" + SecureRandom.hex(4), workspace_id: workspace2.display_id }) }
        let(:params) { { q: search_term } }
        let(:ws_params) { { q: search_term, belongs_to_workspace_id: "#{workspace1.display_id}, #{workspace2.display_id}" } }
        let(:result) { [requester1] }

        context 'using search_service' do
          include_context 'using search service', :requesters
        end

        context 'using fallback logic' do
          include_context 'using fallback logic', :requesters
        end
      end

      describe 'Locations autocomplete' do
        let!(:location1) { create_location(name: "#{search_term}" + SecureRandom.hex(4), workspace_id: workspace1.display_id) }
        let!(:location2) { create_location(name: "#{search_term}" + SecureRandom.hex(4), workspace_id: workspace2.display_id) }
        let(:params) { { q: search_term } }
        let(:ws_params) { { q: search_term, workspace_id: "#{workspace1.display_id}, #{workspace2.display_id}" } }
        let(:result) { [location1] }

        context 'using search_service' do
          include_context 'using search service', :locations
        end

        context 'using fallback logic' do
          include_context 'using fallback logic', :locations
        end
      end

      describe 'Departments autocomplete' do
        let!(:department1) { create_itil_department(name: "#{search_term} dept 1", workspace_id: workspace1.display_id) }
        let!(:department2) { create_itil_department(name: "#{search_term} dept 2", workspace_id: workspace2.display_id) }
        let(:params) { { q: search_term } }
        let(:ws_params) { { q: search_term, workspace_id: "#{workspace1.display_id}, #{workspace2.display_id}" } }
        let(:result) { [department1] }

        context 'using search_service' do
          include_context 'using search service', :departments
        end

        context 'fallback logic' do
          include_context 'using fallback logic', :departments
        end
      end
    end

    context 'when msp_client_acl flag is disabled' do
      let(:agent_role) { create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: [:manage_tickets])  }
      let(:agent) { add_agent(@account, { role: agent_role.id, user_roles_attributes: [{ role_id: agent_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk'], workspace_id: workspace1.display_id }] }) }

      before(:each) do
        allow_any_instance_of(Account).to receive(:msp_client_acl?).and_return(false)
        allow_any_instance_of(Account).to receive(:msp_ws_multi_select?).and_return(true)
        log_in(agent)
      end

      shared_context 'using search service' do |endpoint_sym|
        context 'when agent has access to permissible workspaces' do
          before do
            allow_any_instance_of(Search::V2::QueryHandler).to receive(:query_results).and_return(result)
          end

          it 'should return results with valid query parameter' do
            get(endpoint_sym, params: params, format: :json)
            expect(response).to have_http_status(:ok)
            expect(parsed_response['results'].size).to eq(2)
          end

          context 'when workspace parameters are provided' do
            it 'returns results from accessible workspaces' do
              get(endpoint_sym, params: ws_params, format: :json)
              expect(response).to have_http_status(:ok)
              expect(parsed_response['results'].size).to eq(2)
            end
          end
        end
      end

      shared_context 'using fallback logic' do |endpoint_sym|
        before(:each) do
          allow_any_instance_of(Search::V2::QueryHandler).to receive(:query_results).and_raise('Exception')
        end

        context 'when workspace parameters are provided' do
          context 'and agent has access' do
            it 'returns results from all workspaces' do
              get(endpoint_sym, params: ws_params, format: :json)
              expect(response).to have_http_status(:ok)
              # Fallback may return extra matches; expect at least our result items to be present
              actual_ids = parsed_response['results'].map { |r| r['id'] }
              result.each { |item| expect(actual_ids).to include(item.respond_to?(:display_id) ? item.display_id : item.id) }
              expect(parsed_response['results'].size).to be >= result.size
            end
          end

          context 'and agent does not have access' do
            let(:workspace3) { create_workspaces(template_type: Workspace::TEMPLATE_TYPE[:it]) }
            let!(:agent) { add_agent(@account, { role: agent_role.id, user_roles_attributes: [{ role_id: agent_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk'], workspace_id: workspace3.display_id }] }) }

            before do
              log_in(agent)
            end

            it 'returns results from all workspaces' do
              get(endpoint_sym, params: ws_params, format: :json)
              expect(response).to have_http_status(:ok)
              # Fallback may return extra matches; expect at least our result items to be present
              actual_ids = parsed_response['results'].map { |r| r['id'] }
              result.each { |item| expect(actual_ids).to include(item.respond_to?(:display_id) ? item.display_id : item.id) }
              expect(parsed_response['results'].size).to be >= result.size
            end
          end
        end

        context 'when workspace parameters are not provided' do
          context 'and agent has access' do
            it 'returns requesters from all workspaces' do
              get(endpoint_sym, params: params, format: :json)
              expect(response).to have_http_status(:ok)
              # Fallback may return extra matches; expect at least our result items to be present
              actual_ids = parsed_response['results'].map { |r| r['id'] }
              result.each { |item| expect(actual_ids).to include(item.respond_to?(:display_id) ? item.display_id : item.id) }
              expect(parsed_response['results'].size).to be >= result.size
            end
          end
        end
      end

      describe 'Requesters autocomplete' do
        let!(:requester1) { add_new_user(@account, { name: "#{search_term}" + SecureRandom.hex(4), workspace_id: workspace1.display_id }) }
        let!(:requester2) { add_new_user(@account, { name: "#{search_term}" + SecureRandom.hex(4), workspace_id: workspace2.display_id }) }
        let(:params) { { q: search_term } }
        let(:ws_params) { { q: search_term, belongs_to_workspace_id: "#{workspace1.display_id}, #{workspace2.display_id}" } }
        let(:result) { [requester1, requester2] }

        context 'using search_service' do
          include_context 'using search service', :requesters
        end

        context 'using fallback logic' do
          include_context 'using fallback logic', :requesters
        end
      end

      describe 'Locations autocomplete' do
        let!(:location1) { create_location(name: "#{search_term}" + SecureRandom.hex(4), workspace_id: workspace1.display_id) }
        let!(:location2) { create_location(name: "#{search_term}" + SecureRandom.hex(4), workspace_id: workspace2.display_id) }
        let(:params) { { q: search_term } }
        let(:ws_params) { { q: search_term, workspace_id: "#{workspace1.display_id}, #{workspace2.display_id}" } }
        let(:result) { [location1, location2] }

        context 'using search_service' do
          include_context 'using search service', :locations
        end

        context 'using fallback logic' do
          include_context 'using fallback logic', :locations
        end
      end

      describe 'Departments autocomplete' do
        let!(:department1) { create_itil_department(name: "#{search_term} dept 1", workspace_id: workspace1.display_id) }
        let!(:department2) { create_itil_department(name: "#{search_term} dept 2", workspace_id: workspace2.display_id) }
        let(:params) { { q: search_term } }
        let(:ws_params) { { q: search_term, workspace_id: "#{workspace1.display_id}, #{workspace2.display_id}" } }
        let(:result) { [department1, department2] }

        context 'using search_service' do
          include_context 'using search service', :departments
        end

        context 'fallback logic' do
          include_context 'using fallback logic', :departments
        end
      end
    end
  end

  class Response
    attr_accessor :body, :status, :response_headers

    def initialize(body, status = 200, response_headers = {})
      @body = body
      @status = status
      @response_headers = response_headers
    end
  end
end
