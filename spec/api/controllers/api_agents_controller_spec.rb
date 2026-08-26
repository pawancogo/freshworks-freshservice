# frozen_string_literal: true

require 'spec_helper'
require_relative 'shared_agents_controller_spec'
require_relative '../../helpers/work_schedule_helper'

RSpec.describe ApiAgentsController, type: :controller, v2_controller: true do
  include ControllerTestHelper
  include ContactFieldsTestHelper
  include WorkspaceHelper
  include WorkspacesHelper
  include UsersHelper
  include GroupHelper
  include RolesHelper
  include Cmdb::CmdbTestHelper
  include BusinessCalendarsHelper
  include WorkScheduleHelper
  include ClientHelper
  before { setup }

  def wrap_cname(params)
    { api_agent: params }
  end

  describe 'Analytics reports count of agent' do

    class Response
      attr_accessor :body, :status, :code, :response_headers

      def initialize(body, status)
        @body = body
        @status = status
        @code = status
        @response_headers = {}
      end

      def success?
        @status == 200
      end
    end

    before_all do
      @account.make_current
    end

    include_examples 'agents_index'

    it 'should return the list of elevated and blocked permission' do
      test_agent = add_test_agent(@account, role: Role.find_by(name: 'Account Admin').id)
      logged_in_user_privileged_ws = @agent.user_workspaces(:manage_agents).map(&:display_id)
      get :get_list_of_elevated_and_blocked_permission, params: construct_params({id: test_agent.id})[:params]
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      resp = JSON.parse(response.body)
      resp.keys.each do |key|
        expect(logged_in_user_privileged_ws).to include(key.to_i)
      end
    end

    it 'should return the list of elevated and blocked permission only for privileged workspaces' do
      test_workspace = create_workspace(primary: false)
      test_workspace2 = create_workspace(primary: false, name: 'Sales')
      ws_info = {
        workspace_info: [
          { workspace_id: test_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: Role.first.id  }] }
        ]
      }
      ws_info2 = {
        workspace_info: [
          { workspace_id: test_workspace2.display_id, observer_of: [], member_of: [], roles: [{ role_id: Role.first.id  }] }
        ]
      }
      test_agent = add_test_esm_agent(@account, ws_info)
      test_agent2 = add_test_esm_agent(@account, ws_info2)
      login_as(test_agent2)
      get :get_list_of_elevated_and_blocked_permission, params: construct_params({id: test_agent.id})[:params]
      resp = JSON.parse(response.body)
      expect(resp).to(eq({}))
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
    end

    it 'should be successful with valid response' do
      allow_any_instance_of(Account).to receive(:features_included?).and_return(true)
      test_agent = add_test_agent(@account, role: Role.find_by(name: 'Account Admin').id)
      allow(controller).to receive(:agent_reports_count).and_return(Response.new({message: 'ReportGroups by sharedType', response: {'PRIVATE': 1, 'NON_PRIVATE': 1}, path: nil}.to_json, 200))
      get :analytics_reports, construct_params({id: test_agent.id, only: 'count'})
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      resp = JSON.parse(response.body)
      expect(resp['total']).to be(2)
    end

    it 'should fail when analytics count api fails' do
      allow_any_instance_of(Account).to receive(:features_included?).and_return(true)
      test_agent = add_test_agent(@account, role: Role.find_by(name: 'Account Admin').id)
      allow(controller).to receive(:agent_reports_count).and_return(Response.new({}, 500))
      get :analytics_reports, construct_params({id: test_agent.id, only: 'count'})
      expect(response).to(have_http_status(500), http_status_hint(response, 500))
    end

    it 'should not return count when no fv feature' do
      allow_any_instance_of(Account).to receive(:features_included?).and_return(false)
      test_agent = add_test_agent(@account, role: Role.find_by(name: 'Account Admin').id)
      allow(controller).to receive(:agent_reports_count).and_return(Response.new({}, 500))
      get :analytics_reports, construct_params({id: test_agent.id, only: 'count'})
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      resp = JSON.parse(response.body)
      expect(resp['total']).to be(nil)
    end

    it 'should not return count when no count param present' do
      allow_any_instance_of(Account).to receive(:features_included?).and_return(true)
      test_agent = add_test_agent(@account, role: Role.find_by(name: 'Account Admin').id)
      allow(controller).to receive(:agent_reports_count).and_return(Response.new({}, 500))
      get :analytics_reports, construct_params({id: test_agent.id})
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      resp = JSON.parse(response.body)
      expect(resp['total']).to be(nil)
    end
  end

  context 'ESM Enabled cases' do
    before_all do
      # WebMock.reset! runs after(:each); before_all can run without config.before(:example) stubs. See spec/flaky_fixes/patterns/webmock-stubs-missing-in-before-all-order-dependent-contexts.md
      stub_fake_services
      @account = Account.fetch_by_id(@account.id).make_current
      @global_ws = Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:global])
      @primary_ws = Workspace.primary_workspace
      SeedFu::PopulateSeed.populate(nil, ['001_roles.rb'])
      @new_workspace = create_workspace({})
      @ticket_role = create_role(privilege_list: %w[manage_tickets reply_ticket forward_ticket edit_note edit_conversation merge_or_split_ticket edit_ticket_properties manage_ticket_tasks view_time_entries edit_time_entries csat_response_view delete_ticket notify_oncall_responders])
    end

    describe 'get_user_roles_with_scope_of_workspace' do
      before_all do
        @test_esm_agent = add_test_esm_agent(@account, { workspace_info: [ { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, observer_of: [], member_of: [], roles: [] } ] })
        @account.add_feature(:secret_groups)
      end

      it 'should return sole groups leaders in the workspace' do
        test_group = create_group_with_agents(@account, {workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, restricted: true, leader_list: [@test_esm_agent.id], agent_list: [@test_esm_agent.id]})
        get :get_user_roles_with_scope_of_workspace, construct_params({ id: @test_esm_agent.id, workspace_id:  Workspace::PRIMARY_WORKSPACE_DISPLAY_ID })
        expect(JSON.parse(response.body)['member_of'][0]['group_id']). to be_eql(test_group.id)
      end

      it 'should return bad request when workspace id is not present' do
        get :get_user_roles_with_scope_of_workspace, params: construct_params({ id: @test_esm_agent.id })[:params]
        expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
      end

      it 'should not include the meta information in the response' do
        get :get_user_roles_with_scope_of_workspace, params: construct_params({ id: @test_esm_agent.id, workspace_id:  Workspace::PRIMARY_WORKSPACE_DISPLAY_ID })[:params]
        expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
        expect(parsed_response['meta']).not_to be_present
      end

      context 'when msp_client_acl flag is on' do
        before do
          allow_any_instance_of(Account).to receive(:msp_client_acl?).and_return(true)
          allow_any_instance_of(Account).to receive(:secret_groups_enabled?).and_return(true)
        end

        it 'should return the workspace ids as an array inside each role hash' do
          get :get_user_roles_with_scope_of_workspace, params: construct_params({ id: @test_esm_agent.id, workspace_id:  Workspace::PRIMARY_WORKSPACE_DISPLAY_ID })[:params]
          expect(parsed_response['roles_and_scope'].first['workspace_ids']).to be_an_instance_of(Array)
          expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
        end

        it 'should include the meta information in the response' do
          get :get_user_roles_with_scope_of_workspace, params: construct_params({ id: @test_esm_agent.id, workspace_id:  Workspace::PRIMARY_WORKSPACE_DISPLAY_ID })[:params]
          expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
          expect(parsed_response['meta']).to be_present
        end
      end
    end

    describe 'map_workspace_groups_and_roles' do
      let(:workspace1) { create_workspace(primary: false, name: Faker::Name.name) }
      let(:agent_role) { create_role(name: "role_#{SecureRandom.hex(6)}", role_type: Role::ROLE_TYPES[:data]) }
      let(:user) { add_test_agent(@account, { role: agent_role.id, user_roles_attributes: [{ role_id: agent_role.id, workspace_id: workspace1.display_id }] }) }
      let(:group1) { create_group(@account, workspace_id: workspace1.display_id) }
      let(:group2) { create_group(@account, workspace_id: workspace1.display_id) }

      context 'when msp_client_acl flag is on' do
        before do
          allow_any_instance_of(Account).to receive(:msp_client_acl?).and_return(true)
        end

        it 'should throw error when top-level workspace id is not present' do
          put :map_workspace_groups_and_roles, params: construct_params({ id: user.id , member_of: [group1.id, group2.id], roles: [{role_id:  agent_role.id, assignment_scope: 'entire_helpdesk', workspace_ids: [Workspace::PRIMARY_WORKSPACE_DISPLAY_ID]}] })[:params]
          expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
          expect(parsed_response['message']).to eq('workspace_id is required')
        end

        it 'should fail when workspace_ids inside roles hash do not match the top-level workspace id' do
          put :map_workspace_groups_and_roles, params: construct_params({ id: user.id , member_of: [group1.id, group2.id], roles: [{role_id:  agent_role.id, assignment_scope: 'entire_helpdesk', workspace_ids: [Workspace::PRIMARY_WORKSPACE_DISPLAY_ID]}], workspace_id: workspace1.display_id })[:params]
          expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
          expect(parsed_response['message']).to eq("All workspace_ids in roles must match workspace_id #{workspace1.display_id}")
        end

        it 'should be successful when workspace_ids inside roles hash match the top-level workspace id' do
          put :map_workspace_groups_and_roles, params: construct_params({ id: user.id , member_of: [group1.id, group2.id], roles: [{role_id:  agent_role.id, assignment_scope: 'entire_helpdesk', workspace_ids: [workspace1.display_id]}], workspace_id: workspace1.display_id })[:params]
          expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
        end

        context 'when roles are not passed' do
          let(:workspace2) { create_workspace(primary: false, name: Faker::Name.name) }
          let(:group3) { create_group(@account, workspace_id: workspace2.display_id) }
          let(:group4) { create_group(@account, workspace_id: workspace2.display_id) }

          it 'should be successful and existing workspaces retained' do
            put :map_workspace_groups_and_roles, params: construct_params({ id: user.id , member_of: [group3.id, group4.id], roles: [], workspace_id: workspace2.display_id })[:params]
            user_roles = user.user_roles.pluck(:workspace_id)
            expect(user_roles).to eq([workspace1.display_id])
            expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
          end
        end
      end
    end

    it 'should not allow mapping of more than 5 workspace' do
      test_workspace1 = create_workspace(primary: false, name: Faker::Name.name)
      test_workspace2 = create_workspace(primary: false, name: Faker::Name.name)
      test_workspace3 = create_workspace(primary: false, name: Faker::Name.name)
      workspace_ids = [@global_ws.display_id, @primary_ws.display_id, test_workspace1.display_id, test_workspace2.display_id, test_workspace3.display_id, @new_workspace.display_id]
      params = { first_name: Faker::Name.name, last_name: Faker::Name.name, job_title: Faker::Name.name, email: Faker::Internet.email, time_zone: 'Chennai', workspace_ids: workspace_ids, roles: [{ role_id: @ticket_role.id, assignment_scope: 'entire_helpdesk', workspace_id: @primary_ws.display_id }] }
      post :create, params: construct_params({}, params)[:params]
      assert_response 400
    end

    describe 'Field Access' do
      before_all do
        @account = Account.fetch_by_id(@account.id).make_current
        @admin_role = get_admin.roles.where(role_type: Role::ROLE_TYPES[:admin]).first
        @accessible_field_group = UserFieldGroup.create!(label: 'accessible private group', visibility: UserFieldGroup::visibilities[:specific_admins], view_access_role_ids: [@admin_role.id], edit_access_role_ids: [@admin_role.id])
      end

      it 'should update with accessible private fields in params' do
        create_contact_field(cf_params(type: 'text', field_type: 'custom_text', label: 'agents_accessible_field', editable_in_signup: 'true', user_field_group_id: @accessible_field_group.id))
        workspace_info = [
          { workspace_id: @global_ws.display_id, observer_of: [], member_of: [], roles: [{ role_id: @admin_role.id }] },
          { workspace_id: @primary_ws.display_id, observer_of: [], member_of: [], roles: [{role_id: @admin_role.id}]}
        ]
        get_admin.make_current
        agent_user = add_test_agent(@account, role: @admin_role.id, workspace_info: workspace_info).make_current
        login_as(agent_user)
        put :update, params: {id: agent_user.id, custom_fields: { "agents_accessible_field": 'test1234'}}, format: :json
        assert_response 200
      end

      it 'should not update with unaccessible private fields in params' do
        create_contact_field(cf_params(type: 'text', field_type: 'custom_text', label: 'agents_accessible_field', editable_in_signup: 'true', user_field_group_id: @accessible_field_group.id))
        custom_admin_role = create_role({ name: "Custom_Admin_role #{(Time.now.to_f * 1000).to_i}", privilege_list: ['manage_agents']})
        workspace_info = [
          { workspace_id: @global_ws.display_id, observer_of: [], member_of: [], roles: [{ role_id: custom_admin_role.id }] },
          { workspace_id: @primary_ws.display_id, observer_of: [], member_of: [], roles: [{role_id: custom_admin_role.id}]}
        ]
        agent_user = add_test_agent(@account, role: custom_admin_role.id, workspace_info: workspace_info).make_current
        login_as(agent_user)
        put :update, params: {id: agent_user.id, custom_fields: { "agents_accessible_field": 'test1234'}}, format: :json
        assert_response 400
      end
    end

    it 'should not allow mapping of more than 5 workspace via user role creation' do
      test_workspace1 = create_workspace(primary: false, name: Faker::Name.name)
      test_workspace2 = create_workspace(primary: false, name: Faker::Name.name)
      test_workspace3 = create_workspace(primary: false, name: Faker::Name.name)
      workspace_ids = [@global_ws.display_id, @primary_ws.display_id, test_workspace1.display_id, test_workspace2.display_id, test_workspace3.display_id, @new_workspace.display_id]
      user_role_hash = [{ role_id: @ticket_role.id, assignment_scope: 'entire_helpdesk', workspace_id: @global_ws.display_id }, { role_id: @ticket_role.id, assignment_scope: 'entire_helpdesk', workspace_id: @primary_ws.display_id }, { role_id: @ticket_role.id, assignment_scope: 'entire_helpdesk', workspace_id: @new_workspace.display_id }, { role_id: @ticket_role.id, assignment_scope: 'entire_helpdesk', workspace_id: test_workspace1.display_id }, { role_id: @ticket_role.id, assignment_scope: 'entire_helpdesk', workspace_id: test_workspace2.display_id }, { role_id: @ticket_role.id, assignment_scope: 'entire_helpdesk', workspace_id: test_workspace3.display_id }]
      params = { first_name: Faker::Name.name, last_name: Faker::Name.name, job_title: Faker::Name.name, email: Faker::Internet.email, time_zone: 'Chennai', workspace_ids: workspace_ids, roles: user_role_hash }
      post :create, params: construct_params({}, params)[:params]
      assert_response 400
    end

    it 'should allow mapping of agents when there are less than 5 workspace' do
      workspace_ids = [@global_ws.display_id, @primary_ws.display_id]
      params = { first_name: Faker::Name.name, last_name: Faker::Name.name, job_title: Faker::Name.name, email: Faker::Internet.email, time_zone: 'Chennai', workspace_ids: workspace_ids, roles: [{ role_id: @ticket_role.id, assignment_scope: 'entire_helpdesk', workspace_id: @primary_ws.display_id }] }
      post :create, params: construct_params({}, params)[:params]
      assert_response 201
    end

    it 'should create agents without workspaces' do
      params = { first_name: Faker::Name.name, last_name: Faker::Name.name, job_title: Faker::Name.name, email: Faker::Internet.email, time_zone: 'Chennai' }
      post :create, params: construct_params({}, params)[:params]
      assert_response 201
      agent = Account.current.users.find(parse_response(response.body)['agent']['id'])
      # map agent to global workspace in itsm
      expect(agent.tagged_workspace_id).to eq(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
    end

    it 'should create agents with custom fields' do
      create_contact_field(cf_params({ type: 'text', field_type: 'custom_text', label: 'Department', editable_in_signup: 'true' }))
      params = { first_name: Faker::Name.name, last_name: Faker::Name.name, job_title: Faker::Name.name, email: Faker::Internet.email, time_zone: 'Chennai', custom_fields: { "department": 'Sample Dept'}}
      post :create, params: construct_params({}, params)[:params]
      assert_response 201
    end

    it 'should allow mapping workspaces when less than 5 workspace via user role creation' do
      user_role_hash = [{ role_id: @ticket_role.id, assignment_scope: 'entire_helpdesk', workspace_id: @primary_ws.display_id }]
      params = { first_name: Faker::Name.name, last_name: Faker::Name.name, job_title: Faker::Name.name, email: Faker::Internet.email, time_zone: 'Chennai', roles: user_role_hash }
      post :create, params: construct_params({}, params)[:params]
      assert_response 201
    end

    it 'should not map self role and groups' do
      agent_role = @account.roles.account_admin_role
      user = add_agent(@account, {role_ids: [agent_role.id]})
      login_as(user)
      group1 = create_group(@account, workspace_id: @primary_ws.display_id)
      group2 = create_group(@account, workspace_id: @primary_ws.display_id)
      allow_any_instance_of(ApiAgentsController).to receive(:allowed_to_access?).and_return(true)
      allow_any_instance_of(User).to receive(:privilege?).and_return(true)
      stub_private_api
      put :map_workspace_groups_and_roles, params: construct_params({ id: user.id , member_of: [group1.id, group2.id] , workspace_id: @primary_ws.display_id, roles: [{role_id:  agent_role.id, assignment_scope: 'entire_helpdesk'}]})[:params]
      assert_response 400
      JSON.parse(response.body)['description'].should be_eql('Validation failed')
    ensure
      stub_public_api
    end

    context 'with restricted workspace' do
      before_all do
        @account.make_current
        @restricted_ws = Workspace.new(name: Faker::Lorem.characters(number: 8), template_type: Workspace::TEMPLATE_TYPE[:it], state: Workspace::WORKSPACE_STATE[:active], account_id: @account.id, display_id: (@account.workspaces.maximum(:display_id) + 3), restricted: true)
        @restricted_ws.save!
        @group1 = create_group(@account, workspace_id: @restricted_ws.display_id)
        @group2 = create_group(@account, workspace_id: @restricted_ws.display_id)
        @actionable_user = add_agent(@account, {role_ids: [fetch_agent_role.id]})
        ws_info = {
          workspace_info: [{ workspace_id: @restricted_ws.display_id, observer_of: [], member_of: [@group1.id, @group2.id], roles: [ {role_id: fetch_agent_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk']} ]}],
          role: fetch_agent_role.id,
        }
        @restricted_ws_user = add_agent(@account, ws_info).make_current
      end

      let(:params) do
        construct_params({
                           id: @actionable_user.id ,
                           member_of: [@group1.id, @group2.id],
                           workspace_id: @restricted_ws.display_id,
                           roles: [{ role_id:  fetch_agent_role.id, assignment_scope: 'entire_helpdesk' }]
                         })[:params]
      end

      before(:each) do
        stub_private_api
        login_as(@restricted_ws_user)
        allow_any_instance_of(User).to receive(:privilege?).and_call_original
      end

      after do
        stub_public_api
      end

      def create_sole_leader_in_restricted_workspace
        allow_any_instance_of(ApiAgentsController).to receive(:allowed_to_access?).and_return(true)
        allow_any_instance_of(User).to receive(:privilege?).and_return(true)
        @restricted_ws.make_current
        role_id = Role.first.id
        user_role_attributes = [{ role_id: role_id, workspace_id: @restricted_ws.display_id }]
        agent_options = { user_roles_attributes: user_role_attributes, ws_leader_of: [ @restricted_ws.display_id ] }
        add_agent(@account, agent_options)
      end

      # @todo: To be cleaned after esm_ws_manager flag cleanup
      context 'when esm_ws_manager feature is not enabled' do
        it 'fails to map role and groups without manage_agents privilege' do
          allow_any_instance_of(ApiAgentsController).to receive(:allowed_to_access?).and_return(true)
          allow_any_instance_of(User).to receive(:privilege?).with(:manage_agents, nil, options: { restricted_leader_access: true, workspace_id: @restricted_ws.display_id }).and_return(false)
          put :map_workspace_groups_and_roles, params: params
          assert_response(403)
        end

        it 'maps role and groups with manage_workspace privilege' do
          allow_any_instance_of(ApiAgentsController).to receive(:allowed_to_access?).and_return(true)
          allow_any_instance_of(AgentWorkspaceGroupDelegator).to(receive(:can_manage_group?).and_return(true))
          allow_any_instance_of(User).to receive(:privilege?).with(:manage_agents, nil, options: { workspace_id: @restricted_ws.display_id }).and_return(true)
          allow_any_instance_of(User).to receive(:privilege?).with(:manage_agents, nil, options: { restricted_leader_access: true, workspace_id: @restricted_ws.display_id }).and_return(true)
          put :map_workspace_groups_and_roles, params: params
          assert_response(200)
          assert_equal(JSON.parse(response.body)['member_of'].count, 2)
        end

        it 'validates for only workspace gatekeeper while unmapping workspace' do
          allow_any_instance_of(ApiAgentsController).to receive(:allowed_to_access?).and_return(true)
          allow_any_instance_of(User).to receive(:privilege?).with(:manage_agents, nil, any_args).and_return(true)
          allow_any_instance_of(User).to receive(:privilege?).with(:manage_workspace, nil, any_args).and_return(true)
          @restricted_ws.make_current
          role_id = Role.first.id
          user_role_attributes = [{ role_id: role_id, workspace_id: @restricted_ws.display_id }]
          agent_options = { user_roles_attributes: user_role_attributes, ws_leader_of: [ @restricted_ws.display_id ] }
          user = add_agent(@account, agent_options)
          request_params = { id: user.id,  roles: [{ role_id: role_id }], workspace_id: @restricted_ws.display_id }
          put :unmap_workspace, params: request_params, format: :json
          assert_response(400)
          expected_message = I18n.t(
            :'flash.agents.only_workspace_manager_present_in_workspace',
            agent_name: user.agent.name,
            workspace_name: @restricted_ws.name
          )
          expect(JSON.parse(response.body)['message']).to eq(expected_message)
        end

      end

      it 'fails to map role and groups without manage_agents privilege when ws_manager feature enabled' do
        allow_any_instance_of(ApiAgentsController).to receive(:allowed_to_access?).and_return(true)
        allow_any_instance_of(User).to receive(:privilege?).with(:manage_agents, nil, options: { workspace_id: @restricted_ws.display_id }).and_return(false)
        put :map_workspace_groups_and_roles, params: params
        assert_response(403)
      end

      it 'fails to map role and groups without manage privilege in restricted workspace upon delegator validation' do
        agent_klass_instance = (Class.new { include AgentsHelper }).new
        allow(agent_klass_instance).to(receive(:current_user).and_return(@restricted_ws_user))
        allow_any_instance_of(User).to receive(:privilege?).with(:manage_agents, nil, options: { workspace_id: @restricted_ws.display_id }).and_return(false)
        expect(agent_klass_instance.can_manage_group?(@restricted_ws_user.agent, @restricted_ws.display_id)).to be(false)
      end

      it 'maps role and groups with manage_workspace privilege when esm_ws_manager feature enabled' do
        allow_any_instance_of(ApiAgentsController).to receive(:allowed_to_access?).and_return(true)
        allow_any_instance_of(AgentWorkspaceGroupDelegator).to(receive(:can_manage_group?).and_return(true))
        allow_any_instance_of(User).to receive(:privilege?).with(:manage_agents, nil, options: { workspace_id: @restricted_ws.display_id }).and_return(true)
        put :map_workspace_groups_and_roles, params: params
        assert_response(200)
        assert_equal(JSON.parse(response.body)['member_of'].count, 2)
      end

      it 'validates for only workspace gatekeeper while unmapping workspace' do
        allow_any_instance_of(ApiAgentsController).to receive(:allowed_to_access?).and_return(true)
        allow_any_instance_of(User).to receive(:privilege?).with(:manage_agents, nil, any_args).and_return(true)
        allow_any_instance_of(User).to receive(:privilege?).with(:manage_workspace, nil, any_args).and_return(true)
        @restricted_ws.make_current
        role_id = Role.first.id
        user_role_attributes = [{ role_id: role_id, workspace_id: @restricted_ws.display_id }]
        agent_options = { user_roles_attributes: user_role_attributes, ws_leader_of: [ @restricted_ws.display_id ] }
        user = add_agent(@account, agent_options)
        request_params = { id: user.id,  roles: [{ role_id: role_id }], workspace_id: @restricted_ws.display_id }
        put :unmap_workspace, params: request_params, format: :json
        assert_response(400)
        expected_message = I18n.t(
          :'flash.agents.only_workspace_manager_present_in_workspace',
          agent_name: user.name,
          workspace_name: @restricted_ws.name
        )
        expect(JSON.parse(response.body)['message']).to eq(expected_message)
      end

      it 'sole leader of restricted workspace should not able to be converted as requester' do
        agent = create_sole_leader_in_restricted_workspace
        # allow(@item).to receive(:only_leader_groups).and_return(agent.agent.only_leader_groups.map(&:id))
        @controller.instance_variable_set(:@action, 'convert_to_requester')
        stub_public_api
        put :convert_to_requester, params: { id: agent.id }, format: :json

        parsed_response = JSON.parse(response.body)
        expect(response.status).to eq(400)
        expected_message = I18n.t(
          :'flash.agents.only_workspace_manager_present_in_workspace',
          agent_name: agent.name,
          workspace_name: @restricted_ws.name
        )
        expect(parsed_response['message']).to eq(expected_message)
      end

      it 'sole leader of restricted workspace should not able to be removed' do
        allow_any_instance_of(ApiAgentsController).to receive(:allowed_to_access?).and_return(true)
        allow_any_instance_of(User).to receive(:privilege?).and_return(true)
        @restricted_ws.make_current
        role_id = Role.first.id
        user_role_attributes = [{ role_id: role_id, workspace_id: @restricted_ws.display_id }]
        agent_options = { user_roles_attributes: user_role_attributes, ws_leader_of: [ @restricted_ws.display_id ] }
        user = add_agent(@account, agent_options)

        stub_public_api
        delete :destroy, params: { id: user.id }, format: :json
        expect(response.status).to eq(400)
        parsed_response = JSON.parse(response.body)
        expected_message = I18n.t(
          :'flash.agents.only_workspace_manager_present_in_workspace',
          agent_name: user.name,
          workspace_name: @restricted_ws.name
        )
        expect(parsed_response['message']).to eq(expected_message)
      end

      it 'fails to return user roles with scope of workspace without view_agents privilege' do
        allow_any_instance_of(ApiAgentsController).to receive(:allowed_to_access?).and_return(true)
        allow_any_instance_of(User).to receive(:privilege?).with(:manage_workspace, nil, options: { workspace_id: @restricted_ws.display_id }).and_return(true)
        allow_any_instance_of(User).to receive(:privilege?).with(:manage_workspace, nil, options: { restricted_leader_access: true, workspace_id: @restricted_ws.display_id }).and_return(true)
        allow_any_instance_of(User).to receive(:privilege?).with(:view_agents, nil, options: { workspace_id: @restricted_ws.display_id }).and_return(false)
        get :get_user_roles_with_scope_of_workspace, params: params, format: :json
        assert_response(403)
      end

      it 'returns user roles with scope of workspace with view_agents privilege' do
        allow_any_instance_of(ApiAgentsController).to receive(:allowed_to_access?).and_return(true)
        allow_any_instance_of(User).to receive(:privilege?).with(:manage_workspace, nil, options: { workspace_id: @restricted_ws.display_id }).and_return(true)
        allow_any_instance_of(User).to receive(:privilege?).with(:manage_workspace, nil, options: { restricted_leader_access: true, workspace_id: @restricted_ws.display_id }).and_return(true)
        allow_any_instance_of(User).to receive(:privilege?).with(:view_agents, nil, options: { workspace_id: @restricted_ws.display_id }).and_return(true)
        get :get_user_roles_with_scope_of_workspace, params: params, format: :json
        assert_response(200)
      end

      context 'group delegator validation' do
        let(:delegator_params) { { member_of: [@group1.id, @group2.id ], workspace_id: @restricted_ws.display_id, workspace_ids: [] } }
        let(:delegator) { AgentWorkspaceGroupDelegator.new(delegator_params, @actionable_user.agent, @restricted_ws_user) }

        it 'fails when without leader access' do
          delegator.validate_workspace
          allow(@restricted_ws_user).to(receive(:privilege?).with(:manage_agents, nil, options: { workspace_id: @restricted_ws.display_id }).and_return(false))
          delegator.check_for_restricted_workspaces
          expect(delegator.errors[:roles]).not_to(be_empty)
        end

        it 'permits when with leader access' do
          delegator.validate_workspace
          allow(@restricted_ws_user).to(receive(:privilege?).with(:manage_agents, nil, options: { workspace_id: @restricted_ws.display_id }).and_return(true))
          delegator.check_for_restricted_workspaces
          expect(delegator.errors).to(be_empty)
        end

        it 'skips validation when workspace does not exists' do
          expect(@restricted_ws_user).not_to(receive(:privilege?))
          delegator.check_for_restricted_workspaces
          expect(delegator.errors).to(be_empty)
        end
      end

      context 'role delegator validation' do
        let(:delegator_params) { { roles: { role_id: fetch_agent_role.id }, member_of: [@group1.id, @group2.id ], workspace_id: @restricted_ws.display_id, workspace_ids: [] } }
        let(:delegator) { AgentWorkspaceRoleDelegator.new(delegator_params, @actionable_user.agent, @restricted_ws_user) }

        it 'fails when without leader access' do
          delegator.send(:validate_workspace)
          allow(@restricted_ws_user).to(receive(:privilege?).with(:manage_agents, nil, options: { workspace_id: @restricted_ws.display_id }).and_return(false))
          delegator.send(:check_for_restricted_workspace)
          expect(delegator.errors[:roles]).not_to(be_empty)
        end

        it 'permits when with leader access' do
          delegator.send(:validate_workspace)
          allow(@restricted_ws_user).to(receive(:privilege?).with(:manage_agents, nil, options: { workspace_id: @restricted_ws.display_id }).and_return(true))
          delegator.send(:check_for_restricted_workspace)
          expect(delegator.errors).to(be_empty)
        end

        it 'skips validation when workspace does not exists' do
          expect(@restricted_ws_user).not_to(receive(:privilege?))
          delegator.send(:check_for_restricted_workspace)
          expect(delegator.errors).to(be_empty)
        end
      end
    end

    it 'should map role and groups' do
      current_user = add_agent(@account, {role_ids: [fetch_agent_role.id]}).make_current
      user = add_agent(@account, {role_ids: [fetch_agent_role.id]})
      login_as(current_user)
      group1 = create_group(@account, workspace_id: @primary_ws.display_id)
      group2 = create_group(@account, workspace_id: @primary_ws.display_id)
      allow_any_instance_of(ApiAgentsController).to receive(:allowed_to_access?).and_return(true)
      allow_any_instance_of(User).to receive(:privilege?).and_return(true)
      stub_private_api
      put :map_workspace_groups_and_roles, params: construct_params({ id: user.id, workspace_id: @primary_ws.display_id, member_of: [group1.id, group2.id]})[:params]
      assert_response 200
      assert_equal JSON.parse(response.body)['member_of'].count, 2
    ensure
      stub_public_api
    end

    it 'should fail when remove key present' do
      current_user = add_agent(@account, {role_ids: [fetch_agent_role.id]}).make_current
      user = add_agent(@account, {role_ids: [fetch_agent_role.id]})
      login_as(current_user)
      group1 = create_group(@account, workspace_id: @primary_ws.display_id)
      group2 = create_group(@account, workspace_id: @primary_ws.display_id)
      allow_any_instance_of(ApiAgentsController).to receive(:allowed_to_access?).and_return(true)
      allow_any_instance_of(User).to receive(:privilege?).and_return(true)
      allow_any_instance_of(Agents::MapGroupsAndRoles).to receive(:ws_privilege_removed).and_return(true)
      stub_private_api
      expect do
        put :map_workspace_groups_and_roles, params: construct_params({ id: user.id, workspace_id: @primary_ws.display_id, member_of: [group1.id, group2.id] })[:params]
      end.to raise_error(NoMethodError)
    ensure
      stub_public_api
    end

    it 'should not map role and groups when given workspace is not present' do
      current_user = add_agent(@account, {role_ids: [fetch_agent_role.id]}).make_current
      user = add_agent(@account, {role_ids: [fetch_agent_role.id]})
      login_as(current_user)
      group1 = create_group(@account, workspace_id: @primary_ws.display_id)
      group2 = create_group(@account, workspace_id: @primary_ws.display_id)
      allow_any_instance_of(ApiAgentsController).to receive(:allowed_to_access?).and_return(true)
      allow_any_instance_of(User).to receive(:privilege?).and_return(true)
      stub_private_api
      put :map_workspace_groups_and_roles, params: construct_params({ id: user.id, workspace_id: 1234323432, member_of: [group1.id, group2.id]})[:params]
      assert_response 400
      JSON.parse(response.body)['message'].should be_eql(I18n.t(:'flash.agents.workspace_not_present'))
    ensure
      stub_public_api
    end

    it 'unmaps agent from workspace' do
      allow_any_instance_of(ApiAgentsController).to receive(:allowed_to_access?).and_return(true)
      allow_any_instance_of(User).to receive(:privilege?).and_return(false)
      allow_any_instance_of(User).to receive(:privilege?).with(:manage_agents, nil, any_args).and_return(true)
      allow_any_instance_of(User).to receive(:privilege?).with(:manage_workspace, nil, any_args).and_return(true)
      workspace = create_workspaces.make_current
      role_id = Role.first.id
      user_role_attributes = [{ role_id: role_id, workspace_id: workspace.display_id }]
      agent_options = { user_roles_attributes: user_role_attributes }
      user = add_agent(@account, agent_options)
      request_params = { id: user.id,  roles: [{ role_id: role_id }], workspace_id: workspace.display_id }
      put :unmap_workspace, params: request_params, format: :json
      assert_response(204)
      expect(workspace.agents).to(be_empty)
    end

    context '#unmap_workspace' do
      let(:workspace) { FactoryBot.build_stubbed(:workspace, restricted: false) }
      let(:agent) {  FactoryBot.build_stubbed(:agent) }

      before do
        allow(controller).to receive(:render_base_error)
        controller.instance_variable_set(:@workspace, workspace)
        controller.instance_variable_set(:@item, agent)
      end

      it 'does not render an error when the workspace is not restricted' do
        controller.send(:only_gatekeeper_in_restricted?)
        expect(controller).not_to have_received(:render_base_error)
      end

      it 'does not render an error when the workspace is restricted but the agent is not the only leader' do
        allow(workspace).to receive(:restricted?).and_return(true)
        allow(agent).to receive(:workspace_leader?).and_return(false)
        controller.send(:only_gatekeeper_in_restricted?)
        expect(controller).not_to have_received(:render_base_error)
      end

      it 'renders a base error when the workspace is restricted and the item is the only leader' do
        allow(workspace).to receive(:restricted?).and_return(true)
        allow(agent).to receive(:sole_manager_in_workspace?).and_return(true)
        controller.send(:only_gatekeeper_in_restricted?)
        expected_i18n_message = I18n.t(:'flash.agents.only_workspace_manager_present_in_workspace')
        options = { agent_name: agent.name, workspace_name: workspace.name }
        expect(controller).to have_received(:render_base_error).with(expected_i18n_message, 400, options)
      end
    end

    it 'should map role and groups - with draft_workspace_list enabled' do
      current_user = add_agent(@account, {role_ids: [fetch_agent_role.id]}).make_current
      user = add_agent(@account, {role_ids: [fetch_agent_role.id]})
      login_as(current_user)
      group1 = create_group(@account, workspace_id: @primary_ws.display_id)
      group2 = create_group(@account, workspace_id: @primary_ws.display_id)
      allow_any_instance_of(ApiAgentsController).to receive(:allowed_to_access?).and_return(true)
      allow_any_instance_of(User).to receive(:privilege?).and_return(true)
      stub_private_api
      put :map_workspace_groups_and_roles, params: construct_params({ id: user.id, workspace_id: @primary_ws.display_id, member_of: [group1.id, group2.id]})[:params]
      assert_response 200
    ensure
      stub_public_api
    end

    it 'should map role with manage team dashboard privilege to an agent' do
      admin_role = create_role(role_type: Role::ROLE_TYPES[:admin], name: Faker::Name.name, privilege_list: %w(view_admin manage_team_dashboards))
      user = add_agent(@account, {role_ids: [fetch_agent_role.id]})
      assert_equal true, user.privilege?(:manage_team_dashboards)
      set_private_api
      put :map_workspace_groups_and_roles, params: construct_params({ id: user.id , member_of: [] , workspace_id: @primary_ws.display_id, roles: [{role_id:  admin_role.id, assignment_scope: 'entire_helpdesk'}]})[:params]
      assert_response 200
      assert_equal true, user.privilege?(:manage_team_dashboards)
    ensure
      set_public_api
    end

    it 'should map self role and groups bulk update' do
      current_user = add_agent(@account, {role_ids: [fetch_agent_role.id]}).make_current
      user = add_agent(@account, {role_ids: [fetch_agent_role.id]})
      login_as(current_user)
      allow_any_instance_of(ApiAgentsController).to receive(:allowed_to_access?).and_return(true)
      allow_any_instance_of(ApiAgentsController).to receive(:map_workspace_groups_and_roles_helper).and_return(true)
      allow_any_instance_of(User).to receive(:privilege?).and_return(true)
      stub_private_api
      put :map_groups_and_roles_workspace_bulk_update, params: construct_params({  workspace_id: @primary_ws.display_id, user_ids: [user.id], api_agent: { workspace_id: @primary_ws.display_id, member_of: []} })[:params]
      assert_response 200
    ensure
      stub_public_api
    end

    it 'renders error when invalid user_ids are provided for bulk update' do
      bulk_user_map_params = construct_params({
        workspace_id: @primary_ws.display_id,
        user_ids: [User.last.id + 1],
        api_agent: { workspace_id: @primary_ws.display_id, member_of: []}
      })
      aggregate_failures do
        with_private_api_stub do
          put :map_groups_and_roles_workspace_bulk_update, params: bulk_user_map_params[:params]
          assert_response(417)
          assert_equal(JSON.parse(response.body).dig('errors', 0, 'message'), 'Invalid user emails')
        end
      end
    end

    it 'should map role and groups bulk update as workspace manager' do
      hr_workspace = @account.workspaces.create({ name: "HR #{rand(101..200)}", account_id: @account.id,
                                                  state: Workspace::WORKSPACE_STATE[:active], template_type: Workspace::TEMPLATE_TYPE[:hr] })
      current_user = add_agent(@account, {role_ids: [fetch_agent_role.id]}).make_current
      user = add_agent(@account, {role_ids: [fetch_agent_role.id]})
      business_user = add_agent(@account, {role_ids: [@account.roles.find_by(name: SpecConstants::AGENT).id], license_type: 2})
      create_role(name: 'Workspace Admin')

      login_as(current_user)
      allow_any_instance_of(ApiAgentsController).to receive(:allowed_to_access?).and_return(true)
      allow_any_instance_of(User).to receive(:privilege?).and_return(true)
      stub_private_api
      put :map_groups_and_roles_workspace_bulk_update, params: construct_params({  workspace_id: hr_workspace.display_id, user_ids: [user.id, business_user.id], api_agent: { workspace_id: hr_workspace.display_id, promote_as_managers: true, member_of: []} })[:params]
      assert_response 200
      user.reload
      business_user.reload
      expect(user.roles.map(&:name)).to include(*['Workspace Admin', 'IT Supervisor'])
      expect(business_user.roles.map(&:name)).to include(*['Workspace Admin', 'Business Team Supervisor'])
    ensure
      stub_public_api
    end

    it 'should not map self role and groups bulk update' do
      current_user = add_agent(@account, {role_ids: [fetch_agent_role.id]}).make_current
      user = add_agent(@account, {role_ids: [fetch_agent_role.id]})
      login_as(current_user)
      group1 = create_group(@account, workspace_id: @primary_ws.display_id)
      group2 = create_group(@account, workspace_id: @primary_ws.display_id)
      allow_any_instance_of(ApiAgentsController).to receive(:allowed_to_access?).and_return(true)
      allow_any_instance_of(ApiAgentsController).to receive(:map_workspace_groups_and_roles_helper).and_return(false)
      allow_any_instance_of(User).to receive(:privilege?).and_return(true)
      stub_private_api
      put :map_groups_and_roles_workspace_bulk_update, params: construct_params({  workspace_id: @primary_ws.display_id, user_ids: [user.id], api_agent: { workspace_id: @primary_ws.display_id, member_of: [group1.id, group2.id]} })[:params]
      assert_equal 'Expectation Failed', response.status_message
    ensure
      stub_public_api
    end

    it 'should map self role and groups bulk update -  with draft workspace list' do
      current_user = add_agent(@account, {role_ids: [fetch_agent_role.id]}).make_current
      user = add_agent(@account, {role_ids: [fetch_agent_role.id]})
      login_as(current_user)
      group1 = create_group(@account, workspace_id: @primary_ws.display_id)
      group2 = create_group(@account, workspace_id: @primary_ws.display_id)
      allow_any_instance_of(ApiAgentsController).to receive(:allowed_to_access?).and_return(true)
      allow_any_instance_of(ApiAgentsController).to receive(:map_workspace_groups_and_roles_helper).and_return(true)
      allow_any_instance_of(User).to receive(:privilege?).and_return(true)
      stub_private_api
      put :map_groups_and_roles_workspace_bulk_update, params: construct_params({  workspace_id: @primary_ws.display_id, user_ids: [user.id], api_agent: { workspace_id: @primary_ws.display_id, member_of: [group1.id, group2.id]} })[:params]
      assert_response 200
    ensure
      stub_public_api
    end

    it 'should not map self role and groups bulk update -  with draft_workspace_list enabled' do
      current_user = add_agent(@account, {role_ids: [fetch_agent_role.id]}).make_current
      user = add_agent(@account, {role_ids: [fetch_agent_role.id]})
      login_as(current_user)
      group1 = create_group(@account, workspace_id: @primary_ws.display_id)
      group2 = create_group(@account, workspace_id: @primary_ws.display_id)
      allow_any_instance_of(ApiAgentsController).to receive(:allowed_to_access?).and_return(true)
      allow_any_instance_of(ApiAgentsController).to receive(:map_workspace_groups_and_roles_helper).and_return(false)
      allow_any_instance_of(User).to receive(:privilege?).and_return(true)
      stub_private_api
      put :map_groups_and_roles_workspace_bulk_update, params: construct_params({  workspace_id: @primary_ws.display_id, user_ids: [user.id], api_agent: { workspace_id: @primary_ws.display_id, member_of: [group1.id, group2.id]} })[:params]
      assert_equal 'Expectation Failed', response.status_message
    ensure
      stub_public_api
    end

    it 'fails with error message upon self role and groups bulk update' do
      current_user = add_agent(@account, {role_ids: [fetch_agent_role.id]}).make_current
      login_as(current_user)
      allow_any_instance_of(ApiAgentsController).to receive(:allowed_to_access?).and_return(true)
      allow_any_instance_of(User).to receive(:privilege?).and_return(true)
      stub_private_api
      role_params = [{ role_id:  Role.find_by(name: SpecConstants::ACCOUNT_ADMIN).id, assignment_scope: 'entire_helpdesk', workspace_id: @primary_ws.display_id }]
      api_params = construct_params({
          workspace_id: @primary_ws.display_id,
          user_ids: [ current_user.id ],
          api_agent: { workspace_id: @primary_ws.display_id, roles: role_params }
      })[:params]
      put :map_groups_and_roles_workspace_bulk_update, params: api_params
      assert_equal 'Expectation Failed', response.status_message
      parsed_response = JSON.parse(response.body)
      expect(parsed_response['errors'][0]).to(
        include({ user_id: current_user.id, message: ErrorConstants::ERROR_MESSAGES[:agent_roles_error] }.stringify_keys)
      )
    ensure
      stub_public_api
    end

    it 'validates all users and fails with error message upon self role and groups bulk update' do
      current_user = add_agent(@account, {role_ids: [fetch_agent_role.id]}).make_current
      user = add_agent(@account, {role_ids: [fetch_agent_role.id]})
      ws = create_workspaces
      login_as(current_user)
      allow_any_instance_of(ApiAgentsController).to receive(:allowed_to_access?).and_return(true)
      allow_any_instance_of(User).to receive(:privilege?).and_return(true)
      stub_private_api
      role_params = [{ role_id:  Role.find_by(name: SpecConstants::AGENT).id, assignment_scope: 'entire_helpdesk', workspace_id: ws.display_id }]
      api_params = construct_params({
        workspace_id: ws.display_id,
        user_ids: [ user.id, current_user.id ],
        api_agent: { workspace_id: ws.display_id, roles: role_params }
      })[:params]
      put :map_groups_and_roles_workspace_bulk_update, params: api_params
      assert_equal 'Expectation Failed', response.status_message
      parsed_response = JSON.parse(response.body)
      expect(parsed_response['errors'][0]).to(
        include({ user_id: current_user.id, message: ErrorConstants::ERROR_MESSAGES[:agent_roles_error] }.stringify_keys)
      )
    ensure
      stub_public_api
    end

    it 'should return the achivement details of user' do
      allow_any_instance_of(ApiAgentsController).to receive(:allowed_to_access?).and_return(true)
      allow_any_instance_of(User).to receive(:privilege?).and_return(true)
      stub_private_api
      test_agent = add_test_agent(@account, role: Role.account_admin_role.id)
      get :achievement_details, params: construct_params({id: test_agent.id})[:params]
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
    ensure
      stub_public_api
    end

    it 'should not allow to add account admin role in workspace level from public api' do
      stub_public_api

      allow_any_instance_of(Workspace).to receive(:current).and_return(@primary_ws)
      agent_role1 = @account.roles.find_by(name: SpecConstants::PROJECT_MANAGER)
      ws_info = {
        workspace_info: [
          {
            workspace_id: @primary_ws.display_id, observer_of: [], member_of: [],
            roles: [
              {role_id: agent_role1.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk']}
            ]
          }
        ]
      }
      user = add_test_esm_agent(@account, ws_info)
      user.workspace_privileges.create(workspace_id: @primary_ws.display_id)
      roles = [{"role_id":  Role.find_by(name: SpecConstants::ACCOUNT_ADMIN).id, "assignment_scope": 'entire_helpdesk', "workspace_id": @primary_ws.display_id}]
      put :map_workspace_roles, params: {id: user.id,  roles: roles, workspace_id: @primary_ws.display_id}, format: :json
      parsed_response = JSON.parse(response.body)
      assert_equal parsed_response['errors'][0]['message'], ErrorConstants::ERROR_MESSAGES[:invalid_play_god_role]
      assert_response 400
    ensure
      stub_private_api
    end

    it 'should not allow to add admin role in it workspace level for ba agent from public api' do
      stub_public_api

      allow_any_instance_of(Workspace).to receive(:current).and_return(@primary_ws)
      agent_role1 = @account.roles.find_by(name: SpecConstants::PROJECT_MANAGER)
      ws_info = {
        workspace_info: [
          {
            workspace_id: @primary_ws.display_id, observer_of: [], member_of: [],
            roles: [
              {role_id: agent_role1.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk']}
            ]
          }
        ],
        license_type: 2
      }
      user = add_test_esm_agent(@account, ws_info)
      user.workspace_privileges.create(workspace_id: @primary_ws.display_id)
      @admin_role1 = create_role(role_type: Role::ROLE_TYPES[:admin], name: Faker::Name.name, privilege_list: %w[manage_department view_department manage_account])
      roles = [{"role_id":  @admin_role1.id, "assignment_scope": 'entire_helpdesk', "workspace_id": @primary_ws.display_id}]
      put :map_workspace_roles, params: {id: user.id,  roles: roles, workspace_id: @primary_ws.display_id}, format: :json
      parsed_response = JSON.parse(response.body)
      assert_equal parsed_response['errors'][0]['message'], ErrorConstants::ERROR_MESSAGES[:ba_in_it_workspace_for_admin_role]
      assert_response 400
    ensure
      stub_private_api
    end

    it 'should allow to add admin role in it workspace level for it agent from public api' do
      stub_public_api

      allow_any_instance_of(Workspace).to receive(:current).and_return(@primary_ws)
      agent_role1 = @account.roles.find_by(name: SpecConstants::PROJECT_MANAGER)
      ws_info = {
        workspace_info: [
          {
            workspace_id: @primary_ws.display_id, observer_of: [], member_of: [],
            roles: [
              {role_id: agent_role1.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk']}
            ]
          }
        ],
        license_type: 1
      }
      user = add_test_esm_agent(@account, ws_info)
      user.workspace_privileges.create(workspace_id: @primary_ws.display_id)
      @admin_role1 = create_role(role_type: Role::ROLE_TYPES[:admin], name: Faker::Name.name, privilege_list: %w[manage_department view_department manage_account])
      roles = [{"role_id":  @admin_role1.id, "assignment_scope": 'entire_helpdesk', "workspace_id": @primary_ws.display_id}]
      put :map_workspace_roles, params: {id: user.id,  roles: roles, workspace_id: @primary_ws.display_id}, format: :json
      assert_response 200
    ensure
      stub_private_api
    end

    it 'should allow to add admin role in non it workspace for ba agent from public api' do
      stub_public_api

      allow_any_instance_of(Workspace).to receive(:current).and_return(@primary_ws)
      hr_workspace = @account.workspaces.create({ name: "HR #{rand(101..200)}", account_id: @account.id,
                                                  state: Workspace::WORKSPACE_STATE[:active], template_type: Workspace::TEMPLATE_TYPE[:hr] })
      agent_role1 = @account.roles.find_by(name: SpecConstants::PROJECT_MANAGER)
      user = add_agent(@account, {role_ids: [agent_role1.id], license_type: 2})
      user.workspace_privileges.create(workspace_id: hr_workspace.display_id)
      @admin_role1 = create_role(role_type: Role::ROLE_TYPES[:admin], name: Faker::Name.name, privilege_list: %w[manage_department view_department manage_account])
      roles = [{"role_id":  @admin_role1.id, "assignment_scope": 'entire_helpdesk', "workspace_id": hr_workspace.display_id}]
      put :map_workspace_roles, params: {id: user.id,  roles: roles, workspace_id: hr_workspace.display_id}, format: :json
      assert_response 200
    ensure
      stub_private_api
    end

    it 'should not allow to add playgod role in non it single workspace mode for ba agent from private api' do
      stub_private_api

      allow_any_instance_of(Workspace).to receive(:current).and_return(@primary_ws)
      additional_settings = @account.account_additional_settings_from_cache.additional_settings.merge({single_workspace_mode: true})
      @account.account_additional_settings.update(additional_settings: additional_settings)
      agent_role1 = create_role({ name: Faker::Name.name, role_type: Role::ROLE_TYPES[:data]})
      hr_workspace = @account.workspaces.create({ name: "HR #{rand(101..200)}", account_id: @account.id,
                                                  state: Workspace::WORKSPACE_STATE[:active], template_type: Workspace::TEMPLATE_TYPE[:hr] })
      user = add_agent(@account, {role_ids: [agent_role1.id], license_type: 2})
      user.workspace_privileges.create(workspace_id: hr_workspace.display_id)
      playgod_role = create_role({ name: Faker::Name.name, privilege_list: ['admin_tasks']})
      roles = [{"role_id":  playgod_role.id, "assignment_scope": 'entire_helpdesk', "workspace_id": hr_workspace.display_id}]
      put :map_workspace_roles, params: {id: user.id,  roles: roles, workspace_id: hr_workspace.display_id}, format: :json
      assert_response 200
    ensure
    end

    it 'should  allow to add non playgod role in non it single workspace mode for ba agent from private api' do
      stub_private_api

      allow_any_instance_of(Workspace).to receive(:current).and_return(@primary_ws)
      allow(Workspace).to receive(:single_workspace_mode).and_return(true)
      hr_workspace = @account.workspaces.create({ name: "HR #{rand(101..200)}", account_id: @account.id,
                                                  state: Workspace::WORKSPACE_STATE[:active], template_type: Workspace::TEMPLATE_TYPE[:hr] })
      agent_role1 = create_role({ name: Faker::Name.name, role_type: Role::ROLE_TYPES[:data]})
      user = add_agent(@account, {role_ids: [agent_role1.id], license_type: 2})
      user.workspace_privileges.create(workspace_id: hr_workspace.display_id)
      playgod_role = create_role({ name: Faker::Name.name, privilege_list: ['manage_tickets']})
      roles = [{"role_id":  playgod_role.id, "assignment_scope": 'entire_helpdesk', "workspace_id": hr_workspace.display_id}]
      put :map_workspace_roles, params: {id: user.id,  roles: roles, workspace_id: hr_workspace.display_id}, format: :json
      assert_response 200
    ensure
    end

    it 'should  allow to add non playgod role in non it single workspace mode for ba agent from private api with mock' do
      stub_private_api

      allow_any_instance_of(Workspace).to receive(:current).and_return(@primary_ws)
      allow_any_instance_of(AgentsHelper).to receive(:non_it_primary_workspace?).and_return(true)
      additional_settings = @account.account_additional_settings_from_cache.additional_settings.merge({single_workspace_mode: true})
      @account.account_additional_settings.update(additional_settings: additional_settings)
      hr_workspace = @account.workspaces.create({ name: "HR #{rand(101..200)}", account_id: @account.id,
                                                  state: Workspace::WORKSPACE_STATE[:active], template_type: Workspace::TEMPLATE_TYPE[:hr] })
      agent_role1 = create_role({ name: Faker::Name.name, role_type: Role::ROLE_TYPES[:data]})
      user = add_agent(@account, {role_ids: [agent_role1.id], license_type: 2})
      user.workspace_privileges.create(workspace_id: hr_workspace.display_id)
      playgod_role = create_role({ name: Faker::Name.name, privilege_list: ['reply_ticket']})
      roles = [{"role_id":  playgod_role.id, "assignment_scope": 'entire_helpdesk', "workspace_id": hr_workspace.display_id}]
      put :map_workspace_roles, params: {id: user.id,  roles: roles, workspace_id: hr_workspace.display_id}, format: :json
      assert_response 200
    ensure
    end

    it 'should  get excluded roles in it workspace mode for ba agent from private api' do
      stub_private_api

      allow_any_instance_of(Workspace).to receive(:current).and_return(@primary_ws)
      agent_role1 = @account.roles.find_by(name: SpecConstants::PROJECT_MANAGER)
      ws_info = {
        workspace_info: [
          {
            workspace_id: @primary_ws.display_id, observer_of: [], member_of: [],
            roles: [
              {role_id: agent_role1.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk']}
            ]
          }
        ],
        license_type: 2
      }
      user = add_test_esm_agent(@account, ws_info)
      user.workspace_privileges.create(workspace_id: @primary_ws.display_id)
      get :get_user_roles_with_scope_of_workspace, params: { id: user.id, workspace_id:  @primary_ws.display_id}, format: :json
      assert_equal JSON.parse(response.body)['excluded_roles'].present?, true
      assert_response 200
    ensure
    end

    it 'should not get excluded roles in it workspace mode for it agent from private api when flag is disabled' do
      stub_private_api

      allow_any_instance_of(Workspace).to receive(:current).and_return(@primary_ws)
      agent_role1 = @account.roles.find_by(name: SpecConstants::PROJECT_MANAGER)
      ws_info = {
        workspace_info: [
          {
            workspace_id: @primary_ws.display_id, observer_of: [], member_of: [],
            roles: [
              {role_id: agent_role1.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk']}
            ]
          }
        ],
        license_type: 1
      }
      user = add_test_esm_agent(@account, ws_info)
      user.workspace_privileges.create(workspace_id: @primary_ws.display_id)
      get :get_user_roles_with_scope_of_workspace, params: { id: user.id, workspace_id:  @primary_ws.display_id}, format: :json
      assert_equal JSON.parse(response.body)['excluded_roles'].present?, false
      assert_response 200
    end

    it 'should not get excluded roles in it workspace mode for it agent from private api when flag is enabled' do
      stub_private_api

      allow_any_instance_of(Workspace).to receive(:current).and_return(@primary_ws)
      agent_role1 = @account.roles.find_by(name: SpecConstants::PROJECT_MANAGER)
      ws_info = {
        workspace_info: [
          {
            workspace_id: @primary_ws.display_id, observer_of: [], member_of: [],
            roles: [
              {role_id: agent_role1.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk']}
            ]
          }
        ],
        license_type: 1
      }
      user = add_test_esm_agent(@account, ws_info)
      user.workspace_privileges.create(workspace_id: @primary_ws.display_id)
      get :get_user_roles_with_scope_of_workspace, params: { id: user.id, workspace_id:  @primary_ws.display_id}, format: :json
      assert_equal JSON.parse(response.body)['excluded_roles'].present?, false
      assert_response 200
    ensure
    end

    it 'should get excluded roles in non it workspace and single workspace mode for ba agent from private api' do
      stub_private_api

      allow_any_instance_of(Workspace).to receive(:current).and_return(@primary_ws)
      allow(Workspace).to receive(:single_workspace_mode).and_return(true)
      additional_settings = @account.account_additional_settings_from_cache.additional_settings.merge({single_workspace_mode: true})
      @account.account_additional_settings.update(additional_settings: additional_settings)
      hr_workspace = @account.workspaces.create({ name: "HR #{rand(101..200)}", account_id: @account.id,
                                               state: Workspace::WORKSPACE_STATE[:active], template_type: Workspace::TEMPLATE_TYPE[:hr] })
      agent_role = @account.roles.find_by(name: SpecConstants::AGENT)
      @account.roles.create(name: 'play_god_role', default: true,
                            privilege_list: ['admin_tasks'])
      user = add_agent(@account, {role_ids: [agent_role.id], license_type: 2})
      get :get_user_roles_with_scope_of_workspace, params: { id: user.id, workspace_id:  hr_workspace.display_id}, format: :json
      assert_equal JSON.parse(response.body)['excluded_roles'].present?, true
      assert_response 200
    ensure
    end

    it 'should not get excluded roles in it workspace and single workspace mode for ba agent from private api' do
      stub_private_api

      allow_any_instance_of(Workspace).to receive(:current).and_return(@primary_ws)
      allow_any_instance_of(Users::Helper).to receive(:ba_in_it_workspace?).and_return(false)
      allow(Workspace).to receive(:single_workspace_mode).and_return(true)
      it_workspace = @account.workspaces.create({ name: "IT #{rand(101..200)}", account_id: @account.id,
                                                  state: Workspace::WORKSPACE_STATE[:active], template_type: Workspace::TEMPLATE_TYPE[:it] })
      agent_role = @account.roles.find_by(name: SpecConstants::AGENT)
      user = add_agent(@account, {role_ids: [agent_role.id], license_type: 2})
      get :get_user_roles_with_scope_of_workspace, params: { id: user.id, workspace_id:  it_workspace.display_id}, format: :json
      assert_equal JSON.parse(response.body)['excluded_roles'].present?, false
      assert_response 200
    ensure
    end

    it 'should get excluded roles in it workspace and single workspace mode for ba agent' do
      stub_private_api

      allow_any_instance_of(Workspace).to receive(:current).and_return(@primary_ws)
      allow(Workspace).to receive(:single_workspace_mode).and_return(true)
      it_workspace = @account.workspaces.create({ name: "IT #{rand(101..200)}", account_id: @account.id,
                                                  state: Workspace::WORKSPACE_STATE[:active], template_type: Workspace::TEMPLATE_TYPE[:it] })
      agent_role = @account.roles.find_by(name: SpecConstants::AGENT)
      user = add_agent(@account, {role_ids: [agent_role.id], license_type: 2})
      get :get_user_roles_with_scope_of_workspace, params: { id: user.id, workspace_id:  it_workspace.display_id}, format: :json
      assert_equal JSON.parse(response.body)['excluded_roles'].present?, true
      assert_response 200
    end

    it 'should not get excluded roles in it workspace for it agent from private api' do
      stub_private_api

      allow_any_instance_of(Workspace).to receive(:current).and_return(@primary_ws)
      agent_role1 = @account.roles.find_by(name: SpecConstants::PROJECT_MANAGER)
      ws_info = {
        workspace_info: [
          {
            workspace_id: @primary_ws.display_id, observer_of: [], member_of: [],
            roles: [
              {role_id: agent_role1.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk']}
            ]
          }
        ],
        license_type: 1
      }
      user = add_test_esm_agent(@account, ws_info)
      user.workspace_privileges.create(workspace_id: @primary_ws.display_id)
      get :get_user_roles_with_scope_of_workspace, params: { id: user.id, workspace_id:  @primary_ws.display_id}, format: :json
      assert_equal JSON.parse(response.body)['excluded_roles'].present?, false
      assert_response 200
    ensure
    end

    it 'should not get excluded roles in non it workspace for ba agent from private api' do
      stub_private_api

      allow_any_instance_of(Workspace).to receive(:current).and_return(@primary_ws)
      hr_workspace = @account.workspaces.create({ name: "HR #{rand(101..200)}", account_id: @account.id,
                                                  state: Workspace::WORKSPACE_STATE[:active], template_type: Workspace::TEMPLATE_TYPE[:hr] })
      agent_role1 = @account.roles.find_by(name: SpecConstants::PROJECT_MANAGER)
      # ws_info = {
      #   workspace_info: [
      #     {
      #       workspace_id: hr_workspace.display_id, observer_of: [], member_of: [],
      #       roles: [
      #         {role_id: agent_role1.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk']}
      #       ]
      #     }
      #   ],
      #   license_type: 2
      # }
      #user = add_test_esm_agent(@account, ws_info)
      user = add_agent(@account, {role_ids: [agent_role1.id], license_type: 2})
      user.workspace_privileges.create(workspace_id: hr_workspace.display_id)
      get :get_user_roles_with_scope_of_workspace, params: { id: user.id, workspace_id:  hr_workspace.display_id}, format: :json
      assert_equal JSON.parse(response.body)['excluded_roles'].present?, false
      assert_response 200
    ensure
    end

    it 'should allow to add account admin role in global workspace level from public api' do
      stub_public_api

      allow_any_instance_of(Workspace).to receive(:current).and_return(@global_ws)
      agent_role1 = @account.roles.find_by(name: SpecConstants::PROJECT_MANAGER)
      ws_info = {
        workspace_info: [
          {
            workspace_id: @primary_ws.display_id, observer_of: [], member_of: [],
            roles: [
              {role_id: agent_role1.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk']}
            ]
          }
        ]
      }
      user = add_test_esm_agent(@account, ws_info)
      user.workspace_privileges.create(workspace_id: @primary_ws.display_id)
      roles = [{"role_id":  Role.find_by(name: SpecConstants::ACCOUNT_ADMIN).id, "assignment_scope": 'entire_helpdesk', "workspace_id": @global_ws.display_id}]
      put :map_workspace_roles, params: {id: user.id,  roles: roles, workspace_id: @global_ws.display_id}, format: :json
      assert_response 200
    ensure
      stub_private_api
    end

    it 'should not throws 500 without roles hash when calling map_workspace_roles' do
      stub_public_api

      allow_any_instance_of(Workspace).to receive(:current).and_return(@global_ws)
      agent_role1 = @account.roles.find_by(name: SpecConstants::PROJECT_MANAGER)
      ws_info = {
        workspace_info: [
          {
            workspace_id: @primary_ws.display_id, observer_of: [], member_of: [],
            roles: [
              {role_id: agent_role1.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk']}
            ]
          }
        ]
      }
      user = add_test_esm_agent(@account, ws_info)
      user.workspace_privileges.create(workspace_id: @primary_ws.display_id)
      put :map_workspace_roles, params: {id: user.id, workspace_id: @global_ws.display_id}, format: :json
      assert_response 400
      parsed_response = JSON.parse(response.body)
      assert_equal parsed_response['errors'][0]['field'], 'roles'
      assert_equal parsed_response['errors'][0]['code'], 'missing_field'
      assert_equal parsed_response['errors'][0]['message'], 'It should be of type Array'
    ensure
      stub_private_api
    end

    it 'should map roles to primary workspace' do

      allow_any_instance_of(User).to receive(:privilege?).and_return(true)
      allow_any_instance_of(ApiAgentsController).to receive(:allowed_to_access?).and_return(true)
      user_email = Faker::Internet.email
      params = {first_name: Faker::Name.name, last_name: Faker::Name.name, job_title: Faker::Name.name, email: user_email, time_zone: 'Chennai', workspace_ids: [@primary_ws.display_id, @new_workspace.display_id], roles: [{ role_id: fetch_agent_role.id, assignment_scope: 'entire_helpdesk', workspace_id: @new_workspace.display_id }, { role_id: fetch_agent_role.id, assignment_scope: 'entire_helpdesk', workspace_id: @primary_ws.display_id}], group_ids: []}
      post :create, params: construct_params({}, params)[:params]
      assert_response 201
      user = Account.current.users.find_by(email: user_email)
      expect(user.abilities.include?(:view_changes)).to be_truthy
    end

    it 'should allow to add groups to agent even ws privileges are associated with archived ws  ' do
      stub_public_api

      allow_any_instance_of(Workspace).to receive(:current).and_return(@primary_ws)
      hr_workspace = @account.workspaces.create({ name: "HR #{rand(101..200)}", account_id: @account.id,
                                                  state: Workspace::WORKSPACE_STATE[:active], template_type: Workspace::TEMPLATE_TYPE[:hr] })
      agent_role1 = @account.roles.find_by(name: SpecConstants::PROJECT_MANAGER)
      @admin_role1 = create_role(role_type: Role::ROLE_TYPES[:admin], name: Faker::Name.name, privilege_list: %w[manage_department view_department manage_account])
      user = add_agent(@account, {role_ids: [agent_role1.id, @admin_role1.id], member_of: [@account.groups.first.id]})
      user.workspace_privileges.create(workspace_id: hr_workspace.display_id)
      create_group_with_agents(@account, {agent_list: [user.id], workspace_id: hr_workspace.display_id})
      hr_workspace.update(state: Workspace::WORKSPACE_STATE[:archived])
      new_group = create_group(@account, workspace_id: @primary_ws.display_id)
      stub_public_api

      put :update, params: {id: user.id, member_of: [new_group.id]}, format: :json
      assert_response 200
    ensure
      stub_private_api
    end

    it 'should allow to add roles to agent even ws privileges are associated with archived ws ' do
      stub_public_api

      allow_any_instance_of(Workspace).to receive(:current).and_return(@primary_ws)
      hr_workspace = @account.workspaces.create({ name: "HR #{rand(101..200)}", account_id: @account.id,
                                                  state: Workspace::WORKSPACE_STATE[:active], template_type: Workspace::TEMPLATE_TYPE[:hr] })
      @admin_role1 = create_role(role_type: Role::ROLE_TYPES[:admin], name: Faker::Name.name, privilege_list: %w[manage_department view_department manage_account])
      user = add_agent(@account, {role_ids: [@admin_role1.id], member_of: [@account.groups.first.id]})
      user.workspace_privileges.create(workspace_id: hr_workspace.display_id)
      create_group_with_agents(@account, {agent_list: [user.id], workspace_id: hr_workspace.display_id})
      hr_workspace.update(state: Workspace::WORKSPACE_STATE[:archived])
      agent_role2 = @account.roles.find_by(name: SpecConstants::PROJECT_MANAGER)
      stub_public_api
      put :update, params: {id: user.id, roles: [{ role_id: agent_role2.id, assignment_scope: 'entire_helpdesk', workspace_id: @primary_ws.display_id }]}, format: :json
      assert_response 200
    ensure
      stub_private_api
    end

    it 'should update agent with blank department names and location name' do
      stub_public_api

      allow_any_instance_of(Workspace).to receive(:current).and_return(@primary_ws)
      admin_role = create_role(role_type: Role::ROLE_TYPES[:admin], name: Faker::Name.name, privilege_list: %w[manage_department view_department manage_account])
      user = add_agent(@account, {role_ids: [admin_role.id]})
      user.workspace_privileges.create(workspace_id: @primary_ws.display_id)
      stub_public_api
      department = @account.departments.first
      put :update, params: {id: user.id, location_name: '', department_names: [department.name]}, format: :json
      assert_response 200
      Itil::DepartmentUser.create(user_id: user.id, department_id: 13)
      put :update, params: {id: user.id, location_name: ''}, format: :json
      assert_response 200
    ensure
      stub_private_api
    end

    it 'skip copilot license check in delegator if the agent already has copilot privilege' do
      stub_public_api
      allow_any_instance_of(Account).to receive(:available_co_pilot_count).and_return(5)
      allow_any_instance_of(Workspace).to receive(:current).and_return(@primary_ws)
      allow_any_instance_of(Workspace).to receive(:default_workspace?).and_return(true)
      allow_any_instance_of(Account).to receive(:freddy_copilot_addon?).and_return(true)
      freddy_role1 = create_role(role_type: Role::ROLE_TYPES[:data], name: Faker::Name.name, privilege_list: %w[ticket_field_suggester ticket_summary_generator ticket_resolution_generator freddy_co_pilot])
      freddy_role2 = create_role(role_type: Role::ROLE_TYPES[:data], name: Faker::Name.name, privilege_list: %w[similar_incident_suggester reply_suggester freddy_co_pilot])
      non_freddy_role = create_role(role_type: Role::ROLE_TYPES[:data], name: Faker::Name.name, privilege_list: %w[view_ci view_releases edit_problems view_itil_change_custom_reports manage_releases])
      admin_role = create_role(role_type: Role::ROLE_TYPES[:admin], name: Faker::Name.name, privilege_list: %w[manage_department view_department manage_account])
      primary_workspace = Workspace.primary_workspace
      test_role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: %w[ticket_field_suggester ticket_summary_generator ticket_resolution_generator freddy_co_pilot])
      ws_info = {
        workspace_info: [
          { workspace_id: primary_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2  }] }
        ]
      }
      user = add_test_esm_agent(@account, ws_info)
      log_in(user)
      stub_public_api
      put :update, params: {id: user.id, roles: [{ role_id: admin_role.id, assignment_scope: 'entire_helpdesk', workspace_id: @primary_ws.display_id }, { role_id: freddy_role2.id, assignment_scope: 'entire_helpdesk', workspace_id: @primary_ws.display_id }, { role_id: non_freddy_role.id, assignment_scope: 'entire_helpdesk', workspace_id: @primary_ws.display_id }]}, format: :json
      assert_response 200
    ensure
      stub_private_api
    end

    it 'assign copilot role if copilot license is not breached' do
      stub_public_api

      allow_any_instance_of(Workspace).to receive(:current).and_return(@primary_ws)
      allow_any_instance_of(Workspace).to receive(:default_workspace?).and_return(true)
      allow_any_instance_of(Account).to receive(:freddy_copilot_addon?).and_return(true)
      allow_any_instance_of(Account).to receive(:available_co_pilot_count).and_return(10)
      allow_any_instance_of(Account).to receive(:freddy_migration_enterprise_addon?).and_return(true)
      freddy_role = create_role(role_type: Role::ROLE_TYPES[:data], name: Faker::Name.name, privilege_list: %w[ticket_field_suggester ticket_summary_generator ticket_resolution_generator similar_incident_suggester reply_suggester freddy_co_pilot])
      non_freddy_role = create_role(role_type: Role::ROLE_TYPES[:data], name: Faker::Name.name, privilege_list: %w[view_ci view_releases edit_problems view_itil_change_custom_reports manage_releases])
      admin_role = create_role(role_type: Role::ROLE_TYPES[:admin], name: Faker::Name.name, privilege_list: %w[manage_department view_department manage_account])
      user = add_agent(@account, {role_ids: [admin_role.id]})
      user.workspace_privileges.create(workspace_id: @primary_ws.display_id)
      stub_public_api
      put :update, params: {id: user.id, roles: [{ role_id: freddy_role.id, assignment_scope: 'entire_helpdesk', workspace_id: @primary_ws.display_id }, { role_id: non_freddy_role.id, assignment_scope: 'entire_helpdesk', workspace_id: @primary_ws.display_id }]}, format: :json
      assert_response 200
    ensure
      stub_private_api
    end

    it 'throw exception if copilot license is breached when assigning copilot role to agent' do
      stub_public_api

      allow_any_instance_of(Workspace).to receive(:current).and_return(@primary_ws)
      allow_any_instance_of(Workspace).to receive(:default_workspace?).and_return(true)
      allow_any_instance_of(Account).to receive(:freddy_copilot_addon?).and_return(true)
      allow_any_instance_of(Account).to receive(:available_co_pilot_count).and_return(0)
      allow_any_instance_of(Account).to receive(:pro_enterprise_migration_addon?).and_return(false)
      freddy_role = create_role(role_type: Role::ROLE_TYPES[:data], name: Faker::Name.name, privilege_list: %w[ticket_field_suggester ticket_summary_generator ticket_resolution_generator similar_incident_suggester reply_suggester freddy_co_pilot])
      non_freddy_role = create_role(role_type: Role::ROLE_TYPES[:data], name: Faker::Name.name, privilege_list: %w[view_ci view_releases edit_problems view_itil_change_custom_reports manage_releases])
      admin_role = create_role(role_type: Role::ROLE_TYPES[:admin], name: Faker::Name.name, privilege_list: %w[manage_department view_department manage_account])
      user = add_agent(@account, {role_ids: [admin_role.id]})
      user.workspace_privileges.create(workspace_id: @primary_ws.display_id)
      stub_public_api
      put :update, params: {id: user.id, roles: [{ role_id: freddy_role.id, assignment_scope: 'entire_helpdesk', workspace_id: @primary_ws.display_id }, { role_id: non_freddy_role.id, assignment_scope: 'entire_helpdesk', workspace_id: @primary_ws.display_id }]}, format: :json
      assert_response 400
      expect(JSON.parse(response.body)["errors"][0]["message"]).to eql(ErrorConstants::ERROR_MESSAGES[:copilot_license_breached])
    ensure
      stub_private_api
    end

    it 'throw exception while creating agent with copilot role if copilot license is breached' do
      allow_any_instance_of(Workspace).to receive(:current).and_return(@primary_ws)
      allow_any_instance_of(Workspace).to receive(:default_workspace?).and_return(true)
      allow_any_instance_of(Account).to receive(:freddy_copilot_addon?).and_return(true)
      allow_any_instance_of(Account).to receive(:available_co_pilot_count).and_return(0)
      allow_any_instance_of(Account).to receive(:freddy_migration_enterprise_addon?).and_return(false)
      allow_any_instance_of(User).to receive(:privilege?).and_return(true)
      allow_any_instance_of(ApiAgentsController).to receive(:allowed_to_access?).and_return(true)
      freddy_role = create_role(role_type: Role::ROLE_TYPES[:data], name: Faker::Name.name, privilege_list: %w[ticket_field_suggester ticket_summary_generator ticket_resolution_generator similar_incident_suggester reply_suggester freddy_co_pilot])
      non_freddy_role = create_role(role_type: Role::ROLE_TYPES[:data], name: Faker::Name.name, privilege_list: %w[view_ci view_releases edit_problems view_itil_change_custom_reports manage_releases])
      stub_public_api
      user_email = Faker::Internet.email
      params = {first_name: Faker::Name.name, last_name: Faker::Name.name, email: user_email, workspace_ids: [@primary_ws.display_id], roles: [{ role_id: freddy_role.id, assignment_scope: 'entire_helpdesk', workspace_id: @primary_ws.display_id }, { role_id: non_freddy_role.id, assignment_scope: 'entire_helpdesk', workspace_id: @primary_ws.display_id }]}
      post :create, params: construct_params({}, params)[:params]
      assert_response 400
    ensure
      stub_private_api
    end

    it 'should map roles to business workspace' do

      allow_any_instance_of(User).to receive(:privilege?).and_return(true)
      allow_any_instance_of(ApiAgentsController).to receive(:allowed_to_access?).and_return(true)
      user_email = Faker::Internet.email
      params = {first_name: Faker::Name.name, last_name: Faker::Name.name, job_title: Faker::Name.name, email: user_email, time_zone: 'Chennai', workspace_ids: [@new_workspace.display_id], roles: [{ role_id: fetch_agent_role.id, assignment_scope: 'entire_helpdesk', workspace_id: @new_workspace.display_id }], group_ids: []}
      post :create, params: construct_params({}, params)[:params]
      assert_response 201
      user = Account.current.users.find_by(email: user_email)
      expect(user.abilities.include?(:view_changes)).to be_falsey
    end

    it 'should map roles to non business workspace' do

      allow_any_instance_of(User).to receive(:privilege?).and_return(true)
      allow_any_instance_of(ApiAgentsController).to receive(:allowed_to_access?).and_return(true)
      user_email = Faker::Internet.email
      params = {first_name: Faker::Name.name, last_name: Faker::Name.name, job_title: Faker::Name.name, email: user_email, time_zone: 'Chennai', workspace_ids: [@primary_ws.display_id], roles: [{ role_id: fetch_agent_role.id, assignment_scope: 'entire_helpdesk', workspace_id: @primary_ws.display_id }], group_ids: []}
      post :create, params: construct_params({}, params)[:params]
      assert_response 201
      user = Account.current.users.find_by(email: user_email)
      expect(user.abilities.include?(:view_changes)).to be_truthy
    end

    it 'should map roles to business workspace and non business workspace' do

      allow_any_instance_of(User).to receive(:privilege?).and_return(true)
      allow_any_instance_of(ApiAgentsController).to receive(:allowed_to_access?).and_return(true)
      user_email = Faker::Internet.email
      params = {first_name: Faker::Name.name, last_name: Faker::Name.name, job_title: Faker::Name.name, email: user_email, time_zone: 'Chennai', workspace_ids: [@primary_ws.display_id, @new_workspace.display_id], roles: [{ role_id: fetch_agent_role.id, assignment_scope: 'entire_helpdesk', workspace_id: @primary_ws.display_id }, { role_id: fetch_agent_role.id, assignment_scope: 'entire_helpdesk', workspace_id: @new_workspace.display_id }], group_ids: []}
      post :create, params: construct_params({}, params)[:params]
      assert_response 201
      user = Account.current.users.find_by(email: user_email)
      result = user.user_ws(:view_changes, false).collect(&:display_id).include?(@primary_ws.display_id)
      expect(result).to be_truthy
    end

    it 'should not map ticket permissions other than view for business agent in IT workspace' do
      stub_business_agent_addon_spec

      allow_any_instance_of(User).to receive(:privilege?).and_return(true)
      allow_any_instance_of(ApiAgentsController).to receive(:allowed_to_access?).and_return(true)
      user_email = Faker::Internet.email
      params = {first_name: Faker::Name.name, last_name: Faker::Name.name, job_title: Faker::Name.name, email: user_email, time_zone: 'Chennai', workspace_ids: [@primary_ws.display_id], roles: [{ role_id: @ticket_role.id, assignment_scope: 'entire_helpdesk', workspace_id: @primary_ws.display_id }], group_ids: [],  license_type: 'business'}
      post :create, params: construct_params({}, params)[:params]
      assert_response 201
      user = Account.current.users.find_by(email: user_email)
      result = Helpdesk::Roles::UNACCESSIBLE_IT_WS_PRIVS_FOR_BUSINESS_AGENT & user.abilities
      expect(result).to be_empty
      expect(user.abilities.include?(:manage_tickets)).to be_truthy
    end

    it 'should not map announcements permissions other than view for business agent in IT workspace' do
      stub_business_agent_addon_spec

      allow_any_instance_of(User).to receive(:privilege?).and_return(true)
      allow_any_instance_of(ApiAgentsController).to receive(:allowed_to_access?).and_return(true)
      user_email = Faker::Internet.email
      params = {first_name: Faker::Name.name, last_name: Faker::Name.name, job_title: Faker::Name.name, email: user_email, time_zone: 'Chennai', workspace_ids: [@primary_ws.display_id], roles: [{ role_id: @ticket_role.id, assignment_scope: 'entire_helpdesk', workspace_id: @primary_ws.display_id }], group_ids: [],  license_type: 'business'}
      post :create, params: construct_params({}, params)[:params]
      assert_response 201
      user = Account.current.users.find_by(email: user_email)
      result = Helpdesk::Roles::UNACCESSIBLE_IT_WS_PRIVS_FOR_BUSINESS_AGENT_NEW & user.abilities
      expect(result).to be_empty
      expect(user.abilities.include?(:publish_solution)).to be_falsey
    end

    it 'should map all ticket permissions for business agent in new_workspace' do
      stub_business_agent_addon_spec

      allow_any_instance_of(User).to receive(:privilege?).and_return(true)
      allow_any_instance_of(ApiAgentsController).to receive(:allowed_to_access?).and_return(true)
      user_email = Faker::Internet.email
      params = {first_name: Faker::Name.name, last_name: Faker::Name.name, job_title: Faker::Name.name, email: user_email, time_zone: 'Chennai', workspace_ids: [@new_workspace.display_id], roles: [{ role_id: @ticket_role.id, assignment_scope: 'entire_helpdesk', workspace_id: @new_workspace.display_id }], group_ids: [],  license_type: 'business'}
      post :create, params: construct_params({}, params)[:params]
      assert_response 201
      user = Account.current.users.find_by(email: user_email)
      result = Helpdesk::Roles::UNACCESSIBLE_IT_WS_PRIVS_FOR_BUSINESS_AGENT & user.abilities
      expect(result).not_to be_empty
    end

    it 'should retain workspace privileges when reactivating agents' do
      primary_ws_id = Workspace.primary_workspace.display_id

      allow_any_instance_of(User).to receive(:privilege?).and_return(true)
      allow_any_instance_of(ApiAgentsController).to receive(:allowed_to_access?).and_return(true)
      user_email = Faker::Internet.email

      params = construct_params({}, {
        first_name: Faker::Name.name, last_name: Faker::Name.name,
        job_title: Faker::Name.name, email: user_email, time_zone: 'Chennai',
        workspace_ids: [@primary_ws.display_id, @new_workspace.display_id],
        roles: [
          { role_id: fetch_agent_role.id, assignment_scope: 'entire_helpdesk', workspace_id: @new_workspace.display_id },
          { role_id: fetch_agent_role.id, assignment_scope: 'entire_helpdesk', workspace_id: primary_ws_id }
        ],
        group_ids: []
      })[:params]
      post :create, params: params

      assert_response 201

      user = Account.current.users.find_by(email: user_email)
      primary_ws_privilege = user.workspace_privileges.find_by(workspace_id: primary_ws_id)
      privileges_adv_before_deactivation = primary_ws_privilege.privileges_adv
      user.deactivate_agent!
      user.reload
      expect(user.deactivated_agent?).to eq(true)

      primary_ws_privilege.reload
      privileges_adv_after_deactivation = primary_ws_privilege.privileges_adv
      expect(privileges_adv_after_deactivation[:gl].to_i).to eq(0)

      user.reload
      user.instance_variable_set('@department_head', nil)
      user.reactivate_agent!
      primary_ws_privilege.reload
      privileges_adv_after_reactivation = primary_ws_privilege.privileges_adv
      expect(privileges_adv_after_reactivation[:gl]).to eq(privileges_adv_before_deactivation[:gl])
    end

    it 'should clear roles when coverting to requester' do
      primary_ws_id = Workspace.primary_workspace.display_id

      allow_any_instance_of(User).to receive(:privilege?).and_return(true)
      allow_any_instance_of(ApiAgentsController).to receive(:allowed_to_access?).and_return(true)
      user_email = Faker::Internet.email

      params = construct_params({}, {
        first_name: Faker::Name.name, last_name: Faker::Name.name,
        job_title: Faker::Name.name, email: user_email, time_zone: 'Chennai',
        workspace_ids: [@primary_ws.display_id, @new_workspace.display_id],
        roles: [
          { role_id: fetch_agent_role.id, assignment_scope: 'entire_helpdesk', workspace_id: @new_workspace.display_id },
          { role_id: fetch_agent_role.id, assignment_scope: 'entire_helpdesk', workspace_id: primary_ws_id }
        ],
        group_ids: []
      })[:params]
      post :create, params: params

      assert_response 201

      user = Account.current.users.find_by(email: user_email)

      put :convert_to_requester, params: { id: user.id }, format: :json

      expect(response).to be_successful
      user.reload
      expect(user.user_roles.empty?).to eq(true)
    end

    it 'validate the ws_privilege central payload when agent is destroyed' do
      Sidekiq::Testing.fake! do
        primary_ws_id = Workspace.primary_workspace.display_id

        allow_any_instance_of(User).to receive(:privilege?).and_return(true)
        allow_any_instance_of(ApiAgentsController).to receive(:allowed_to_access?).and_return(true)
        user_email = Faker::Internet.email

        params = construct_params({}, {
          first_name: Faker::Name.name, last_name: Faker::Name.name,
          job_title: Faker::Name.name, email: user_email, time_zone: 'Chennai',
          workspace_ids: [@primary_ws.display_id, @new_workspace.display_id],
          roles: [
            { role_id: fetch_agent_role.id, assignment_scope: 'entire_helpdesk', workspace_id: @new_workspace.display_id },
            { role_id: fetch_agent_role.id, assignment_scope: 'entire_helpdesk', workspace_id: primary_ws_id }
          ],
          group_ids: []
        })[:params]
        post :create, params: params

        assert_response 201

        user = Account.current.users.find_by(email: user_email)

        put :convert_to_requester, params: { id: user.id }, format: :json

        expect(response).to be_successful

        user.reload
        expect(user.user_roles.empty?).to eq(true)
        job_params = FreshPipe.jobs.select { |x| x['args'][0]['version'] == 2 }
        job_params.each { |x| x.deep_symbolize_keys! }
        ws_central_params = job_params.select { |x| x[:args][0][:params][:class_name] == 'WorkspacePrivilege' }.last[:args][0][:params]
        expect(ws_central_params[:central_properties][:agent_id]).not_to be_nil
      end
    end

    it 'should allow deletion of agent with special character in the dropdown' do

      agent = add_agent(@account, {member_of: [@account.groups.first.id]})
      create_dropdown_field(@account, {label: 'specialchr', choices: ['Choice 1 & Special Character', 'Choice 2 & Special Character']})
      delete :destroy, params: { id: agent.id }, format: :json
      expect(response.status).to eq(200)
      expect(Agent.find_by(id: agent.id)).to be_nil
    end

    it 'should allow reactivate of agent when copilot license is present' do
      allow_any_instance_of(Account).to receive(:available_co_pilot_count).and_return(10)
      allow_any_instance_of(Agent).to receive(:deactivated_agent?).and_return(true)
      allow_any_instance_of(Account).to(receive(:freshid_org_v2_enabled?).and_return(true))
      role_params = { name: Faker::Lorem.name, privilege_list: [:manage_tickets, :freddy_co_pilot, :ticket_summary_generator, :ai_solution_article_generator, :ai_writing_assistant, :reply_suggester, :ticket_field_suggester, :similar_incident_suggester, :ai_freddy_insights] }
      test_role = RoleCreateService.new({role_params: role_params}).call
      ws_info = {workspace_info: [{ workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, observer_of: [], member_of: [], roles: [{ role_id: test_role.id }] }]}
      user = add_test_esm_agent(@account, ws_info)
      user.deactivate_agent!
      user.reload
      put :reactivate, params: { id: user.id }, format: :json
      expect(response.status).to eq(200)
    end

    it 'should allow reactivate of default copilot role agent when copilot license is exhausted' do
      allow_any_instance_of(Account).to receive(:available_co_pilot_count).and_return(0)
      allow_any_instance_of(Agent).to receive(:deactivated_agent?).and_return(true)
      role_params = { name: Itil::RolesConstants::FREDDY_AI_ROLE_NAME, default: true, privilege_list: [:manage_tickets, :freddy_co_pilot, :ticket_summary_generator, :ai_solution_article_generator, :ai_writing_assistant, :reply_suggester, :ticket_field_suggester, :similar_incident_suggester, :ai_freddy_insights] }
      default_role = account.roles.find_by(default: true, name: Itil::RolesConstants::FREDDY_AI_ROLE_NAME)
      default_role = default_role || RoleCreateService.new({role_params: role_params}).call
      ws_info = {workspace_info: [{ workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, observer_of: [], member_of: [], roles: [{ role_id: default_role.id }] }]}
      user = add_test_esm_agent(@account, ws_info)
      user.deactivate_agent!
      user.reload
      put :reactivate, params: { id: user.id }, format: :json
      expect(response.status).to eq(200)
    end

    it 'should not allow reactivation of custom copilot role agent when copilot license is exhausted' do
      allow_any_instance_of(Account).to receive(:available_co_pilot_count).and_return(0)
      allow_any_instance_of(Agent).to receive(:deactivated_agent?).and_return(true)
      role_params = { name: Faker::Lorem.name, privilege_list: [:manage_tickets, :freddy_co_pilot, :ticket_summary_generator, :ai_solution_article_generator, :ai_writing_assistant, :reply_suggester, :ticket_field_suggester, :similar_incident_suggester, :ai_freddy_insights] }
      test_role = RoleCreateService.new({role_params: role_params}).call
      ws_info = {workspace_info: [{ workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, observer_of: [], member_of: [], roles: [{ role_id: test_role.id }] }]}
      user = add_test_esm_agent(@account, ws_info)
      user.deactivate_agent!
      user.reload
      allow_any_instance_of(Account).to receive(:freddy_copilot_addon?).and_return(true)
      put :reactivate, params: { id: user.id }, format: :json
      expect(response.status).to eq(400)
    end

    it 'sole leader of restricted group should not able to be removed' do

      allow_any_instance_of(User).to receive(:privilege?).and_return(true)
      allow_any_instance_of(ApiAgentsController).to receive(:allowed_to_access?).and_return(true)
      @account.features.secret_groups.create
      agent = add_agent(@account, {member_of: [@account.groups.first.id]})
      @item = agent
      restricted_group = create_group_with_agents(@account, {restricted: true, leader_list: [agent.id], agent_list: [agent.id]})
      allow(@item).to receive(:only_leader_groups).and_return(agent.agent.only_leader_groups.map(&:id))
      @controller.instance_variable_set(:@action, 'destroy')
      stub_public_api
      delete :destroy, params: { id: agent.id }, format: :json
      parsed_response = JSON.parse(response.body)
      expect(response.status).to eq(200)
      @account.features.secret_groups.destroy
    end

    it 'sole leader of restricted group should not able to be converted as requester' do

      allow_any_instance_of(User).to receive(:privilege?).and_return(true)
      allow_any_instance_of(ApiAgentsController).to receive(:allowed_to_access?).and_return(true)
      allow_any_instance_of(Account).to receive(:msp_enabled?).and_return(true)
      @account.features.secret_groups.create
      agent = add_agent(@account, {member_of: [@account.groups.first.id]})
      @item = agent
      restricted_group = create_group_with_agents(@account, {restricted: true, leader_list: [agent.id], agent_list: [agent.id]})
      allow(@item).to receive(:only_leader_groups).and_return(agent.agent.only_leader_groups.map(&:id))
      @controller.instance_variable_set(:@action, 'convert_to_requester')
      stub_public_api
      put :convert_to_requester, params: { id: agent.id }, format: :json
      parsed_response = JSON.parse(response.body)
      expect(parsed_response['errors'][0]['message']).to eq("This agent cannot be converted to a contact unless the following groups have other group leaders other than this agent: '#{restricted_group.id}'")
      expect(response.status).to eq(400)
      @account.features.secret_groups.destroy
    end

    it 'should map secret group to member approval pending on user create' do

      allow_any_instance_of(User).to receive(:privilege?).and_return(true)
      allow_any_instance_of(ApiAgentsController).to receive(:allowed_to_access?).and_return(true)
      @account.features.secret_groups.create
      agent = add_agent(@account)
      restricted_group = create_group_with_agents(@account, {restricted: true, approval_required: true, leader_list: [agent.id], agent_list: [agent.id]})
      stub_public_api
      params = {first_name: Faker::Name.name, last_name: Faker::Name.name, job_title: Faker::Name.name, email: Faker::Internet.email, time_zone: 'Chennai', member_of: [restricted_group.id]}
      post :create, params: construct_params({}, params)[:params]
      parsed_response = JSON.parse(response.body)
      expect(parsed_response['agent']['member_of']).to eq([restricted_group.id])
      expect(response.status).to eq(201)
      stub_private_api
      @account.features.secret_groups.destroy
    end

    it 'should map secret group to observer approval pending on user create' do

      allow_any_instance_of(User).to receive(:privilege?).and_return(true)
      allow_any_instance_of(ApiAgentsController).to receive(:allowed_to_access?).and_return(true)
      @account.features.secret_groups.create
      agent = add_agent(@account)
      restricted_group = create_group_with_agents(@account, {restricted: true, approval_required: true, leader_list: [agent.id], agent_list: [agent.id]})
      stub_public_api
      params = {first_name: Faker::Name.name, last_name: Faker::Name.name, job_title: Faker::Name.name, email: Faker::Internet.email, time_zone: 'Chennai', roles: [{ role_id: @ticket_role.id, assignment_scope: 'entire_helpdesk', workspace_id: @primary_ws.display_id }], observer_of: [restricted_group.id]}
      post :create, params: construct_params({}, params)[:params]
      parsed_response = JSON.parse(response.body)
      expect(parsed_response['agent']['observer_of']).to eq([restricted_group.id])
      expect(response.status).to eq(201)
      stub_private_api
      @account.features.secret_groups.destroy
    end

    it 'should map secret group to observer approval pending on user update' do

      allow_any_instance_of(User).to receive(:privilege?).and_return(true)
      allow_any_instance_of(ApiAgentsController).to receive(:allowed_to_access?).and_return(true)
      @account.features.secret_groups.create
      agent1 = add_agent(@account)
      agent2 = add_agent(@account)
      restricted_group1 = create_group_with_agents(@account, {restricted: true, approval_required: true, leader_list: [agent1.id], agent_list: [agent1.id]})
      restricted_group2 = create_group_with_agents(@account, {restricted: true, approval_required: true, leader_list: [agent1.id], agent_list: [agent1.id]})
      stub_public_api
      put :update, params: {id: agent2.id, member_of: [restricted_group1.id, restricted_group2.id]}, format: :json
      parsed_response = JSON.parse(response.body)
      expect(parsed_response['agent']['member_of']).to eq([restricted_group1.id, restricted_group2.id])
      expect(response.status).to eq(200)
      stub_private_api
      @account.features.secret_groups.destroy
    end

    it 'should map secret group to observer approval pending on user update' do

      allow_any_instance_of(User).to receive(:privilege?).and_return(true)
      allow_any_instance_of(ApiAgentsController).to receive(:allowed_to_access?).and_return(true)
      @account.features.secret_groups.create
      agent1 = add_agent(@account)
      agent2 = add_agent(@account)
      restricted_group1 = create_group_with_agents(@account, {restricted: true, approval_required: true, leader_list: [agent1.id], agent_list: [agent1.id], observer_list: [agent2.id]})
      restricted_group2 = create_group_with_agents(@account, {restricted: true, approval_required: true, leader_list: [agent1.id], agent_list: [agent1.id]})
      stub_public_api
      put :update, params: {id: agent2.id, observer_of: [restricted_group1.id, restricted_group2.id]}, format: :json
      parsed_response = JSON.parse(response.body)
      expect(parsed_response['agent']['observer_of']).to eq([restricted_group1.id, restricted_group2.id])
      expect(response.status).to eq(200)
      stub_private_api
      @account.features.secret_groups.destroy
    end

    it 'should map and return resolution_notes_generator privilege with non-IT workspace' do
      allow_any_instance_of(Account).to receive(:freddy_copilot_addon?).and_return(true)
      @hr_workspace = @account.workspaces.create({ name: "HR #{rand(101..200)}", account_id: @account.id,
                                                  state: Workspace::WORKSPACE_STATE[:active], template_type: Workspace::TEMPLATE_TYPE[:hr] })
      @freddy_role = create_role(privilege_list: %w[resolution_notes_generator])
      user = add_agent(@account, {role_ids: [@freddy_role.id]})
      user.workspace_privileges.create(workspace_id: @hr_workspace.display_id)
      expect(@account.users.find(user.id).scoped_abilities[@hr_workspace.display_id][0].include?(:resolution_notes_generator)).to be_falsey
      expect(user.workspace_privileges.find_by(workspace_id: @hr_workspace.display_id).abilities.include?(:resolution_notes_generator)).to be_falsey
      stub_private_api
      put :map_workspace_groups_and_roles, params: construct_params({ id: user.id , member_of: [] , workspace_id: @hr_workspace.display_id, roles: [{role_id:  @freddy_role.id, assignment_scope: 'entire_helpdesk' }]})[:params]
      assert_response 200
      expect(user.workspace_privileges.find_by(workspace_id: @hr_workspace.display_id).abilities.include?(:resolution_notes_generator)).to be_truthy
      expect(@account.users.find(user.id).scoped_abilities[@hr_workspace.display_id][0].include?(:resolution_notes_generator)).to be_truthy
    end

  end

  context 'MSP Cases', account_mode: :msp do
    describe '#get_user_roles_with_scope_of_workspace' do
      let(:workspace1) { create_client }
      let(:workspace2) { create_client }
      let(:agent_data_role1) { create_role({ name: Faker::Name.name, role_type: Role::ROLE_TYPES[:data]}) }
      let(:agent_data_role2) { create_role({ name: Faker::Name.name, role_type: Role::ROLE_TYPES[:data]}) }
      let(:user_role_attributes) do
        [
          { role_id: agent_data_role1.id, workspace_id: workspace1.display_id },
          { role_id: agent_data_role2.id, workspace_id: workspace2.display_id }
        ]
      end
      let(:test_msp_agent) { add_test_agent(@account, { role: agent_data_role1.id, user_roles_attributes: user_role_attributes, workspace_info: [] }) }

      context 'when msp_client_acl flag is on' do
        before do
          allow_any_instance_of(Account).to receive(:msp_client_acl?).and_return(true)
        end

        it 'should return roles from all workspaces when workspace id is not passed' do
          get :get_user_roles_with_scope_of_workspace, params: construct_params({ id: test_msp_agent.id })[:params]
          expect(parsed_response['roles_and_scope'].size).to eq(2)
          expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
        end

        it 'should return the workspace ids as an array inside each role hash' do
          get :get_user_roles_with_scope_of_workspace, params: construct_params({ id: test_msp_agent.id })[:params]
          expect(parsed_response['roles_and_scope'].first['workspace_ids']).to be_an_instance_of(Array)
          expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
        end

        it 'should include the meta information with workspaces in the response' do
          get :get_user_roles_with_scope_of_workspace, params: construct_params({ id: test_msp_agent.id })[:params]
          expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
          expect(parsed_response['meta']).to be_present
        end

        context 'when secret groups are enabled' do
          let(:test_msp_agent2) { add_test_agent(@account) }
          let!(:restricted_group1) { create_group_with_agents(@account, {restricted: true, approval_required: true, leader_list: [test_msp_agent.id], agent_list: [test_msp_agent.id], workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID}) }
          let!(:restricted_group2) { create_group_with_agents(@account, {restricted: true, approval_required: true, leader_list: [test_msp_agent.id], agent_list: [test_msp_agent.id], workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID}) }
          let!(:pending_approval_mapping) { create_approval_mapping_with_approvals(restricted_group1, {actionable_data: test_msp_agent2.id, approval_status: ApprovalModuleMapping::APPROVAL_TOKENS_BY_KEY[0], actionable_method: ApprovalModuleMapping::ACTIONABLE_METHODS_TOKENS_BY_KEY[1], workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID}) }
          let!(:pending_approval_mapping2) { create_approval_mapping_with_approvals(restricted_group2, {actionable_data: test_msp_agent2.id, approval_status: ApprovalModuleMapping::APPROVAL_TOKENS_BY_KEY[0], actionable_method: ApprovalModuleMapping::ACTIONABLE_METHODS_TOKENS_BY_KEY[2], workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID}) }

          before do
            allow_any_instance_of(Account).to receive(:secret_groups_enabled?).and_return(true)
          end

          it 'should return pending approval information' do
            get :get_user_roles_with_scope_of_workspace, params: construct_params({ id: test_msp_agent2.id })[:params]
            expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
            expect(parsed_response['pending_member_groups']).to be_present
            expect(parsed_response['pending_observer_groups']).to be_present
            expect(parsed_response['pending_leader_groups']).to be_present
          end
        end
      end

      context 'when msp_client_acl flag is off' do
        it 'should not include the meta information with workspaces in the response' do
          get :get_user_roles_with_scope_of_workspace, params: construct_params({ id: test_msp_agent.id, workspace_id:  Workspace::PRIMARY_WORKSPACE_DISPLAY_ID })[:params]
          expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
          expect(parsed_response['meta']).not_to be_present
        end
      end
    end

    describe '#map_workspace_groups_and_roles' do
      let(:workspace1) { create_client }
      # Unique names required: create_role returns Role.find_by(name:) when create_new is unset;
      # use "role_#{SecureRandom.hex(6)}" so names always start with a letter and stay unique (no duplicate role_id in API payload).
      let(:agent_role) { create_role(name: "role_#{SecureRandom.hex(6)}", role_type: Role::ROLE_TYPES[:data]) }
      let(:agent_role2) { create_role(name: "role_#{SecureRandom.hex(6)}", role_type: Role::ROLE_TYPES[:data]) }
      let(:admin_role) { create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: [:admin_tasks], role_type: Role::ROLE_TYPES[:admin]) }
      let(:user) { add_test_agent(@account, { role: agent_role.id, user_roles_attributes: [{ role_id: agent_role.id, workspace_id: workspace1.display_id }] }) }
      let(:group1) { create_group(@account, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID) }
      let(:group2) { create_group(@account, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID) }

      context 'when msp_client_acl flag is on' do
        before do
          allow_any_instance_of(Account).to receive(:msp_client_acl?).and_return(true)
          allow(Current).to receive(:private_api?).and_return(true)
        end

        it 'should be successful even when roles are not passed' do
          put :map_workspace_groups_and_roles, params: construct_params({ id: user.id , member_of: [group1.id, group2.id], workspace_id: 1 })[:params]
          expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
        end

        it 'should be successful even when roles are blank' do
          put :map_workspace_groups_and_roles, params: construct_params({ id: user.id , member_of: [group1.id, group2.id], roles: [], workspace_id: 1 })[:params]
          expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
        end

        it 'should throw error when workspace ids are not passed' do
          put :map_workspace_groups_and_roles, params: construct_params({ id: user.id , member_of: [group1.id, group2.id], roles: [{role_id:  agent_role.id, assignment_scope: 'entire_helpdesk'}], workspace_id: 1 })[:params]
          expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
          expect(parsed_response['message']).to eq("Workspace ids not present in roles: #{[agent_role.id]}")
        end

        it 'should throw error when workspace ids is not an array' do
          put :map_workspace_groups_and_roles, params: construct_params({ id: user.id , member_of: [group1.id, group2.id], roles: [{role_id:  agent_role.id, assignment_scope: 'entire_helpdesk', workspace_ids: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}], workspace_id: 1 })[:params]
          expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
          expect(parsed_response['errors'][0]['message']).to eq("{message: :datatype_mismatch_in_roles, role_ids: [#{agent_role.id}], nested_field: :workspace_ids, expected_data_type: \"Array\", code: :datatype_mismatch_in_roles}")
        end

        it 'should be successful with valid params' do
          put :map_workspace_groups_and_roles, params: construct_params({ id: user.id , member_of: [group1.id, group2.id], roles: [{role_id:  agent_role.id, assignment_scope: 'entire_helpdesk', workspace_ids: [Workspace::PRIMARY_WORKSPACE_DISPLAY_ID]}], workspace_id: 1 })[:params]
          expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
        end

        context 'when agent role/group creation fails' do
          before do
            allow_any_instance_of(Agents::MapGroupsAndRoles).to receive(:update_agent).and_raise(StandardError)
          end

          it 'should rescue and rollback the changes' do
            expect do
              put :map_workspace_groups_and_roles, params: construct_params({ id: user.id , member_of: [group1.id, group2.id], roles: [{role_id:  agent_role.id, assignment_scope: 'entire_helpdesk', workspace_ids: [Workspace::PRIMARY_WORKSPACE_DISPLAY_ID]}], workspace_id: 1 })[:params]
            end.to raise_error(ActiveRecord::Rollback)
          end
        end

        context 'when unmapped workspaces are present' do
          it 'should remove those workspaces and add only roles in the given workspace ids' do
            put :map_workspace_groups_and_roles, params: construct_params({ id: user.id , member_of: [group1.id, group2.id],  roles: [{role_id:  agent_role.id, assignment_scope: 'entire_helpdesk', workspace_ids: [Workspace::PRIMARY_WORKSPACE_DISPLAY_ID]}], workspace_id: 1 })[:params]
            expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
            user_roles = user.user_roles.pluck(:workspace_id)
            expect(user_roles).to include(Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
            expect(user_roles).not_to include(workspace1.display_id)
          end

          context 'when global workspace is unmapped' do
            let(:global_ws_id) { Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }
            let!(:global_role) { user.user_roles.create!(role_id: agent_role.id, workspace_id: global_ws_id) }
            let!(:global_ws_privilege) { user.workspace_privileges.find_or_create_by!(workspace_id: global_ws_id) }
            let!(:global_group) { create_group_with_agents(@account, { agent_list: [user.id], workspace_id: global_ws_id }) }

            it 'should keep the global workspace privilege with nullified scope' do
              put :map_workspace_groups_and_roles, params: construct_params({ id: user.id, member_of: [group1.id, group2.id], roles: [{ role_id: agent_role.id, assignment_scope: 'entire_helpdesk', workspace_ids: [workspace1.display_id] }], workspace_id: 1 })[:params]
              expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
              expect(user.user_roles.where(workspace_id: global_ws_id).exists?).to be false
              ag = user.agent_groups.where(workspace_id: global_ws_id)
              expect(ag.exists?).to be true
              expect(ag.pluck(:privileges).uniq).to eq(['0'])
              expect(user.workspace_privileges.where(workspace_id: global_ws_id).exists?).to be true
              expect(user.workspace_privileges.find_by(workspace_id: global_ws_id).privileges_adv).to eq({gl: '0', all_g: '0', spec_g: '0', res: '0'})
            end
          end
        end

        context 'when workspace is removed from only one role' do
          it 'should not unmap the entire workspace' do
            put :map_workspace_groups_and_roles, params: construct_params({ id: user.id , member_of: [group1.id, group2.id],  roles: [{role_id:  agent_role.id, assignment_scope: 'entire_helpdesk', workspace_ids: [Workspace::PRIMARY_WORKSPACE_DISPLAY_ID]}, {role_id:  agent_role2.id, assignment_scope: 'specified_groups', groups: [group1.id], workspace_ids: [workspace1.display_id]}], workspace_id: 1 })[:params]
            expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
            user_roles = user.user_roles.pluck(:workspace_id)
            expect(user_roles).to include(Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, workspace1.display_id)
          end
        end

        context 'when only groups are passed' do
          it 'should assign only groups and remove any user roles if any' do
            put :map_workspace_groups_and_roles, params: construct_params({ id: user.id , member_of: [group1.id, group2.id], roles: [], workspace_id: 1 })[:params]
            expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
            user_roles = user.user_roles.pluck(:workspace_id)
            agent_groups = user.agent_groups.pluck(:group_id)
            expect(user_roles).to be_empty
            expect(agent_groups).to include(group1.id, group2.id)
          end
        end

        context 'when restricted groups are passed in params' do
          let(:restricted_user) { add_test_agent(@account, { role: agent_role.id }) }
          let(:restricted_group) { create_group_with_agents(@account, {restricted: true, approval_required: true, leader_list: [restricted_user.id], agent_list: [restricted_user.id], workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID}) }

          it 'should assign those groups' do
            put :map_workspace_groups_and_roles, params: construct_params({ id: user.id , member_of: [group1.id, restricted_group.id], roles: [{role_id:  agent_role.id, assignment_scope: 'specified_groups', groups: [group1.id, restricted_group.id], workspace_ids: [restricted_group.workspace_id]}], workspace_id: 1 })[:params]
            expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
            agent_groups = user.agent_groups.pluck(:group_id)
            expect(agent_groups).to include(group1.id, restricted_group.id)
          end
        end

        context 'when existing groups not in params are present' do
          let(:new_user) { add_test_agent(@account, { role: agent_role.id }) }
          let!(:group3) { create_group_with_agents(@account, {agent_list: [new_user.id], workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}) }

          it 'should unmap those groups' do
            put :map_workspace_groups_and_roles, params: construct_params({ id: new_user.id , member_of: [group2.id], roles: [{role_id:  agent_role.id, assignment_scope: 'specified_groups', groups: [group2.id], workspace_ids: [Workspace::PRIMARY_WORKSPACE_DISPLAY_ID]}], workspace_id: 1 })[:params]
            expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
            agent_groups = new_user.agent_groups.pluck(:group_id)
            expect(agent_groups).to include(group2.id)
            expect(agent_groups).not_to include(group3.id)
          end

          it 'and member groups are passed - should unmap those previous groups' do
            put :map_workspace_groups_and_roles, params: construct_params({ id: new_user.id , member_of: [group2.id], roles: [{role_id:  agent_role.id, assignment_scope: 'member_groups', workspace_ids: [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]}], workspace_id: 1 })[:params]
            expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
            agent_groups = new_user.agent_groups.pluck(:group_id)
            expect(agent_groups).to include(group2.id)
            expect(agent_groups).not_to include(group3.id)
          end
        end

        context 'when new group ids are passed' do
          let(:group3) { create_group_with_agents(@account, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID) }

          it 'should create new agent group mappings' do
            put :map_workspace_groups_and_roles, params: construct_params({ id: user.id , member_of: [group3.id], roles: [{role_id:  agent_role.id, assignment_scope: 'specified_groups', groups: [group3.id], workspace_ids: [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]}], workspace_id: 1 })[:params]
            expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
            agent_groups = user.agent_groups.pluck(:group_id)
            expect(agent_groups).to include(group3.id)
          end
        end

        context 'when existing group ids are passed' do
          let(:group3) { create_group_with_agents(@account, {agent_list: [user.id], workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID}) }

          it 'should update agent group mappings' do
            put :map_workspace_groups_and_roles, params: construct_params({ id: user.id , member_of: [group3.id], roles: [{role_id:  agent_role.id, assignment_scope: 'specified_groups', groups: [group3.id], workspace_ids: [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]}], workspace_id: 1 })[:params]
            expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
            agent_groups = user.agent_groups.pluck(:group_id)
            expect(agent_groups).to include(group3.id)
          end
        end

        context 'when agent_assignability feature is disabled' do
          before do
            allow_any_instance_of(Account).to receive(:features_included?).and_return(false)
          end

          it 'should not list observer_of in the response' do
            put :map_workspace_groups_and_roles, params: construct_params({ id: user.id , member_of: [group1.id, group2.id], roles: [{role_id:  agent_role.id, assignment_scope: 'entire_helpdesk', workspace_ids: [Workspace::PRIMARY_WORKSPACE_DISPLAY_ID]}], workspace_id: 1 })[:params]
            expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
            expect(parsed_response['observer_of']).to be_nil
          end
        end
      end

      context 'when msp_client_acl flag is off' do
        it 'should throw error when workspace id is not passed' do
          put :map_workspace_groups_and_roles, params: construct_params({ id: user.id , member_of: [group1.id, group2.id], roles: [{role_id:  agent_role.id, assignment_scope: 'entire_helpdesk'}]})[:params]
          expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
          expect(parsed_response).to eq({ 'message' => 'workspace_id is required' })
        end

        it 'should throw error when workspace id is not global' do
          put :map_workspace_groups_and_roles, params: construct_params({ id: user.id , member_of: [group1.id, group2.id], workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, roles: [{role_id:  agent_role.id, assignment_scope: 'entire_helpdesk'}]})[:params]
          expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
          expect(parsed_response['errors'][0]['message']).to eq('Cannot assign a data role to the user for specific workspaces')
        end

        it 'should be successful with valid params' do
          put :map_workspace_groups_and_roles, params: construct_params({ id: user.id , member_of: [group1.id, group2.id], workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, roles: [{role_id: agent_role.id, assignment_scope: 'entire_helpdesk'}]})[:params]
          expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
        end

        it 'should not allow multiple params of same role' do
          put :map_workspace_groups_and_roles, params: construct_params({ id: user.id , member_of: [group1.id, group2.id], workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, roles: [{role_id: agent_role.id, assignment_scope: 'entire_helpdesk'}, {role_id: agent_role.id, assignment_scope: 'specified_groups', groups: [group1.id]}] })[:params]
          expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
          expect(parsed_response['errors'][0]['message']).to eq('role_id must be unique in roles')
        end

        it 'should allow multiple params with different roles' do
          put :map_workspace_groups_and_roles, params: construct_params({ id: user.id , member_of: [group1.id, group2.id], workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, roles: [{role_id: agent_role.id, assignment_scope: 'entire_helpdesk'}, {role_id: agent_role2.id, assignment_scope: 'entire_helpdesk'}] })[:params]
          expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
        end
      end
    end

    describe '#create' do
      let(:client) { create_client(@account) }
      let(:admin_role) do
        create_role(privilege_list: %w[admin_tasks], role_type: Role::ROLE_TYPES[:admin])
      end

      let(:agent_role) do
        create_role(privilege_list: %w[manage_tickets], role_type: Role::ROLE_TYPES[:data])
      end

      let(:role_hash) do
        {
          role_id: agent_role.id,
          assignment_scope: 'entire_helpdesk'
        }
      end

      let(:params) do
        {
          first_name: Faker::Name.name,
          last_name: Faker::Name.name,
          job_title: Faker::Name.name,
          email: Faker::Internet.email,
          time_zone: 'Chennai',
          workspace_ids: [],
          roles: []
        }
      end

      let(:group1) { create_group(@account, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID) }
      let(:group2) { create_group(@account, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID) }

      context 'when msp_client_acl is disabled' do
        context 'when no roles are passed' do
          it 'creates an agent' do
            post :create, params: construct_params({}, params)[:params]
            expect(response).to(have_http_status(:created), http_status_hint(response, :created))
            expect(parsed_response['agent']['roles']).to be_empty
            expect(parsed_response['agent']['member_of']).to be_empty
            expect(parsed_response['agent']['observer_of']).to be_empty
            expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID])
          end

          context 'when member_of groups are passed' do
            before do
              params[:member_of] = [group1.id, group2.id]
            end

            it 'creates an agent' do
              post :create, params: construct_params({}, params)[:params]
              expect(response).to(have_http_status(:created), http_status_hint(response, :created))
              expect(parsed_response['agent']['roles']).to be_empty
              expect(parsed_response['agent']['member_of']).to include(group1.id, group2.id)
              expect(parsed_response['agent']['observer_of']).to be_empty
              expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID])
            end

            context 'when invalid groups are passed' do
              let(:invalid_group_id) { Faker::Number.number(digits: 10) }
              before do
                params[:member_of] = [invalid_group_id]
              end

              it 'renders error' do
                post :create, params: construct_params({}, params)[:params]
                expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                expect(parsed_response['errors'][0]).to include('field' => 'member_of', 'message' => "There are no records matching the ids: '#{invalid_group_id}'", 'code' => 'invalid_value')
              end
            end

            context 'when workspace_ids are passed' do
              before do
                params[:workspace_ids] = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
              end

              it 'creates an agent' do
                post :create, params: construct_params({}, params)[:params]
                expect(response).to(have_http_status(:created), http_status_hint(response, :created))
                expect(parsed_response['agent']['roles']).to be_empty
                expect(parsed_response['agent']['member_of']).to include(group1.id, group2.id)
                expect(parsed_response['agent']['observer_of']).to be_empty
                expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID])
              end

              context 'when invalid workspace_ids are passed' do
                before do
                  params[:workspace_ids] = [client.display_id]
                end

                it 'renders error' do
                  post :create, params: construct_params({}, params)[:params]
                  expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                  expect(parsed_response['errors'][0]).to include('field' => 'workspace_ids', 'message' => 'Cannot assign agent role in specific workspaces', 'code' => 'invalid_value')
                end
              end
            end
          end
        end

        context 'when roles are passed' do
          before do
            params[:roles] = [role_hash]
          end

          context 'when workspace_ids are not passed' do
            it 'renders error' do
              post :create, params: construct_params({}, params)[:params]
              expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
              expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => "Agent not part of the workspace #{Workspace::GLOBAL_WORKSPACE_DISPLAY_ID}", 'code' => 'invalid_value', 'nested_field' => 'roles.workspaces')
            end
          end

          context 'when workspace_ids are passed' do
            before do
              params[:workspace_ids] = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
            end

            it 'creates an agent' do
              post :create, params: construct_params({}, params)[:params]
              expect(response).to(have_http_status(:created), http_status_hint(response, :created))
              expect(parsed_response['agent']['roles']).to eq([{ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }])
              expect(parsed_response['agent']['member_of']).to be_empty
              expect(parsed_response['agent']['observer_of']).to be_empty
              expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID])
            end

            context 'when groups are passed' do
              before do
                params[:member_of] = [group1.id, group2.id]
              end

              it 'creates an agent' do
                post :create, params: construct_params({}, params)[:params]
                expect(response).to(have_http_status(:created), http_status_hint(response, :created))
                expect(parsed_response['agent']['roles']).to eq([{ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }])
                expect(parsed_response['agent']['member_of']).to include(group1.id, group2.id)
                expect(parsed_response['agent']['observer_of']).to be_empty
                expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID])
              end

              context 'when workspace_id is passed in role hash' do
                before do
                  role_hash[:workspace_id] = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
                end

                it 'creates an agent' do
                  post :create, params: construct_params({}, params)[:params]
                  expect(response).to(have_http_status(:created), http_status_hint(response, :created))
                  expect(parsed_response['agent']['roles']).to eq([{ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }])
                  expect(parsed_response['agent']['member_of']).to include(group1.id, group2.id)
                  expect(parsed_response['agent']['observer_of']).to be_empty
                  expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID])
                end

                context 'when invalid workspace_id is passed in role hash' do
                  before do
                    role_hash[:workspace_id] = client.display_id
                  end

                  it 'renders error' do
                    post :create, params: construct_params({}, params)[:params]
                    expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                    expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => "Agent not part of the workspace #{client.display_id}", 'code' => 'invalid_value', 'nested_field' => 'roles.workspaces')
                  end
                end
              end

              context 'when multiple roles are passed' do
                let(:agent_role2) do
                  create_role(privilege_list: %w[manage_tickets], role_type: Role::ROLE_TYPES[:data])
                end

                let(:role_hash2) do
                  {
                    role_id: agent_role2.id,
                    assignment_scope: 'entire_helpdesk'
                  }
                end

                before do
                  params[:roles] = [role_hash, role_hash2]
                end

                it 'creates an agent' do
                  post :create, params: construct_params({}, params)[:params]
                  expect(response).to(have_http_status(:created), http_status_hint(response, :created))
                  expect(parsed_response['agent']['roles']).to eq([{ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }, { 'role_id' => agent_role2.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }])
                  expect(parsed_response['agent']['member_of']).to include(group1.id, group2.id)
                  expect(parsed_response['agent']['observer_of']).to be_empty
                  expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID])
                end

                context 'when workspace_id is passed in role hash' do
                  before do
                    role_hash[:workspace_id] = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
                    role_hash2[:workspace_id] = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
                  end

                  it 'creates an agent' do
                    post :create, params: construct_params({}, params)[:params]
                    expect(response).to(have_http_status(:created), http_status_hint(response, :created))
                    expect(parsed_response['agent']['roles']).to eq([{ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }, { 'role_id' => agent_role2.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }])
                    expect(parsed_response['agent']['member_of']).to include(group1.id, group2.id)
                    expect(parsed_response['agent']['observer_of']).to be_empty
                    expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID])
                  end

                  context 'when role scope is member_groups' do
                    before do
                      role_hash[:assignment_scope] = 'member_groups'
                      role_hash2[:assignment_scope] = 'member_groups'
                    end

                    it 'creates an agent' do
                      post :create, params: construct_params({}, params)[:params]
                      expect(response).to(have_http_status(:created), http_status_hint(response, :created))
                      expect(parsed_response['agent']['roles']).to eq([{ 'role_id' => agent_role.id, 'assignment_scope' => 'member_groups', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }, { 'role_id' => agent_role2.id, 'assignment_scope' => 'member_groups', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }])
                      expect(parsed_response['agent']['member_of']).to include(group1.id, group2.id)
                      expect(parsed_response['agent']['observer_of']).to be_empty
                      expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID])
                    end
                  end

                  context 'when role scope is specified_groups' do
                    before do
                      role_hash[:assignment_scope] = 'specified_groups'
                      role_hash2[:assignment_scope] = 'specified_groups'
                    end

                    context 'when groups are not passed' do
                      it 'renders error' do
                        post :create, params: construct_params({}, params)[:params]
                        expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                        expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => '{message: :groups_mandatory_for_assignment_scope, code: :missing_field, nested_field: :groups}', 'code' => 'invalid_value')
                      end
                    end

                    context 'when groups are passed' do
                      context 'when groups are empty' do
                        before do
                          role_hash[:groups] = []
                          role_hash2[:groups] = []
                        end

                        it 'renders error' do
                          post :create, params: construct_params({}, params)[:params]
                          expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                          expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => '{message: :blank, nested_field: :groups}', 'code' => 'invalid_value')
                        end
                      end

                      context 'when groups are not empty' do
                        before do
                          role_hash[:groups] = [group1.id]
                          role_hash2[:groups] = [group2.id]
                        end

                        it 'creates an agent' do
                          post :create, params: construct_params({}, params)[:params]
                          expect(response).to(have_http_status(:created), http_status_hint(response, :created))
                          expect(parsed_response['agent']['roles']).to eq([{ 'role_id' => agent_role.id, 'assignment_scope' => 'specified_groups', 'groups' => [group1.id], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }, { 'role_id' => agent_role2.id, 'assignment_scope' => 'specified_groups', 'groups' => [group2.id], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }])
                          expect(parsed_response['agent']['member_of']).to include(group1.id, group2.id)
                          expect(parsed_response['agent']['observer_of']).to be_empty
                          expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID])
                        end

                        context 'when member_of does not have the groups' do
                          before do
                            params[:member_of] = [group1.id]
                            role_hash[:groups] = [group1.id]
                            role_hash2[:groups] = [group2.id]
                          end

                          it 'renders error' do
                            post :create, params: construct_params({}, params)[:params]
                            expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                            expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => 'Cannot assign roles to groups the agent is not a member of', 'code' => 'invalid_value', 'nested_field' => 'roles.groups')
                          end
                        end

                        context 'when admin role is passed' do
                          before do
                            role_hash[:role_id] = admin_role.id
                          end

                          it 'renders error' do
                            post :create, params: construct_params({}, params)[:params]
                            expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                            expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => 'Admin roles can only have assignment scope as entire_helpdesk.', 'code' => 'invalid_value', 'nested_field' => 'roles.role_id')
                          end
                        end

                        context 'when invalid groups are passed' do
                          let(:invalid_group_id) { Faker::Number.number(digits: 10) }
                          before do
                            role_hash[:groups] = [invalid_group_id]
                            role_hash2[:groups] = [invalid_group_id]
                          end

                          it 'renders error' do
                            post :create, params: construct_params({}, params)[:params]
                            expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                            expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => "There are no records matching the ids: '#{invalid_group_id}'", 'code' => 'invalid_value', 'nested_field' => 'roles.groups')
                          end
                        end
                      end
                    end
                  end

                  context 'when invalid workspace_id is passed in role hash' do
                    before do
                      role_hash[:workspace_id] = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
                      role_hash2[:workspace_id] = client.display_id
                    end

                    it 'renders error' do
                      post :create, params: construct_params({}, params)[:params]
                      expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                      expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => "Agent not part of the workspace #{client.display_id}", 'code' => 'invalid_value', 'nested_field' => 'roles.workspaces')
                    end
                  end
                end
              end
            end
          end
        end
      end

      context 'when msp_client_acl is enabled' do
        before do
          @account.enable_msp_client_acl!
        end

        after do
          @account.clear_msp_client_acl!
        end

        context 'when groups are not passed' do
          context 'when roles are not passed' do
            it 'creates an agent' do
              post :create, params: construct_params({}, params)[:params]
              expect(response).to(have_http_status(:created), http_status_hint(response, :created))
              expect(parsed_response['agent']['roles']).to be_empty
              expect(parsed_response['agent']['member_of']).to be_empty
              expect(parsed_response['agent']['observer_of']).to be_empty
              expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID])
            end
          end
        end

        context 'when groups are passed' do
          before do
            params[:member_of] = [group1.id, group2.id]
          end

          context 'when roles are not passed' do
            it 'creates an agent' do
              post :create, params: construct_params({}, params)[:params]
              expect(response).to(have_http_status(:created), http_status_hint(response, :created))
              expect(parsed_response['agent']['roles']).to be_empty
              expect(parsed_response['agent']['member_of']).to include(group1.id, group2.id)
              expect(parsed_response['agent']['observer_of']).to be_empty
              expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID])
            end

            context 'when workspace_ids are passed' do
              before do
                params[:workspace_ids] = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
              end

              it 'creates an agent' do
                post :create, params: construct_params({}, params)[:params]
                expect(response).to(have_http_status(:created), http_status_hint(response, :created))
                expect(parsed_response['agent']['roles']).to be_empty
                expect(parsed_response['agent']['member_of']).to include(group1.id, group2.id)
                expect(parsed_response['agent']['observer_of']).to be_empty
                expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID])
              end

              context 'when multiple workspace_ids are passed' do
                before do
                  params[:workspace_ids] = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id]
                end

                it 'renders error' do
                  post :create, params: construct_params({}, params)[:params]
                  expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                  expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => "Agent not part of the workspaces [#{client.display_id}]", 'code' => 'invalid_value', 'nested_field' => 'roles.workspaces')
                end
              end
            end
          end

          context 'when roles are passed' do
            before do
              params[:roles] = [role_hash]
            end

            context 'when both workspace_id and workspace_ids are not passed in role hash' do
              it 'renders error' do
                post :create, params: construct_params({}, params)[:params]
                expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => 'Request must contain either workspace_id or workspace_ids', 'code' => 'invalid_value')
              end
            end

            context 'when workspace_id is passed in role hash' do
              context 'when workspace_id is the global workspace id' do
                before do
                  role_hash[:workspace_id] = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
                end

                it 'creates an agent' do
                  post :create, params: construct_params({}, params)[:params]
                  expect(response).to(have_http_status(:created), http_status_hint(response, :created))
                  expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                  expect(parsed_response['agent']['member_of']).to include(group1.id, group2.id)
                  expect(parsed_response['agent']['observer_of']).to be_empty
                  expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID])
                end

                context 'when msp_roles_ws_id_deprecation is enabled' do
                  before do
                    @account.enable_msp_roles_ws_id_deprecation!
                  end

                  after do
                    @account.clear_msp_roles_ws_id_deprecation!
                  end

                  it 'creates an agent' do
                    post :create, params: construct_params({}, params)[:params]
                    expect(response).to(have_http_status(:created), http_status_hint(response, :created))
                    expect(parsed_response['agent']['roles']).to eq([{ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_ids' => [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID] }])
                    expect(parsed_response['agent']['member_of']).to include(group1.id, group2.id)
                    expect(parsed_response['agent']['observer_of']).to be_empty
                    expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID])
                  end
                end
              end

              context 'when workspace_id is not the global workspace id' do
                before do
                  role_hash[:workspace_id] = client.display_id
                end

                it 'renders error' do
                  post :create, params: construct_params({}, params)[:params]
                  expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                  expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => "Agent not part of the workspaces [#{client.display_id}]", 'code' => 'invalid_value', 'nested_field' => 'roles.workspaces')
                end
              end
            end

            context 'when workspace_ids are passed in role hash' do
              context 'when workspace_ids are the global workspace id' do
                before do
                  role_hash[:workspace_ids] = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
                end

                it 'creates an agent' do
                  post :create, params: construct_params({}, params)[:params]
                  expect(response).to(have_http_status(:created), http_status_hint(response, :created))
                  expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                  expect(parsed_response['agent']['member_of']).to include(group1.id, group2.id)
                  expect(parsed_response['agent']['observer_of']).to be_empty
                  expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID])
                end

                context 'when msp_roles_ws_id_deprecation is enabled' do
                  before do
                    @account.enable_msp_roles_ws_id_deprecation!
                  end

                  after do
                    @account.clear_msp_roles_ws_id_deprecation!
                  end

                  it 'creates an agent' do
                    post :create, params: construct_params({}, params)[:params]
                    expect(response).to(have_http_status(:created), http_status_hint(response, :created))
                    expect(parsed_response['agent']['roles']).to eq([{ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_ids' => [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID] }])
                    expect(parsed_response['agent']['member_of']).to include(group1.id, group2.id)
                    expect(parsed_response['agent']['observer_of']).to be_empty
                    expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID])
                  end
                end
              end

              context 'when workspace_ids are not the global workspace id' do
                before do
                  role_hash[:workspace_ids] = [client.display_id]
                end

                it 'renders error' do
                  post :create, params: construct_params({}, params)[:params]
                  expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                  expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => "Agent not part of the workspaces [#{client.display_id}]", 'code' => 'invalid_value', 'nested_field' => 'roles.workspaces')
                end
              end

              context 'when both global workspace id and non global workspace id are passed' do
                before do
                  role_hash[:workspace_ids] = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id]
                end

                it 'renders error' do
                  post :create, params: construct_params({}, params)[:params]
                  expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                  expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => "Roles cannot be assigned to global workspace and specific workspaces simultaneously. Invalid role_ids: [#{agent_role.id}]", 'code' => 'invalid_value', 'nested_field' => 'roles.workspace_ids')
                end
              end
            end

            context 'when both workspace_id and workspace_ids are passed in role hash' do
              before do
                role_hash[:workspace_id] = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
                role_hash[:workspace_ids] = [client.display_id]
              end

              it 'renders error' do
                post :create, params: construct_params({}, params)[:params]
                expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => 'Request must contain either workspace_id or workspace_ids', 'code' => 'invalid_value')
              end
            end
          end

          context 'when multiple roles are passed' do
            let(:agent_role2) do
              create_role(privilege_list: %w[manage_tickets], role_type: Role::ROLE_TYPES[:data])
            end

            let(:role_hash2) do
              {
                role_id: agent_role2.id,
                assignment_scope: 'entire_helpdesk'
              }
            end

            before do
              params[:roles] = [role_hash, role_hash2]
            end

            context 'when workspace_id is passed in role hash' do
              context 'when global workspace id is passed in workspace_ids' do
                before do
                  params[:workspace_ids] = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
                end

                context 'when workspace_id is the global workspace id' do
                  before do
                    role_hash[:workspace_id] = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
                    role_hash2[:workspace_id] = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
                  end

                  it 'creates an agent' do
                    post :create, params: construct_params({}, params)[:params]
                    expect(response).to(have_http_status(:created), http_status_hint(response, :created))
                    expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                    expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                    expect(parsed_response['agent']['member_of']).to include(group1.id, group2.id)
                    expect(parsed_response['agent']['observer_of']).to be_empty
                    expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID])
                  end

                  context 'when msp_roles_ws_id_deprecation is enabled' do
                    before do
                      @account.enable_msp_roles_ws_id_deprecation!
                    end

                    after do
                      @account.clear_msp_roles_ws_id_deprecation!
                    end

                    it 'creates an agent' do
                      post :create, params: construct_params({}, params)[:params]
                      expect(response).to(have_http_status(:created), http_status_hint(response, :created))
                      expect(parsed_response['agent']['roles']).to eq([{ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_ids' => [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID] }, { 'role_id' => agent_role2.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_ids' => [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID] }])
                      expect(parsed_response['agent']['member_of']).to include(group1.id, group2.id)
                      expect(parsed_response['agent']['observer_of']).to be_empty
                      expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID])
                    end
                  end
                end

                context 'when workspace_id is not the global workspace id' do
                  before do
                    params[:workspace_ids] = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
                    role_hash[:workspace_id] = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
                    role_hash2[:workspace_id] = client.display_id
                  end

                  it 'renders error' do
                    post :create, params: construct_params({}, params)[:params]
                    expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                    expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => "Agent not part of the workspaces [#{client.display_id}]", 'code' => 'invalid_value', 'nested_field' => 'roles.workspaces')
                  end
                end
              end

              context 'when proper workspace_ids are passed' do
                before do
                  params[:workspace_ids] = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id]
                  role_hash[:workspace_id] = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
                  role_hash2[:workspace_id] = client.display_id
                end

                it 'creates an agent' do
                  post :create, params: construct_params({}, params)[:params]
                  expect(response).to(have_http_status(:created), http_status_hint(response, :created))
                  expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                  expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client.display_id })
                  expect(parsed_response['agent']['member_of']).to include(group1.id, group2.id)
                  expect(parsed_response['agent']['observer_of']).to be_empty
                  expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id])
                end

                context 'when msp_roles_ws_id_deprecation is enabled' do
                  before do
                    @account.enable_msp_roles_ws_id_deprecation!
                  end

                  after do
                    @account.clear_msp_roles_ws_id_deprecation!
                  end

                  it 'creates an agent' do
                    post :create, params: construct_params({}, params)[:params]
                    expect(response).to(have_http_status(:created), http_status_hint(response, :created))
                    expect(parsed_response['agent']['roles']).to eq([{ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_ids' => [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID] }, { 'role_id' => agent_role2.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_ids' => [client.display_id] }])
                    expect(parsed_response['agent']['member_of']).to include(group1.id, group2.id)
                    expect(parsed_response['agent']['observer_of']).to be_empty
                    expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id])
                  end
                end

                context 'when roles does not have given workspace_ids' do
                  before do
                    role_hash[:workspace_id] = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
                    role_hash2[:workspace_id] = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
                  end

                  it 'renders error' do
                    post :create, params: construct_params({}, params)[:params]
                    expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                    expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => "Agent not part of the workspaces [#{client.display_id}]", 'code' => 'invalid_value', 'nested_field' => 'roles.workspaces')
                  end
                end
              end

              context 'when scope is member_groups' do
                before do
                  role_hash[:assignment_scope] = 'member_groups'
                  role_hash2[:assignment_scope] = 'member_groups'
                  role_hash[:workspace_id] = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
                  role_hash2[:workspace_id] = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
                  params[:workspace_ids] = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
                end

                it 'creates an agent' do
                  post :create, params: construct_params({}, params)[:params]
                  expect(response).to(have_http_status(:created), http_status_hint(response, :created))
                  expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'member_groups', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                  expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'member_groups', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                  expect(parsed_response['agent']['member_of']).to include(group1.id, group2.id)
                  expect(parsed_response['agent']['observer_of']).to be_empty
                  expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID])
                end

                context 'when msp_roles_ws_id_deprecation is enabled' do
                  before do
                    @account.enable_msp_roles_ws_id_deprecation!
                  end

                  after do
                    @account.clear_msp_roles_ws_id_deprecation!
                  end

                  it 'creates an agent' do
                    post :create, params: construct_params({}, params)[:params]
                    expect(response).to(have_http_status(:created), http_status_hint(response, :created))
                    expect(parsed_response['agent']['roles']).to eq([{ 'role_id' => agent_role.id, 'assignment_scope' => 'member_groups', 'groups' => [], 'workspace_ids' => [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID] }, { 'role_id' => agent_role2.id, 'assignment_scope' => 'member_groups', 'groups' => [], 'workspace_ids' => [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID] }])
                    expect(parsed_response['agent']['member_of']).to include(group1.id, group2.id)
                    expect(parsed_response['agent']['observer_of']).to be_empty
                    expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID])
                  end
                end

                context 'when admin role is passed' do
                  before do
                    role_hash[:role_id] = admin_role.id
                  end

                  it 'renders error' do
                    post :create, params: construct_params({}, params)[:params]
                    expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                    expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => 'Admin roles can only have assignment scope as entire_helpdesk.', 'code' => 'invalid_value', 'nested_field' => 'roles.role_id')
                  end
                end
              end

              context 'when scope is specified_groups' do
                before do
                  role_hash[:assignment_scope] = 'specified_groups'
                  role_hash2[:assignment_scope] = 'specified_groups'
                  role_hash[:workspace_id] = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
                  role_hash2[:workspace_id] = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
                  params[:workspace_ids] = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
                end

                context 'when groups are not passed' do
                  it 'renders error' do
                    post :create, params: construct_params({}, params)[:params]
                    expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                    expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => '{message: :groups_mandatory_for_assignment_scope, code: :missing_field, nested_field: :groups}', 'code' => 'invalid_value')
                  end
                end

                context 'when groups are passed' do
                  context 'when groups are empty' do
                    before do
                      role_hash[:groups] = []
                      role_hash2[:groups] = []
                    end

                    it 'renders error' do
                      post :create, params: construct_params({}, params)[:params]
                      expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                      expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => '{message: :blank, nested_field: :groups}', 'code' => 'invalid_value')
                    end
                  end

                  context 'when groups are not empty' do
                    before do
                      role_hash[:groups] = [group1.id, group2.id]
                      role_hash2[:groups] = [group1.id, group2.id]
                    end

                    it 'creates an agent' do
                      post :create, params: construct_params({}, params)[:params]
                      expect(response).to(have_http_status(:created), http_status_hint(response, :created))
                      expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'specified_groups', 'groups' => [group1.id, group2.id], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                      expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'specified_groups', 'groups' => [group1.id, group2.id], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                      expect(parsed_response['agent']['member_of']).to include(group1.id, group2.id)
                      expect(parsed_response['agent']['observer_of']).to be_empty
                      expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID])
                    end

                    context 'when msp_roles_ws_id_deprecation is enabled' do
                      before do
                        @account.enable_msp_roles_ws_id_deprecation!
                      end

                      after do
                        @account.clear_msp_roles_ws_id_deprecation!
                      end

                      it 'creates an agent' do
                        post :create, params: construct_params({}, params)[:params]
                        expect(response).to(have_http_status(:created), http_status_hint(response, :created))
                        expect(parsed_response['agent']['roles']).to eq([{ 'role_id' => agent_role.id, 'assignment_scope' => 'specified_groups', 'groups' => [group1.id, group2.id], 'workspace_ids' => [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID] }, { 'role_id' => agent_role2.id, 'assignment_scope' => 'specified_groups', 'groups' => [group1.id, group2.id], 'workspace_ids' => [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID] }])
                        expect(parsed_response['agent']['member_of']).to include(group1.id, group2.id)
                        expect(parsed_response['agent']['observer_of']).to be_empty
                        expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID])
                      end
                    end

                    context 'when admin role is passed' do
                      before do
                        role_hash[:role_id] = admin_role.id
                      end

                      it 'renders error' do
                        post :create, params: construct_params({}, params)[:params]
                        expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                        expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => 'Admin roles can only have assignment scope as entire_helpdesk.', 'code' => 'invalid_value', 'nested_field' => 'roles.role_id')
                      end
                    end

                    context 'when member_of does not have the groups' do
                      before do
                        params[:member_of] = [group1.id]
                        role_hash[:groups] = [group1.id]
                        role_hash2[:groups] = [group2.id]
                      end

                      it 'renders error' do
                        post :create, params: construct_params({}, params)[:params]
                        expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                        expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => 'Cannot assign roles to groups the agent is not a member of', 'code' => 'invalid_value', 'nested_field' => 'roles.groups')
                      end
                    end
                  end
                end
              end
            end

            context 'when workspace_ids are passed in role hash' do
              context 'when global workspace id is passed in workspace_ids' do
                before do
                  params[:workspace_ids] = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
                  role_hash[:workspace_ids] = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
                  role_hash2[:workspace_ids] = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
                end

                it 'creates an agent' do
                  post :create, params: construct_params({}, params)[:params]
                  expect(response).to(have_http_status(:created), http_status_hint(response, :created))
                  expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                  expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                  expect(parsed_response['agent']['member_of']).to include(group1.id, group2.id)
                  expect(parsed_response['agent']['observer_of']).to be_empty
                  expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID])
                end

                context 'when msp_roles_ws_id_deprecation is enabled' do
                  before do
                    @account.enable_msp_roles_ws_id_deprecation!
                  end

                  after do
                    @account.clear_msp_roles_ws_id_deprecation!
                  end

                  it 'creates an agent' do
                    post :create, params: construct_params({}, params)[:params]
                    expect(response).to(have_http_status(:created), http_status_hint(response, :created))
                    expect(parsed_response['agent']['roles']).to eq([{ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_ids' => [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID] }, { 'role_id' => agent_role2.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_ids' => [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID] }])
                    expect(parsed_response['agent']['member_of']).to include(group1.id, group2.id)
                    expect(parsed_response['agent']['observer_of']).to be_empty
                    expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID])
                  end
                end

                context 'when workspace_ids are not the global workspace id' do
                  before do
                    params[:workspace_ids] = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
                    role_hash[:workspace_ids] = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
                    role_hash2[:workspace_ids] = [client.display_id]
                  end

                  it 'renders error' do
                    post :create, params: construct_params({}, params)[:params]
                    expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                    expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => "Agent not part of the workspaces [#{client.display_id}]", 'code' => 'invalid_value', 'nested_field' => 'roles.workspaces')
                  end
                end
              end

              context 'when proper workspace_ids are passed' do
                before do
                  params[:workspace_ids] = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id]
                  role_hash[:workspace_ids] = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
                  role_hash2[:workspace_ids] = [client.display_id]
                end

                it 'creates an agent' do
                  post :create, params: construct_params({}, params)[:params]
                  expect(response).to(have_http_status(:created), http_status_hint(response, :created))
                  expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                  expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client.display_id })
                  expect(parsed_response['agent']['member_of']).to include(group1.id, group2.id)
                  expect(parsed_response['agent']['observer_of']).to be_empty
                  expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id])
                end

                context 'when msp_roles_ws_id_deprecation is enabled' do
                  before do
                    @account.enable_msp_roles_ws_id_deprecation!
                  end

                  after do
                    @account.clear_msp_roles_ws_id_deprecation!
                  end

                  it 'creates an agent' do
                    post :create, params: construct_params({}, params)[:params]
                    expect(response).to(have_http_status(:created), http_status_hint(response, :created))
                    expect(parsed_response['agent']['roles']).to eq([{ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_ids' => [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID] }, { 'role_id' => agent_role2.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_ids' => [client.display_id] }])
                    expect(parsed_response['agent']['member_of']).to include(group1.id, group2.id)
                    expect(parsed_response['agent']['observer_of']).to be_empty
                    expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id])
                  end
                end

                context 'when roles does not have given workspace_ids' do
                  before do
                    role_hash[:workspace_ids] = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
                    role_hash2[:workspace_ids] = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
                  end

                  it 'renders error' do
                    post :create, params: construct_params({}, params)[:params]
                    expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                    expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => "Agent not part of the workspaces [#{client.display_id}]", 'code' => 'invalid_value', 'nested_field' => 'roles.workspaces')
                  end
                end
              end

              context 'when scope is member_groups' do
                before do
                  role_hash[:assignment_scope] = 'member_groups'
                  role_hash2[:assignment_scope] = 'member_groups'
                  role_hash[:workspace_ids] = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
                  role_hash2[:workspace_ids] = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
                  params[:workspace_ids] = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
                end

                it 'creates an agent' do
                  post :create, params: construct_params({}, params)[:params]
                  expect(response).to(have_http_status(:created), http_status_hint(response, :created))
                  expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'member_groups', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                  expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'member_groups', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                  expect(parsed_response['agent']['member_of']).to include(group1.id, group2.id)
                  expect(parsed_response['agent']['observer_of']).to be_empty
                  expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID])
                end

                context 'when msp_roles_ws_id_deprecation is enabled' do
                  before do
                    @account.enable_msp_roles_ws_id_deprecation!
                  end

                  after do
                    @account.clear_msp_roles_ws_id_deprecation!
                  end

                  it 'creates an agent' do
                    post :create, params: construct_params({}, params)[:params]
                    expect(response).to(have_http_status(:created), http_status_hint(response, :created))
                    expect(parsed_response['agent']['roles']).to eq([{ 'role_id' => agent_role.id, 'assignment_scope' => 'member_groups', 'groups' => [], 'workspace_ids' => [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID] }, { 'role_id' => agent_role2.id, 'assignment_scope' => 'member_groups', 'groups' => [], 'workspace_ids' => [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID] }])
                    expect(parsed_response['agent']['member_of']).to include(group1.id, group2.id)
                    expect(parsed_response['agent']['observer_of']).to be_empty
                    expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID])
                  end
                end

                context 'when admin role is passed' do
                  before do
                    role_hash[:role_id] = admin_role.id
                  end

                  it 'renders error' do
                    post :create, params: construct_params({}, params)[:params]
                    expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                    expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => 'Admin roles can only have assignment scope as entire_helpdesk.', 'code' => 'invalid_value', 'nested_field' => 'roles.role_id')
                  end
                end
              end

              context 'when scope is specified_groups' do
                before do
                  role_hash[:assignment_scope] = 'specified_groups'
                  role_hash2[:assignment_scope] = 'specified_groups'
                  role_hash[:workspace_ids] = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
                  role_hash2[:workspace_ids] = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
                  params[:workspace_ids] = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
                end

                context 'when groups are not passed' do
                  it 'renders error' do
                    post :create, params: construct_params({}, params)[:params]
                    expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                    expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => '{message: :groups_mandatory_for_assignment_scope, code: :missing_field, nested_field: :groups}', 'code' => 'invalid_value')
                  end
                end

                context 'when groups are passed' do
                  context 'when groups are empty' do
                    before do
                      role_hash[:groups] = []
                      role_hash2[:groups] = []
                    end

                    it 'renders error' do
                      post :create, params: construct_params({}, params)[:params]
                      expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                      expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => '{message: :blank, nested_field: :groups}', 'code' => 'invalid_value')
                    end
                  end

                  context 'when groups are not empty' do
                    before do
                      role_hash[:groups] = [group1.id, group2.id]
                      role_hash2[:groups] = [group1.id, group2.id]
                    end

                    it 'creates an agent' do
                      post :create, params: construct_params({}, params)[:params]
                      expect(response).to(have_http_status(:created), http_status_hint(response, :created))
                      expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'specified_groups', 'groups' => [group1.id, group2.id], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                      expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'specified_groups', 'groups' => [group1.id, group2.id], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                      expect(parsed_response['agent']['member_of']).to include(group1.id, group2.id)
                      expect(parsed_response['agent']['observer_of']).to be_empty
                      expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID])
                    end

                    context 'when msp_roles_ws_id_deprecation is enabled' do
                      before do
                        @account.enable_msp_roles_ws_id_deprecation!
                      end

                      after do
                        @account.clear_msp_roles_ws_id_deprecation!
                      end

                      it 'creates an agent' do
                        post :create, params: construct_params({}, params)[:params]
                        expect(response).to(have_http_status(:created), http_status_hint(response, :created))
                        expect(parsed_response['agent']['roles']).to eq([{ 'role_id' => agent_role.id, 'assignment_scope' => 'specified_groups', 'groups' => [group1.id, group2.id], 'workspace_ids' => [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID] }, { 'role_id' => agent_role2.id, 'assignment_scope' => 'specified_groups', 'groups' => [group1.id, group2.id], 'workspace_ids' => [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID] }])
                        expect(parsed_response['agent']['member_of']).to include(group1.id, group2.id)
                        expect(parsed_response['agent']['observer_of']).to be_empty
                        expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID])
                      end
                    end

                    context 'when admin role is passed' do
                      before do
                        role_hash[:role_id] = admin_role.id
                      end

                      it 'renders error' do
                        post :create, params: construct_params({}, params)[:params]
                        expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                        expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => 'Admin roles can only have assignment scope as entire_helpdesk.', 'code' => 'invalid_value', 'nested_field' => 'roles.role_id')
                      end
                    end

                    context 'when member_of does not have the groups' do
                      before do
                        params[:member_of] = [group1.id]
                        role_hash[:groups] = [group1.id]
                        role_hash2[:groups] = [group2.id]
                      end

                      it 'renders error' do
                        post :create, params: construct_params({}, params)[:params]
                        expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                        expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => 'Cannot assign roles to groups the agent is not a member of', 'code' => 'invalid_value', 'nested_field' => 'roles.groups')
                      end
                    end
                  end
                end
              end

              context 'when multiple client ids are passed' do
                let(:client2) { create_client }
                let(:client3) { create_client }
                let(:client4) { create_client }

                before do
                  params[:workspace_ids] = [client.display_id, client2.display_id, client3.display_id, client4.display_id]
                  role_hash[:workspace_ids] = [client.display_id, client2.display_id]
                  role_hash2[:workspace_ids] = [client3.display_id, client4.display_id]
                end

                it 'creates an agent' do
                  post :create, params: construct_params({}, params)[:params]
                  expect(response).to(have_http_status(:created), http_status_hint(response, :created))
                  expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client.display_id })
                  expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client3.display_id })
                  expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client2.display_id })
                  expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client4.display_id })
                  expect(parsed_response['agent']['member_of']).to include(group1.id, group2.id)
                  expect(parsed_response['agent']['observer_of']).to be_empty
                  expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id, client2.display_id, client3.display_id, client4.display_id])
                end

                context 'when msp_roles_ws_id_deprecation is enabled' do
                  before do
                    @account.enable_msp_roles_ws_id_deprecation!
                  end

                  after do
                    @account.clear_msp_roles_ws_id_deprecation!
                  end

                  it 'creates an agent' do
                    post :create, params: construct_params({}, params)[:params]
                    expect(response).to(have_http_status(:created), http_status_hint(response, :created))
                    expect(parsed_response['agent']['roles']).to eq([{ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_ids' => [client.display_id, client2.display_id] }, { 'role_id' => agent_role2.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_ids' => [client3.display_id, client4.display_id] }])
                    expect(parsed_response['agent']['member_of']).to include(group1.id, group2.id)
                    expect(parsed_response['agent']['observer_of']).to be_empty
                    expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id, client2.display_id, client3.display_id, client4.display_id])
                  end
                end

                context 'when scope is member_groups' do
                  before do
                    role_hash[:assignment_scope] = 'member_groups'
                    role_hash2[:assignment_scope] = 'member_groups'
                  end

                  it 'creates an agent' do
                    post :create, params: construct_params({}, params)[:params]
                    expect(response).to(have_http_status(:created), http_status_hint(response, :created))
                    expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'member_groups', 'groups' => [], 'workspace_id' => client.display_id })
                    expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'member_groups', 'groups' => [], 'workspace_id' => client3.display_id })
                    expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'member_groups', 'groups' => [], 'workspace_id' => client2.display_id })
                    expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'member_groups', 'groups' => [], 'workspace_id' => client4.display_id })
                    expect(parsed_response['agent']['member_of']).to include(group1.id, group2.id)
                    expect(parsed_response['agent']['observer_of']).to be_empty
                    expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id, client2.display_id, client3.display_id, client4.display_id])
                  end

                  context 'when msp_roles_ws_id_deprecation is enabled' do
                    before do
                      @account.enable_msp_roles_ws_id_deprecation!
                    end

                    after do
                      @account.clear_msp_roles_ws_id_deprecation!
                    end

                    it 'creates an agent' do
                      post :create, params: construct_params({}, params)[:params]
                      expect(response).to(have_http_status(:created), http_status_hint(response, :created))
                      expect(parsed_response['agent']['roles']).to eq([{ 'role_id' => agent_role.id, 'assignment_scope' => 'member_groups', 'groups' => [], 'workspace_ids' => [client.display_id, client2.display_id] }, { 'role_id' => agent_role2.id, 'assignment_scope' => 'member_groups', 'groups' => [], 'workspace_ids' => [client3.display_id, client4.display_id] }])
                      expect(parsed_response['agent']['member_of']).to include(group1.id, group2.id)
                      expect(parsed_response['agent']['observer_of']).to be_empty
                      expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id, client2.display_id, client3.display_id, client4.display_id])
                    end
                  end
                end

                context 'when scope is specified_groups' do
                  before do
                    role_hash[:assignment_scope] = 'specified_groups'
                    role_hash2[:assignment_scope] = 'specified_groups'
                    role_hash[:groups] = [group1.id, group2.id]
                    role_hash2[:groups] = [group1.id, group2.id]
                  end

                  it 'creates an agent' do
                    post :create, params: construct_params({}, params)[:params]
                    expect(response).to(have_http_status(:created), http_status_hint(response, :created))
                    expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'specified_groups', 'groups' => [group1.id, group2.id], 'workspace_id' => client.display_id })
                    expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'specified_groups', 'groups' => [group1.id, group2.id], 'workspace_id' => client2.display_id })
                    expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'specified_groups', 'groups' => [group1.id, group2.id], 'workspace_id' => client3.display_id })
                    expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'specified_groups', 'groups' => [group1.id, group2.id], 'workspace_id' => client4.display_id })
                    expect(parsed_response['agent']['member_of']).to include(group1.id, group2.id)
                    expect(parsed_response['agent']['observer_of']).to be_empty
                    expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id, client2.display_id, client3.display_id, client4.display_id])
                  end

                  context 'when msp_roles_ws_id_deprecation is enabled' do
                    before do
                      @account.enable_msp_roles_ws_id_deprecation!
                    end

                    after do
                      @account.clear_msp_roles_ws_id_deprecation!
                    end

                    it 'creates an agent' do
                      post :create, params: construct_params({}, params)[:params]
                      expect(response).to(have_http_status(:created), http_status_hint(response, :created))
                      expect(parsed_response['agent']['roles']).to eq([{ 'role_id' => agent_role.id, 'assignment_scope' => 'specified_groups', 'groups' => [group1.id, group2.id], 'workspace_ids' => [client.display_id, client2.display_id] }, { 'role_id' => agent_role2.id, 'assignment_scope' => 'specified_groups', 'groups' => [group1.id, group2.id], 'workspace_ids' => [client3.display_id, client4.display_id] }])
                      expect(parsed_response['agent']['member_of']).to include(group1.id, group2.id)
                      expect(parsed_response['agent']['observer_of']).to be_empty
                      expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id, client2.display_id, client3.display_id, client4.display_id])
                    end
                  end
                end

                context 'when global workspace id is passed in workspace_ids' do
                  before do
                    params[:workspace_ids] = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
                  end

                  it 'renders error' do
                    post :create, params: construct_params({}, params)[:params]
                    expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                    expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => "Agent not part of the workspaces [#{client.display_id}, #{client2.display_id}, #{client3.display_id}, #{client4.display_id}]", 'code' => 'invalid_value', 'nested_field' => 'roles.workspaces')
                  end
                end
              end
            end
          end
        end
      end
    end

    describe '#update' do
      let(:group) { create_group(@account, { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }) }
      let(:client) { create_client }
      let(:client2) { create_client }
      let(:client3) { create_client }
      let(:client4) { create_client }
      let(:admin_role) do
        create_role(privilege_list: %w[admin_tasks], role_type: Role::ROLE_TYPES[:admin])
      end
      let(:agent_role) do
        create_role(privilege_list: %w[manage_tickets], role_type: Role::ROLE_TYPES[:data])
      end
      let(:agent_role2) do
        create_role(privilege_list: %w[edit_ticket_properties], role_type: Role::ROLE_TYPES[:data])
      end
      let(:role_hash) do
        {
          role_id: agent_role.id,
          assignment_scope: 'entire_helpdesk'
        }
      end
      let(:role_hash2) do
        {
          role_id: agent_role2.id,
          assignment_scope: 'entire_helpdesk'
        }
      end
      let(:group1) { create_group(@account, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID) }
      let(:group2) { create_group(@account, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID) }
      let(:group3) { create_group(@account, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID) }

      context 'when msp_client_acl is disabled' do
      end

      context 'when msp_client_acl is enabled' do
        before do
          @account.enable_msp_client_acl!
        end

        after do
          @account.clear_msp_client_acl!
        end

        context 'when agent does not have any groups' do
          context 'when agent does not have any roles' do
            let!(:user) { add_agent(@account) }
            before do
              user.user_roles.find_by(workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID).destroy
              user.workspace_privileges.find_by(workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID).destroy
            end

            context 'when group is passed' do
              let(:params) do
                {
                  id: user.id,
                  member_of: [group1.id, group2.id]
                }
              end

              it 'updates the agent' do
                put :update, params: params, format: :json
                expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                expect(parsed_response['agent']['member_of']).to include(group1.id, group2.id)
                expect(parsed_response['agent']['observer_of']).to be_empty
                expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID])
              end
            end

            context 'when role is passed' do
              let(:params) do
                {
                  id: user.id,
                  roles: [role_hash]
                }
              end

              context 'when workspace_ids is not passed' do
                context 'when workspace_id or workspace_ids are not passed in role hash' do
                  it 'renders error' do
                    put :update, params: params, format: :json
                    expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                    expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => 'Request must contain either workspace_id or workspace_ids', 'code' => 'invalid_value')
                  end
                end

                context 'when workspace_id is passed in role hash' do
                  context 'when global workspace id is passed' do
                    before do
                      role_hash[:workspace_id] = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
                    end

                    it 'updates the agent' do
                      put :update, params: params, format: :json
                      expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                      expect(parsed_response['agent']['roles']).to eq([{ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }])
                      expect(parsed_response['agent']['member_of']).to be_empty
                      expect(parsed_response['agent']['observer_of']).to be_empty
                      expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID])
                    end
                  end

                  context 'when client workspace id is passed' do
                    before do
                      role_hash[:workspace_id] = client.display_id
                    end

                    it 'renders error' do
                      put :update, params: params, format: :json
                      expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                      expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => "Agent not part of the workspaces [#{client.display_id}]", 'code' => 'invalid_value', 'nested_field' => 'roles.workspaces')
                    end
                  end
                end

                context 'when workspace_ids is passed in role hash' do
                  context 'when global workspace id is passed' do
                    before do
                      role_hash[:workspace_ids] = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
                    end

                    it 'updates the agent' do
                      put :update, params: params, format: :json
                      expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                      expect(parsed_response['agent']['roles']).to eq([{ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }])
                      expect(parsed_response['agent']['member_of']).to be_empty
                      expect(parsed_response['agent']['observer_of']).to be_empty
                      expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID])
                    end
                  end

                  context 'when client workspace id is passed' do
                    before do
                      role_hash[:workspace_ids] = [client.display_id]
                    end

                    it 'renders error' do
                      put :update, params: params, format: :json
                      expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                      expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => "Agent not part of the workspaces [#{client.display_id}]", 'code' => 'invalid_value', 'nested_field' => 'roles.workspaces')
                    end
                  end

                  context 'when multiple workspace ids are passed' do
                    before do
                      role_hash[:workspace_ids] = [client.display_id, client2.display_id, client3.display_id, client4.display_id]
                    end

                    it 'renders error' do
                      put :update, params: params, format: :json
                      expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                      expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => "Agent not part of the workspaces [#{client.display_id}, #{client2.display_id}, #{client3.display_id}, #{client4.display_id}]", 'code' => 'invalid_value', 'nested_field' => 'roles.workspaces')
                    end
                  end
                end

                context 'when both workspace_id and workspace_ids are passed in role hash' do
                  before do
                    role_hash[:workspace_id] = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
                    role_hash[:workspace_ids] = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
                  end

                  it 'renders error' do
                    put :update, params: params, format: :json
                    expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                    expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => 'Request must contain either workspace_id or workspace_ids', 'code' => 'invalid_value')
                  end
                end
              end

              context 'when workspace_ids is passed' do
                context 'when workspace_id is passed in role hash' do
                  context 'when global workspace id is passed' do
                    before do
                      role_hash[:workspace_id] = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
                      params[:workspace_ids] = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
                    end

                    it 'updates the agent' do
                      put :update, params: params, format: :json
                      expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                      expect(parsed_response['agent']['roles']).to eq([{ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }])
                      expect(parsed_response['agent']['member_of']).to be_empty
                      expect(parsed_response['agent']['observer_of']).to be_empty
                      expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID])
                    end
                  end

                  context 'when client workspace id is passed' do
                    before do
                      role_hash[:workspace_id] = client.display_id
                      params[:workspace_ids] = [client.display_id]
                    end

                    it 'updates the agent' do
                      put :update, params: params, format: :json
                      expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                      expect(parsed_response['agent']['roles']).to eq([{ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client.display_id }])
                      expect(parsed_response['agent']['member_of']).to be_empty
                      expect(parsed_response['agent']['observer_of']).to be_empty
                      expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id])
                    end
                  end
                end

                context 'when workspace_ids is passed in role hash' do
                  context 'when global workspace id is passed' do
                    before do
                      role_hash[:workspace_ids] = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
                      params[:workspace_ids] = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
                    end

                    it 'updates the agent' do
                      put :update, params: params, format: :json
                      expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                      expect(parsed_response['agent']['roles']).to eq([{ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }])
                      expect(parsed_response['agent']['member_of']).to be_empty
                      expect(parsed_response['agent']['observer_of']).to be_empty
                      expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID])
                    end
                  end

                  context 'when client workspace id is passed' do
                    before do
                      role_hash[:workspace_ids] = [client.display_id]
                      params[:workspace_ids] = [client.display_id]
                    end

                    it 'updates the agent' do
                      put :update, params: params, format: :json
                      expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                      expect(parsed_response['agent']['roles']).to eq([{ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client.display_id }])
                      expect(parsed_response['agent']['member_of']).to be_empty
                      expect(parsed_response['agent']['observer_of']).to be_empty
                      expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id])
                    end
                  end

                  context 'when multiple workspace ids are passed' do
                    before do
                      role_hash[:workspace_ids] = [client.display_id, client2.display_id, client3.display_id, client4.display_id]
                      params[:workspace_ids] = [client.display_id, client2.display_id, client3.display_id, client4.display_id]
                    end

                    it 'updates the agent' do
                      put :update, params: params, format: :json
                      expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                      expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client.display_id })
                      expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client2.display_id })
                      expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client3.display_id })
                      expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client4.display_id })
                      expect(parsed_response['agent']['member_of']).to be_empty
                      expect(parsed_response['agent']['observer_of']).to be_empty
                      expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id, client2.display_id, client3.display_id, client4.display_id])
                    end
                  end
                end
              end
            end

            context 'when multiple roles are passed' do
              let(:params) do
                {
                  id: user.id,
                  roles: [role_hash, role_hash2]
                }
              end

              context 'when workspace_ids is not passed' do
                context 'when workspace_id is passed in role hash' do
                  context 'when global workspace id is passed' do
                    before do
                      role_hash[:workspace_id] = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
                      role_hash2[:workspace_id] = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
                    end

                    it 'updates the agent' do
                      put :update, params: params, format: :json
                      expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                      expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                      expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                      expect(parsed_response['agent']['member_of']).to be_empty
                      expect(parsed_response['agent']['observer_of']).to be_empty
                      expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID])
                    end
                  end

                  context 'when client workspace id is passed' do
                    before do
                      role_hash[:workspace_id] = client.display_id
                      role_hash2[:workspace_id] = client.display_id
                    end

                    it 'renders error' do
                      put :update, params: params, format: :json
                      expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                      expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => "Agent not part of the workspaces [#{client.display_id}]", 'code' => 'invalid_value', 'nested_field' => 'roles.workspaces')
                    end
                  end

                  context 'when multiple workspace ids are passed' do
                    before do
                      role_hash[:workspace_id] = client.display_id
                      role_hash2[:workspace_id] = client2.display_id
                    end

                    it 'renders error' do
                      put :update, params: params, format: :json
                      expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                      expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => "Agent not part of the workspaces [#{client.display_id}, #{client2.display_id}]", 'code' => 'invalid_value', 'nested_field' => 'roles.workspaces')
                    end
                  end

                  context 'when both global workspace id and client workspace id are passed' do
                    before do
                      role_hash[:workspace_id] = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
                      role_hash2[:workspace_id] = client.display_id
                    end

                    it 'renders error' do
                      put :update, params: params, format: :json
                      expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                      expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => "Agent not part of the workspaces [#{client.display_id}]", 'code' => 'invalid_value', 'nested_field' => 'roles.workspaces')
                    end
                  end
                end

                context 'when workspace_ids is passed in role hash' do
                  context 'when global workspace id is passed' do
                    before do
                      role_hash[:workspace_ids] = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
                      role_hash2[:workspace_ids] = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
                    end

                    it 'updates the agent' do
                      put :update, params: params, format: :json
                      expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                      expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                      expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                      expect(parsed_response['agent']['member_of']).to be_empty
                      expect(parsed_response['agent']['observer_of']).to be_empty
                      expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID])
                    end
                  end

                  context 'when client workspace id is passed' do
                    before do
                      role_hash[:workspace_ids] = [client.display_id]
                      role_hash2[:workspace_ids] = [client.display_id]
                    end

                    it 'renders error' do
                      put :update, params: params, format: :json
                      expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                      expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => "Agent not part of the workspaces [#{client.display_id}]", 'code' => 'invalid_value', 'nested_field' => 'roles.workspaces')
                    end
                  end

                  context 'when multiple workspace ids are passed' do
                    before do
                      role_hash[:workspace_ids] = [client.display_id, client2.display_id]
                      role_hash2[:workspace_ids] = [client3.display_id, client4.display_id]
                    end

                    it 'renders error' do
                      put :update, params: params, format: :json
                      expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                      expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => "Agent not part of the workspaces [#{client.display_id}, #{client2.display_id}, #{client3.display_id}, #{client4.display_id}]", 'code' => 'invalid_value', 'nested_field' => 'roles.workspaces')
                    end
                  end

                  context 'when both global workspace id and client workspace id are passed' do
                    before do
                      role_hash[:workspace_ids] = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
                      role_hash2[:workspace_ids] = [client.display_id]
                    end

                    it 'renders error' do
                      put :update, params: params, format: :json
                      expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                      expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => "Agent not part of the workspaces [#{client.display_id}]", 'code' => 'invalid_value', 'nested_field' => 'roles.workspaces')
                    end
                  end
                end
              end

              context 'when workspace_ids is passed' do
                context 'when workspace_id is passed in role hash' do
                  context 'when global workspace id is passed' do
                    before do
                      role_hash[:workspace_id] = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
                      role_hash2[:workspace_id] = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
                      params[:workspace_ids] = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
                    end

                    it 'updates the agent' do
                      put :update, params: params, format: :json
                      expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                      expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                      expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                      expect(parsed_response['agent']['member_of']).to be_empty
                      expect(parsed_response['agent']['observer_of']).to be_empty
                      expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID])
                    end
                  end

                  context 'when client workspace id is passed' do
                    before do
                      role_hash[:workspace_id] = client.display_id
                      role_hash2[:workspace_id] = client.display_id
                      params[:workspace_ids] = [client.display_id]
                    end

                    it 'updates the agent' do
                      put :update, params: params, format: :json
                      expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                      expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client.display_id })
                      expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client.display_id })
                      expect(parsed_response['agent']['member_of']).to be_empty
                      expect(parsed_response['agent']['observer_of']).to be_empty
                      expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id])
                    end
                  end

                  context 'when multiple workspace ids are passed' do
                    before do
                      role_hash[:workspace_id] = client.display_id
                      role_hash2[:workspace_id] = client2.display_id
                      params[:workspace_ids] = [client.display_id, client2.display_id]
                    end

                    it 'updates the agent' do
                      put :update, params: params, format: :json
                      expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                      expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client.display_id })
                      expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client2.display_id })
                      expect(parsed_response['agent']['member_of']).to be_empty
                      expect(parsed_response['agent']['observer_of']).to be_empty
                      expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id, client2.display_id])
                    end
                  end

                  context 'when both global workspace id and client workspace id are passed' do
                    before do
                      role_hash[:workspace_id] = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
                      role_hash2[:workspace_id] = client.display_id
                      params[:workspace_ids] = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id]
                    end

                    it 'updates the agent' do
                      put :update, params: params, format: :json
                      expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                      expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                      expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client.display_id })
                      expect(parsed_response['agent']['member_of']).to be_empty
                      expect(parsed_response['agent']['observer_of']).to be_empty
                      expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id])
                    end
                  end
                end

                context 'when workspace_ids is passed in role hash' do
                  context 'when global workspace id is passed' do
                    before do
                      role_hash[:workspace_ids] = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
                      role_hash2[:workspace_ids] = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
                      params[:workspace_ids] = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
                    end

                    it 'updates the agent' do
                      put :update, params: params, format: :json
                      expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                      expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                      expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                      expect(parsed_response['agent']['member_of']).to be_empty
                      expect(parsed_response['agent']['observer_of']).to be_empty
                      expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID])
                    end
                  end

                  context 'when client workspace id is passed' do
                    before do
                      role_hash[:workspace_ids] = [client.display_id]
                      role_hash2[:workspace_ids] = [client.display_id]
                      params[:workspace_ids] = [client.display_id]
                    end

                    it 'updates the agent' do
                      put :update, params: params, format: :json
                      expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                      expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client.display_id })
                      expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client.display_id })
                      expect(parsed_response['agent']['member_of']).to be_empty
                      expect(parsed_response['agent']['observer_of']).to be_empty
                      expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id])
                    end
                  end

                  context 'when multiple workspace ids are passed' do
                    before do
                      role_hash[:workspace_ids] = [client.display_id, client2.display_id]
                      role_hash2[:workspace_ids] = [client3.display_id, client4.display_id]
                      params[:workspace_ids] = [client.display_id, client2.display_id, client3.display_id, client4.display_id]
                    end

                    it 'updates the agent' do
                      put :update, params: params, format: :json
                      expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                      expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client.display_id })
                      expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client2.display_id })
                      expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client3.display_id })
                      expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client4.display_id })
                      expect(parsed_response['agent']['member_of']).to be_empty
                      expect(parsed_response['agent']['observer_of']).to be_empty
                      expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id, client2.display_id, client3.display_id, client4.display_id])
                    end
                  end

                  context 'when both global workspace id and client workspace id are passed' do
                    before do
                      role_hash[:workspace_ids] = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
                      role_hash2[:workspace_ids] = [client.display_id, client2.display_id]
                      params[:workspace_ids] = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id, client2.display_id]
                    end

                    it 'updates the agent' do
                      put :update, params: params, format: :json
                      expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                      expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                      expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client.display_id })
                      expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client2.display_id })
                      expect(parsed_response['agent']['member_of']).to be_empty
                      expect(parsed_response['agent']['observer_of']).to be_empty
                      expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id, client2.display_id])
                    end
                  end
                end
              end
            end

            context 'when group and roles are passed' do
              let(:params) do
                {
                  id: user.id,
                  member_of: [group1.id, group2.id],
                  observer_of: [group3.id],
                  roles: [role_hash, role_hash2]
                }
              end

              context 'when workspace_ids is not passed' do
                context 'when workspace_id is passed in role hash' do
                  context 'when global workspace id is passed' do
                    before do
                      role_hash[:workspace_id] = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
                      role_hash2[:workspace_id] = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
                    end

                    it 'updates the agent' do
                      put :update, params: params, format: :json
                      expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                      expect(parsed_response['agent']['member_of']).to eq([group1.id, group2.id])
                      expect(parsed_response['agent']['observer_of']).to eq([group3.id])
                      expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                      expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                      expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID])
                    end
                  end

                  context 'when client workspace id is passed' do
                    before do
                      role_hash[:workspace_id] = client.display_id
                      role_hash2[:workspace_id] = client.display_id
                    end

                    it 'renders error' do
                      put :update, params: params, format: :json
                      expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                      expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => "Agent not part of the workspaces [#{client.display_id}]", 'code' => 'invalid_value', 'nested_field' => 'roles.workspaces')
                    end
                  end

                  context 'when multiple workspace ids are passed' do
                    before do
                      role_hash[:workspace_id] = client.display_id
                      role_hash2[:workspace_id] = client2.display_id
                    end

                    it 'renders error' do
                      put :update, params: params, format: :json
                      expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                      expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => "Agent not part of the workspaces [#{client.display_id}, #{client2.display_id}]", 'code' => 'invalid_value', 'nested_field' => 'roles.workspaces')
                    end
                  end

                  context 'when both global workspace id and client workspace id are passed' do
                    before do
                      role_hash[:workspace_id] = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
                      role_hash2[:workspace_id] = client.display_id
                    end

                    it 'renders error' do
                      put :update, params: params, format: :json
                      expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                      expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => "Agent not part of the workspaces [#{client.display_id}]", 'code' => 'invalid_value', 'nested_field' => 'roles.workspaces')
                    end
                  end
                end

                context 'when workspace_ids is passed in role hash' do
                  context 'when global workspace id is passed' do
                    before do
                      role_hash[:workspace_ids] = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
                      role_hash2[:workspace_ids] = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
                    end

                    it 'updates the agent' do
                      put :update, params: params, format: :json
                      expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                      expect(parsed_response['agent']['member_of']).to eq([group1.id, group2.id])
                      expect(parsed_response['agent']['observer_of']).to eq([group3.id])
                      expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                      expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                      expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID])
                    end
                  end

                  context 'when client workspace id is passed' do
                    before do
                      role_hash[:workspace_ids] = [client.display_id]
                      role_hash2[:workspace_ids] = [client2.display_id]
                    end

                    it 'renders error' do
                      put :update, params: params, format: :json
                      expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                      expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => "Agent not part of the workspaces [#{client.display_id}, #{client2.display_id}]", 'code' => 'invalid_value', 'nested_field' => 'roles.workspaces')
                    end
                  end

                  context 'when both global workspace id and client workspace id are passed' do
                    before do
                      role_hash[:workspace_ids] = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
                      role_hash2[:workspace_ids] = [client.display_id, client2.display_id]
                    end

                    it 'renders error' do
                      put :update, params: params, format: :json
                      expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                      expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => "Agent not part of the workspaces [#{client.display_id}, #{client2.display_id}]", 'code' => 'invalid_value', 'nested_field' => 'roles.workspaces')
                    end
                  end
                end
              end

              context 'when workspace_ids is passed' do
                context 'when workspace_id is passed in role hash' do
                  context 'when global workspace id is passed' do
                    before do
                      role_hash[:workspace_id] = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
                      role_hash2[:workspace_id] = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
                      params[:workspace_ids] = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
                    end

                    it 'updates the agent' do
                      put :update, params: params, format: :json
                      expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                      expect(parsed_response['agent']['member_of']).to eq([group1.id, group2.id])
                      expect(parsed_response['agent']['observer_of']).to eq([group3.id])
                      expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                      expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                      expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID])
                    end

                    context 'when assignment_scope is member_groups' do
                      before do
                        role_hash[:assignment_scope] = 'member_groups'
                        role_hash2[:assignment_scope] = 'member_groups'
                      end

                      it 'updates the agent' do
                        put :update, params: params, format: :json
                        expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                        expect(parsed_response['agent']['member_of']).to eq([group1.id, group2.id])
                        expect(parsed_response['agent']['observer_of']).to eq([group3.id])
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'member_groups', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'member_groups', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                        expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID])
                      end
                    end

                    context 'when assignment_scope is specified_groups' do
                      before do
                        role_hash[:assignment_scope] = 'specified_groups'
                        role_hash2[:assignment_scope] = 'specified_groups'
                      end

                      context 'when groups are not passed' do
                        it 'renders error' do
                          put :update, params: params, format: :json
                          expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                          expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => '{message: :groups_mandatory_for_assignment_scope, code: :missing_field, nested_field: :groups}', 'code' => 'invalid_value')
                        end
                      end

                      context 'when groups are passed' do
                        context 'when groups are empty' do
                          before do
                            role_hash[:groups] = []
                            role_hash2[:groups] = []
                          end

                          it 'renders error' do
                            put :update, params: params, format: :json
                            expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                            expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => '{message: :blank, nested_field: :groups}', 'code' => 'invalid_value')
                          end
                        end

                        context 'when groups are not empty' do
                          before do
                            role_hash[:groups] = [group1.id, group2.id]
                            role_hash2[:groups] = [group3.id]
                          end

                          it 'updates the agent' do
                            put :update, params: params, format: :json
                            expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                            expect(parsed_response['agent']['member_of']).to eq([group1.id, group2.id])
                            expect(parsed_response['agent']['observer_of']).to eq([group3.id])
                            expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'specified_groups', 'groups' => [group1.id, group2.id], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                            expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'specified_groups', 'groups' => [group3.id], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                            expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID])
                          end

                          context 'when member_of does not contain the groups' do
                            before do
                              params[:member_of] = [group1.id]
                              role_hash[:groups] = [group1.id, group2.id]
                              role_hash2[:groups] = [group3.id]
                            end

                            it 'renders error' do
                              put :update, params: params, format: :json
                              expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                              expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => 'Cannot assign roles to groups the agent is not a member of', 'code' => 'invalid_value', 'nested_field' => 'roles.groups')
                            end
                          end

                          context 'when admin role is passed' do
                            before do
                              role_hash[:role_id] = admin_role.id
                            end

                            it 'renders error' do
                              put :update, params: params, format: :json
                              expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                              expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => 'Admin roles can only have assignment scope as entire_helpdesk.', 'code' => 'invalid_value', 'nested_field' => 'roles.role_id')
                            end
                          end

                          context 'when invalid group id is passed' do
                            let(:invalid_group_id) { Faker::Number.number }

                            before do
                              role_hash[:groups] = [invalid_group_id]
                              role_hash2[:groups] = [invalid_group_id]
                            end

                            it 'renders error' do
                              put :update, params: params, format: :json
                              expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                              expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => "There are no records matching the ids: '#{invalid_group_id}'", 'code' => 'invalid_value', 'nested_field' => 'roles.groups')
                            end
                          end
                        end
                      end
                    end
                  end

                  context 'when client workspace id is passed' do
                    before do
                      role_hash[:workspace_id] = client.display_id
                      role_hash2[:workspace_id] = client2.display_id
                      params[:workspace_ids] = [client.display_id, client2.display_id]
                    end

                    it 'updates the agent' do
                      put :update, params: params, format: :json
                      expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                      expect(parsed_response['agent']['member_of']).to eq([group1.id, group2.id])
                      expect(parsed_response['agent']['observer_of']).to eq([group3.id])
                      expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client.display_id })
                      expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client2.display_id })
                      expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id, client2.display_id])
                    end

                    context 'when assignment_scope is member_groups' do
                      before do
                        role_hash[:assignment_scope] = 'member_groups'
                        role_hash2[:assignment_scope] = 'member_groups'
                      end

                      it 'updates the agent' do
                        put :update, params: params, format: :json
                        expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                        expect(parsed_response['agent']['member_of']).to eq([group1.id, group2.id])
                        expect(parsed_response['agent']['observer_of']).to eq([group3.id])
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'member_groups', 'groups' => [], 'workspace_id' => client.display_id })
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'member_groups', 'groups' => [], 'workspace_id' => client2.display_id })
                        expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id, client2.display_id])
                      end
                    end

                    context 'when assignment_scope is specified_groups' do
                      before do
                        role_hash[:assignment_scope] = 'specified_groups'
                        role_hash2[:assignment_scope] = 'specified_groups'
                      end

                      context 'when groups are not passed' do
                        it 'renders error' do
                          put :update, params: params, format: :json
                          expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                          expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => '{message: :groups_mandatory_for_assignment_scope, code: :missing_field, nested_field: :groups}', 'code' => 'invalid_value')
                        end
                      end

                      context 'when groups are passed' do
                        context 'when groups are empty' do
                          before do
                            role_hash[:groups] = []
                            role_hash2[:groups] = []
                          end

                          it 'renders error' do
                            put :update, params: params, format: :json
                            expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                            expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => '{message: :blank, nested_field: :groups}', 'code' => 'invalid_value')
                          end
                        end

                        context 'when groups are not empty' do
                          before do
                            role_hash[:groups] = [group1.id, group2.id]
                            role_hash2[:groups] = [group3.id]
                          end

                          it 'updates the agent' do
                            put :update, params: params, format: :json
                            expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                            expect(parsed_response['agent']['member_of']).to eq([group1.id, group2.id])
                            expect(parsed_response['agent']['observer_of']).to eq([group3.id])
                            expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'specified_groups', 'groups' => [group1.id, group2.id], 'workspace_id' => client.display_id })
                            expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'specified_groups', 'groups' => [group3.id], 'workspace_id' => client2.display_id })
                            expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id, client2.display_id])
                          end

                          context 'when member_of does not contain the groups' do
                            before do
                              params[:member_of] = [group1.id]
                              role_hash[:groups] = [group1.id, group2.id]
                              role_hash2[:groups] = [group3.id]
                            end

                            it 'renders error' do
                              put :update, params: params, format: :json
                              expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                              expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => 'Cannot assign roles to groups the agent is not a member of', 'code' => 'invalid_value', 'nested_field' => 'roles.groups')
                            end
                          end

                          context 'when admin role is passed' do
                            before do
                              role_hash[:role_id] = admin_role.id
                            end

                            it 'renders error' do
                              put :update, params: params, format: :json
                              expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                              expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => 'Admin roles can only have assignment scope as entire_helpdesk.', 'code' => 'invalid_value', 'nested_field' => 'roles.role_id')
                            end
                          end

                          context 'when invalid group id is passed' do
                            let(:invalid_group_id) { Faker::Number.number }

                            before do
                              role_hash[:groups] = [invalid_group_id]
                              role_hash2[:groups] = [invalid_group_id]
                            end

                            it 'renders error' do
                              put :update, params: params, format: :json
                              expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                              expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => "There are no records matching the ids: '#{invalid_group_id}'", 'code' => 'invalid_value', 'nested_field' => 'roles.groups')
                            end
                          end
                        end
                      end
                    end
                  end

                  context 'when both global workspace id and client workspace id are passed' do
                    before do
                      role_hash[:workspace_id] = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
                      role_hash2[:workspace_id] = client.display_id
                      params[:workspace_ids] = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id]
                    end

                    it 'updates the agent' do
                      put :update, params: params, format: :json
                      expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                      expect(parsed_response['agent']['member_of']).to eq([group1.id, group2.id])
                      expect(parsed_response['agent']['observer_of']).to eq([group3.id])
                      expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                      expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client.display_id })
                      expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id])
                    end

                    context 'when assignment_scope is member_groups' do
                      before do
                        role_hash[:assignment_scope] = 'member_groups'
                        role_hash2[:assignment_scope] = 'member_groups'
                      end

                      it 'updates the agent' do
                        put :update, params: params, format: :json
                        expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                        expect(parsed_response['agent']['member_of']).to eq([group1.id, group2.id])
                        expect(parsed_response['agent']['observer_of']).to eq([group3.id])
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'member_groups', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'member_groups', 'groups' => [], 'workspace_id' => client.display_id })
                        expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id])
                      end
                    end

                    context 'when assignment_scope is specified_groups' do
                      before do
                        role_hash[:assignment_scope] = 'specified_groups'
                        role_hash2[:assignment_scope] = 'specified_groups'
                      end

                      context 'when groups are not passed' do
                        it 'renders error' do
                          put :update, params: params, format: :json
                          expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                          expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => '{message: :groups_mandatory_for_assignment_scope, code: :missing_field, nested_field: :groups}', 'code' => 'invalid_value')
                        end
                      end

                      context 'when groups are passed' do
                        context 'when groups are empty' do
                          before do
                            role_hash[:groups] = []
                            role_hash2[:groups] = []
                          end

                          it 'renders error' do
                            put :update, params: params, format: :json
                            expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                            expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => '{message: :blank, nested_field: :groups}', 'code' => 'invalid_value')
                          end
                        end

                        context 'when groups are not empty' do
                          before do
                            role_hash[:groups] = [group1.id, group2.id]
                            role_hash2[:groups] = [group3.id]
                          end

                          it 'updates the agent' do
                            put :update, params: params, format: :json
                            expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                            expect(parsed_response['agent']['member_of']).to eq([group1.id, group2.id])
                            expect(parsed_response['agent']['observer_of']).to eq([group3.id])
                            expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'specified_groups', 'groups' => [group1.id, group2.id], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                            expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'specified_groups', 'groups' => [group3.id], 'workspace_id' => client.display_id })
                            expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id])
                          end

                          context 'when member_of does not contain the groups' do
                            before do
                              params[:member_of] = [group1.id]
                              role_hash[:groups] = [group1.id, group2.id]
                              role_hash2[:groups] = [group3.id]
                            end

                            it 'renders error' do
                              put :update, params: params, format: :json
                              expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                              expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => 'Cannot assign roles to groups the agent is not a member of', 'code' => 'invalid_value', 'nested_field' => 'roles.groups')
                            end
                          end

                          context 'when admin role is passed' do
                            before do
                              role_hash[:role_id] = admin_role.id
                            end

                            it 'renders error' do
                              put :update, params: params, format: :json
                              expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                              expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => 'Admin roles can only have assignment scope as entire_helpdesk.', 'code' => 'invalid_value', 'nested_field' => 'roles.role_id')
                            end
                          end

                          context 'when invalid group id is passed' do
                            let(:invalid_group_id) { Faker::Number.number }

                            before do
                              role_hash[:groups] = [invalid_group_id]
                              role_hash2[:groups] = [invalid_group_id]
                            end

                            it 'renders error' do
                              put :update, params: params, format: :json
                              expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                              expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => "There are no records matching the ids: '#{invalid_group_id}'", 'code' => 'invalid_value', 'nested_field' => 'roles.groups')
                            end
                          end
                        end
                      end
                    end
                  end

                  context 'when multiple workspace ids are passed' do
                    before do
                      role_hash[:workspace_id] = client.display_id
                      role_hash2[:workspace_id] = client2.display_id
                      params[:workspace_ids] = [client.display_id, client2.display_id]
                    end

                    it 'updates the agent' do
                      put :update, params: params, format: :json
                      expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                      expect(parsed_response['agent']['member_of']).to eq([group1.id, group2.id])
                      expect(parsed_response['agent']['observer_of']).to eq([group3.id])
                      expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client.display_id })
                      expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client2.display_id })
                      expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id, client2.display_id])
                    end

                    context 'when assignment_scope is member_groups' do
                      before do
                        role_hash[:assignment_scope] = 'member_groups'
                        role_hash2[:assignment_scope] = 'member_groups'
                      end

                      it 'updates the agent' do
                        put :update, params: params, format: :json
                        expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                        expect(parsed_response['agent']['member_of']).to eq([group1.id, group2.id])
                        expect(parsed_response['agent']['observer_of']).to eq([group3.id])
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'member_groups', 'groups' => [], 'workspace_id' => client.display_id })
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'member_groups', 'groups' => [], 'workspace_id' => client2.display_id })
                        expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id, client2.display_id])
                      end
                    end

                    context 'when assignment_scope is specified_groups' do
                      before do
                        role_hash[:assignment_scope] = 'specified_groups'
                        role_hash2[:assignment_scope] = 'specified_groups'
                      end

                      context 'when groups are not passed' do
                        it 'renders error' do
                          put :update, params: params, format: :json
                          expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                          expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => '{message: :groups_mandatory_for_assignment_scope, code: :missing_field, nested_field: :groups}', 'code' => 'invalid_value')
                        end
                      end

                      context 'when groups are passed' do
                        context 'when groups are empty' do
                          before do
                            role_hash[:groups] = []
                            role_hash2[:groups] = []
                          end

                          it 'renders error' do
                            put :update, params: params, format: :json
                            expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                            expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => '{message: :blank, nested_field: :groups}', 'code' => 'invalid_value')
                          end
                        end

                        context 'when groups are not empty' do
                          before do
                            role_hash[:groups] = [group1.id, group2.id]
                            role_hash2[:groups] = [group3.id]
                          end

                          it 'updates the agent' do
                            put :update, params: params, format: :json
                            expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                            expect(parsed_response['agent']['member_of']).to eq([group1.id, group2.id])
                            expect(parsed_response['agent']['observer_of']).to eq([group3.id])
                            expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'specified_groups', 'groups' => [group1.id, group2.id], 'workspace_id' => client.display_id })
                            expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'specified_groups', 'groups' => [group3.id], 'workspace_id' => client2.display_id })
                            expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id, client2.display_id])
                          end

                          context 'when member_of does not contain the groups' do
                            before do
                              params[:member_of] = [group1.id]
                              role_hash[:groups] = [group1.id, group2.id]
                              role_hash2[:groups] = [group3.id]
                            end

                            it 'renders error' do
                              put :update, params: params, format: :json
                              expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                              expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => 'Cannot assign roles to groups the agent is not a member of', 'code' => 'invalid_value', 'nested_field' => 'roles.groups')
                            end
                          end

                          context 'when admin role is passed' do
                            before do
                              role_hash[:role_id] = admin_role.id
                            end

                            it 'renders error' do
                              put :update, params: params, format: :json
                              expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                              expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => 'Admin roles can only have assignment scope as entire_helpdesk.', 'code' => 'invalid_value', 'nested_field' => 'roles.role_id')
                            end
                          end

                          context 'when invalid group id is passed' do
                            let(:invalid_group_id) { Faker::Number.number }

                            before do
                              role_hash[:groups] = [invalid_group_id]
                              role_hash2[:groups] = [invalid_group_id]
                            end

                            it 'renders error' do
                              put :update, params: params, format: :json
                              expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                              expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => "There are no records matching the ids: '#{invalid_group_id}'", 'code' => 'invalid_value', 'nested_field' => 'roles.groups')
                            end
                          end
                        end
                      end
                    end
                  end
                end

                context 'when workspace_ids is passed in role hash' do
                  context 'when global workspace id is passed' do
                    before do
                      role_hash[:workspace_ids] = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
                      role_hash2[:workspace_ids] = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
                      params[:workspace_ids] = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
                    end

                    it 'updates the agent' do
                      put :update, params: params, format: :json
                      expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                      expect(parsed_response['agent']['member_of']).to eq([group1.id, group2.id])
                      expect(parsed_response['agent']['observer_of']).to eq([group3.id])
                      expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                      expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                      expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID])
                    end

                    context 'when assignment_scope is member_groups' do
                      before do
                        role_hash[:assignment_scope] = 'member_groups'
                        role_hash2[:assignment_scope] = 'member_groups'
                      end

                      it 'updates the agent' do
                        put :update, params: params, format: :json
                        expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                        expect(parsed_response['agent']['member_of']).to eq([group1.id, group2.id])
                        expect(parsed_response['agent']['observer_of']).to eq([group3.id])
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'member_groups', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'member_groups', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                        expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID])
                      end
                    end

                    context 'when assignment_scope is specified_groups' do
                      before do
                        role_hash[:assignment_scope] = 'specified_groups'
                        role_hash2[:assignment_scope] = 'specified_groups'
                      end

                      context 'when groups are not passed' do
                        it 'renders error' do
                          put :update, params: params, format: :json
                          expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                          expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => '{message: :groups_mandatory_for_assignment_scope, code: :missing_field, nested_field: :groups}', 'code' => 'invalid_value')
                        end
                      end

                      context 'when groups are passed' do
                        context 'when groups are empty' do
                          before do
                            role_hash[:groups] = []
                            role_hash2[:groups] = []
                          end

                          it 'renders error' do
                            put :update, params: params, format: :json
                            expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                            expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => '{message: :blank, nested_field: :groups}', 'code' => 'invalid_value')
                          end
                        end

                        context 'when groups are not empty' do
                          before do
                            role_hash[:groups] = [group1.id, group2.id]
                            role_hash2[:groups] = [group3.id]
                          end

                          it 'updates the agent' do
                            put :update, params: params, format: :json
                            expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                            expect(parsed_response['agent']['member_of']).to eq([group1.id, group2.id])
                            expect(parsed_response['agent']['observer_of']).to eq([group3.id])
                            expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'specified_groups', 'groups' => [group1.id, group2.id], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                            expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'specified_groups', 'groups' => [group3.id], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                            expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID])
                          end

                          context 'when member_of does not contain the groups' do
                            before do
                              params[:member_of] = [group1.id]
                              role_hash[:groups] = [group1.id, group2.id]
                              role_hash2[:groups] = [group3.id]
                            end

                            it 'renders error' do
                              put :update, params: params, format: :json
                              expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                              expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => 'Cannot assign roles to groups the agent is not a member of', 'code' => 'invalid_value', 'nested_field' => 'roles.groups')
                            end
                          end

                          context 'when admin role is passed' do
                            before do
                              role_hash[:role_id] = admin_role.id
                            end

                            it 'renders error' do
                              put :update, params: params, format: :json
                              expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                              expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => 'Admin roles can only have assignment scope as entire_helpdesk.', 'code' => 'invalid_value', 'nested_field' => 'roles.role_id')
                            end
                          end

                          context 'when invalid group id is passed' do
                            let(:invalid_group_id) { Faker::Number.number }

                            before do
                              role_hash[:groups] = [invalid_group_id]
                              role_hash2[:groups] = [invalid_group_id]
                            end

                            it 'renders error' do
                              put :update, params: params, format: :json
                              expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                              expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => "There are no records matching the ids: '#{invalid_group_id}'", 'code' => 'invalid_value', 'nested_field' => 'roles.groups')
                            end
                          end
                        end
                      end
                    end
                  end

                  context 'when client workspace id is passed' do
                    before do
                      role_hash[:workspace_ids] = [client.display_id]
                      role_hash2[:workspace_ids] = [client2.display_id]
                      params[:workspace_ids] = [client.display_id, client2.display_id]
                    end

                    it 'updates the agent' do
                      put :update, params: params, format: :json
                      expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                      expect(parsed_response['agent']['member_of']).to eq([group1.id, group2.id])
                      expect(parsed_response['agent']['observer_of']).to eq([group3.id])
                      expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client.display_id })
                      expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client2.display_id })
                      expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id, client2.display_id])
                    end

                    context 'when assignment_scope is member_groups' do
                      before do
                        role_hash[:assignment_scope] = 'member_groups'
                        role_hash2[:assignment_scope] = 'member_groups'
                      end

                      it 'updates the agent' do
                        put :update, params: params, format: :json
                        expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                        expect(parsed_response['agent']['member_of']).to eq([group1.id, group2.id])
                        expect(parsed_response['agent']['observer_of']).to eq([group3.id])
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'member_groups', 'groups' => [], 'workspace_id' => client.display_id })
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'member_groups', 'groups' => [], 'workspace_id' => client2.display_id })
                        expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id, client2.display_id])
                      end
                    end

                    context 'when assignment_scope is specified_groups' do
                      before do
                        role_hash[:assignment_scope] = 'specified_groups'
                        role_hash2[:assignment_scope] = 'specified_groups'
                      end

                      context 'when groups are not passed' do
                        it 'renders error' do
                          put :update, params: params, format: :json
                          expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                          expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => '{message: :groups_mandatory_for_assignment_scope, code: :missing_field, nested_field: :groups}', 'code' => 'invalid_value')
                        end
                      end

                      context 'when groups are passed' do
                        context 'when groups are empty' do
                          before do
                            role_hash[:groups] = []
                            role_hash2[:groups] = []
                          end

                          it 'renders error' do
                            put :update, params: params, format: :json
                            expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                            expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => '{message: :blank, nested_field: :groups}', 'code' => 'invalid_value')
                          end

                          context 'when groups are not empty' do
                            before do
                              role_hash[:groups] = [group1.id, group2.id]
                              role_hash2[:groups] = [group3.id]
                            end

                            it 'updates the agent' do
                              put :update, params: params, format: :json
                              expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                              expect(parsed_response['agent']['member_of']).to eq([group1.id, group2.id])
                              expect(parsed_response['agent']['observer_of']).to eq([group3.id])
                              expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'specified_groups', 'groups' => [group1.id, group2.id], 'workspace_id' => client.display_id })
                              expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'specified_groups', 'groups' => [group3.id], 'workspace_id' => client2.display_id })
                              expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id, client2.display_id])
                            end

                            context 'when member_of does not contain the groups' do
                              before do
                                params[:member_of] = [group1.id]
                                role_hash[:groups] = [group1.id, group2.id]
                                role_hash2[:groups] = [group3.id]
                              end

                              it 'renders error' do
                                put :update, params: params, format: :json
                                expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                                expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => 'Cannot assign roles to groups the agent is not a member of', 'code' => 'invalid_value', 'nested_field' => 'roles.groups')
                              end
                            end

                            context 'when admin role is passed' do
                              before do
                                role_hash[:role_id] = admin_role.id
                              end

                              it 'renders error' do
                                put :update, params: params, format: :json
                                expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                                expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => 'Admin roles can only have assignment scope as entire_helpdesk.', 'code' => 'invalid_value', 'nested_field' => 'roles.role_id')
                              end
                            end

                            context 'when invalid group id is passed' do
                              let(:invalid_group_id) { Faker::Number.number }

                              before do
                                role_hash[:groups] = [invalid_group_id]
                                role_hash2[:groups] = [invalid_group_id]
                              end

                              it 'renders error' do
                                put :update, params: params, format: :json
                                expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                                expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => "There are no records matching the ids: '#{invalid_group_id}'", 'code' => 'invalid_value', 'nested_field' => 'roles.groups')
                              end
                            end
                          end
                        end
                      end
                    end
                  end

                  context 'when both global workspace id and client workspace id are passed' do
                    before do
                      role_hash[:workspace_ids] = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
                      role_hash2[:workspace_ids] = [client.display_id, client2.display_id]
                      params[:workspace_ids] = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id, client2.display_id]
                    end

                    it 'updates the agent' do
                      put :update, params: params, format: :json
                      expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                      expect(parsed_response['agent']['member_of']).to eq([group1.id, group2.id])
                      expect(parsed_response['agent']['observer_of']).to eq([group3.id])
                      expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                      expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client.display_id })
                      expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client2.display_id })
                      expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id, client2.display_id])
                    end

                    context 'when assignment_scope is member_groups' do
                      before do
                        role_hash[:assignment_scope] = 'member_groups'
                        role_hash2[:assignment_scope] = 'member_groups'
                      end

                      it 'updates the agent' do
                        put :update, params: params, format: :json
                        expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                        expect(parsed_response['agent']['member_of']).to eq([group1.id, group2.id])
                        expect(parsed_response['agent']['observer_of']).to eq([group3.id])
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'member_groups', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'member_groups', 'groups' => [], 'workspace_id' => client.display_id })
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'member_groups', 'groups' => [], 'workspace_id' => client2.display_id })
                        expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id, client2.display_id])
                      end
                    end

                    context 'when assignment_scope is specified_groups' do
                      before do
                        role_hash[:assignment_scope] = 'specified_groups'
                        role_hash2[:assignment_scope] = 'specified_groups'
                      end

                      context 'when groups are not passed' do
                        it 'renders error' do
                          put :update, params: params, format: :json
                          expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                          expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => '{message: :groups_mandatory_for_assignment_scope, code: :missing_field, nested_field: :groups}', 'code' => 'invalid_value')
                        end
                      end

                      context 'when groups are passed' do
                        context 'when groups are empty' do
                          before do
                            role_hash[:groups] = []
                            role_hash2[:groups] = []
                          end

                          it 'renders error' do
                            put :update, params: params, format: :json
                            expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                            expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => '{message: :blank, nested_field: :groups}', 'code' => 'invalid_value')
                          end

                          context 'when groups are not empty' do
                            before do
                              role_hash[:groups] = [group1.id, group2.id]
                              role_hash2[:groups] = [group3.id]
                            end

                            it 'updates the agent' do
                              put :update, params: params, format: :json
                              expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                              expect(parsed_response['agent']['member_of']).to eq([group1.id, group2.id])
                              expect(parsed_response['agent']['observer_of']).to eq([group3.id])
                              expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'specified_groups', 'groups' => [group1.id, group2.id], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                              expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'specified_groups', 'groups' => [group3.id], 'workspace_id' => client.display_id })
                              expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'specified_groups', 'groups' => [group3.id], 'workspace_id' => client2.display_id })
                              expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id, client2.display_id])
                            end

                            context 'when member_of does not contain the groups' do
                              before do
                                params[:member_of] = [group1.id]
                                role_hash[:groups] = [group1.id, group2.id]
                                role_hash2[:groups] = [group3.id]
                              end

                              it 'renders error' do
                                put :update, params: params, format: :json
                                expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                                expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => 'Cannot assign roles to groups the agent is not a member of', 'code' => 'invalid_value', 'nested_field' => 'roles.groups')
                              end
                            end

                            context 'when admin role is passed' do
                              before do
                                role_hash[:role_id] = admin_role.id
                              end

                              it 'renders error' do
                                put :update, params: params, format: :json
                                expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                                expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => 'Admin roles can only have assignment scope as entire_helpdesk.', 'code' => 'invalid_value', 'nested_field' => 'roles.role_id')
                              end
                            end

                            context 'when invalid group id is passed' do
                              let(:invalid_group_id) { Faker::Number.number }

                              before do
                                role_hash[:groups] = [invalid_group_id]
                                role_hash2[:groups] = [invalid_group_id]
                              end

                              it 'renders error' do
                                put :update, params: params, format: :json
                                expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                                expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => "There are no records matching the ids: '#{invalid_group_id}'", 'code' => 'invalid_value', 'nested_field' => 'roles.groups')
                              end
                            end
                          end
                        end
                      end
                    end
                  end

                  context 'when multiple workspace ids are passed' do
                    before do
                      role_hash[:workspace_ids] = [client.display_id, client2.display_id]
                      role_hash2[:workspace_ids] = [client3.display_id, client4.display_id]
                      params[:workspace_ids] = [client.display_id, client2.display_id, client3.display_id, client4.display_id]
                    end

                    it 'updates the agent' do
                      put :update, params: params, format: :json
                      expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                      expect(parsed_response['agent']['member_of']).to eq([group1.id, group2.id])
                      expect(parsed_response['agent']['observer_of']).to eq([group3.id])
                      expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client.display_id })
                      expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client2.display_id })
                      expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client3.display_id })
                      expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client4.display_id })
                      expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id, client2.display_id, client3.display_id, client4.display_id])
                    end

                    context 'when assignment_scope is member_groups' do
                      before do
                        role_hash[:assignment_scope] = 'member_groups'
                        role_hash2[:assignment_scope] = 'member_groups'
                      end

                      it 'updates the agent' do
                        put :update, params: params, format: :json
                        expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                        expect(parsed_response['agent']['member_of']).to eq([group1.id, group2.id])
                        expect(parsed_response['agent']['observer_of']).to eq([group3.id])
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'member_groups', 'groups' => [], 'workspace_id' => client.display_id })
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'member_groups', 'groups' => [], 'workspace_id' => client2.display_id })
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'member_groups', 'groups' => [], 'workspace_id' => client3.display_id })
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'member_groups', 'groups' => [], 'workspace_id' => client4.display_id })
                        expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id, client2.display_id, client3.display_id, client4.display_id])
                      end
                    end

                    context 'when assignment_scope is specified_groups' do
                      before do
                        role_hash[:assignment_scope] = 'specified_groups'
                        role_hash2[:assignment_scope] = 'specified_groups'
                      end

                      context 'when groups are not passed' do
                        it 'renders error' do
                          put :update, params: params, format: :json
                          expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                          expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => '{message: :groups_mandatory_for_assignment_scope, code: :missing_field, nested_field: :groups}', 'code' => 'invalid_value')
                        end
                      end

                      context 'when groups are passed' do
                        context 'when groups are empty' do
                          before do
                            role_hash[:groups] = []
                            role_hash2[:groups] = []
                          end

                          it 'renders error' do
                            put :update, params: params, format: :json
                            expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                            expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => '{message: :blank, nested_field: :groups}', 'code' => 'invalid_value')
                          end

                          context 'when groups are not empty' do
                            before do
                              role_hash[:groups] = [group1.id, group2.id]
                              role_hash2[:groups] = [group3.id]
                            end

                            it 'updates the agent' do
                              put :update, params: params, format: :json
                              expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                              expect(parsed_response['agent']['member_of']).to eq([group1.id, group2.id])
                              expect(parsed_response['agent']['observer_of']).to eq([group3.id])
                              expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'specified_groups', 'groups' => [group1.id, group2.id], 'workspace_id' => client.display_id })
                              expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'specified_groups', 'groups' => [group1.id, group2.id], 'workspace_id' => client2.display_id })
                              expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'specified_groups', 'groups' => [group3.id], 'workspace_id' => client3.display_id })
                              expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'specified_groups', 'groups' => [group3.id], 'workspace_id' => client4.display_id })
                              expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id, client2.display_id, client3.display_id, client4.display_id])
                            end

                            context 'when member_of does not contain the groups' do
                              before do
                                params[:member_of] = [group1.id]
                                role_hash[:groups] = [group1.id, group2.id]
                                role_hash2[:groups] = [group3.id]
                              end

                              it 'renders error' do
                                put :update, params: params, format: :json
                                expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                                expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => 'Cannot assign roles to groups the agent is not a member of', 'code' => 'invalid_value', 'nested_field' => 'roles.groups')
                              end
                            end

                            context 'when admin role is passed' do
                              before do
                                role_hash[:role_id] = admin_role.id
                              end

                              it 'renders error' do
                                put :update, params: params, format: :json
                                expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                                expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => 'Admin roles can only have assignment scope as entire_helpdesk.', 'code' => 'invalid_value', 'nested_field' => 'roles.role_id')
                              end
                            end

                            context 'when invalid group id is passed' do
                              let(:invalid_group_id) { Faker::Number.number }

                              before do
                                role_hash[:groups] = [invalid_group_id]
                                role_hash2[:groups] = [invalid_group_id]
                              end

                              it 'renders error' do
                                put :update, params: params, format: :json
                                expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                                expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => "There are no records matching the ids: '#{invalid_group_id}'", 'code' => 'invalid_value', 'nested_field' => 'roles.groups')
                              end
                            end
                          end
                        end
                      end
                    end
                  end
                end
              end
            end
          end

          context 'when agent has roles' do
            context 'when agent has access to all workspaces' do
              let(:workspace_info) do
                [
                  {
                    workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID,
                    observer_of: [],
                    member_of: [],
                    roles: [{ role_id: agent_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk'], group_id: nil }, { role_id: admin_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk'], group_id: nil }]
                  }
                ]
              end
              let!(:user) do
                add_agent(@account, { workspace_info: workspace_info })
              end

              context 'when group is passed' do
                let(:params) do
                  {
                    id: user.id,
                    member_of: [group1.id, group2.id]
                  }
                end

                it 'updates the agent' do
                  put :update, params: params, format: :json
                  expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                  expect(parsed_response['agent']['member_of']).to eq([group1.id, group2.id])
                  expect(parsed_response['agent']['observer_of']).to eq([])
                  expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                  expect(parsed_response['agent']['roles']).to include({ 'role_id' => admin_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                end

                context 'when workspace_ids is empty' do
                  before do
                    params[:workspace_ids] = []
                  end

                  it 'updates the agent' do
                    put :update, params: params, format: :json
                    expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                    expect(parsed_response['agent']['member_of']).to eq([group1.id, group2.id])
                    expect(parsed_response['agent']['observer_of']).to eq([])
                    expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                    expect(parsed_response['agent']['roles']).to include({ 'role_id' => admin_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                  end
                end
              end

              context 'when role is passed' do
                let(:params) do
                  {
                    id: user.id,
                    roles: [role_hash]
                  }
                end

                context 'when workspace_ids is not passed' do
                  context 'when workspace_id is passed in role hash' do
                    context 'when global workspace id is passed' do
                      before do
                        role_hash[:workspace_id] = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
                      end

                      it 'updates the agent' do
                        put :update, params: params, format: :json
                        expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                        expect(parsed_response['agent']['roles']).to eq([{ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }])
                        expect(parsed_response['agent']['member_of']).to be_empty
                        expect(parsed_response['agent']['observer_of']).to be_empty
                        expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID])
                      end
                    end

                    context 'when client workspace id is passed' do
                      before do
                        role_hash[:workspace_id] = client.display_id
                      end

                      it 'renders error' do
                        put :update, params: params, format: :json
                        expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                        expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => "Agent not part of the workspaces [#{client.display_id}]", 'code' => 'invalid_value', 'nested_field' => 'roles.workspaces')
                      end
                    end
                  end

                  context 'when workspace_ids is passed in role hash' do
                    context 'when global workspace id is passed' do
                      before do
                        role_hash[:workspace_ids] = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
                      end

                      it 'updates the agent' do
                        put :update, params: params, format: :json
                        expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                        expect(parsed_response['agent']['roles']).to eq([{ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }])
                        expect(parsed_response['agent']['member_of']).to be_empty
                        expect(parsed_response['agent']['observer_of']).to be_empty
                        expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID])
                      end
                    end

                    context 'when client workspace id is passed' do
                      before do
                        role_hash[:workspace_ids] = [client.display_id]
                      end

                      it 'renders error' do
                        put :update, params: params, format: :json
                        expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                        expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => "Agent not part of the workspaces [#{client.display_id}]", 'code' => 'invalid_value', 'nested_field' => 'roles.workspaces')
                      end
                    end

                    context 'when multiple workspace ids are passed' do
                      before do
                        role_hash[:workspace_ids] = [client.display_id, client2.display_id, client3.display_id, client4.display_id]
                      end

                      it 'renders error' do
                        put :update, params: params, format: :json
                        expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                        expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => "Agent not part of the workspaces [#{client.display_id}, #{client2.display_id}, #{client3.display_id}, #{client4.display_id}]", 'code' => 'invalid_value', 'nested_field' => 'roles.workspaces')
                      end
                    end
                  end

                  context 'when both workspace_id and workspace_ids are passed in role hash' do
                    before do
                      role_hash[:workspace_id] = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
                      role_hash[:workspace_ids] = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
                    end

                    it 'renders error' do
                      put :update, params: params, format: :json
                      expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                      expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => 'Request must contain either workspace_id or workspace_ids', 'code' => 'invalid_value')
                    end
                  end
                end

                context 'when workspace_ids is passed' do
                  context 'when workspace_id is passed in role hash' do
                    context 'when global workspace id is passed' do
                      before do
                        role_hash[:workspace_id] = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
                        params[:workspace_ids] = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
                      end

                      it 'updates the agent' do
                        put :update, params: params, format: :json
                        expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                        expect(parsed_response['agent']['roles']).to eq([{ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }])
                        expect(parsed_response['agent']['member_of']).to be_empty
                        expect(parsed_response['agent']['observer_of']).to be_empty
                        expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID])
                      end
                    end

                    context 'when client workspace id is passed' do
                      before do
                        role_hash[:workspace_id] = client.display_id
                        params[:workspace_ids] = [client.display_id]
                      end

                      it 'updates the agent' do
                        put :update, params: params, format: :json
                        expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                        expect(parsed_response['agent']['roles']).to eq([{ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client.display_id }])
                        expect(parsed_response['agent']['member_of']).to be_empty
                        expect(parsed_response['agent']['observer_of']).to be_empty
                        expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id])
                      end
                    end
                  end

                  context 'when workspace_ids is passed in role hash' do
                    context 'when global workspace id is passed' do
                      before do
                        role_hash[:workspace_ids] = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
                        params[:workspace_ids] = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
                      end

                      it 'updates the agent' do
                        put :update, params: params, format: :json
                        expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                        expect(parsed_response['agent']['roles']).to eq([{ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }])
                        expect(parsed_response['agent']['member_of']).to be_empty
                        expect(parsed_response['agent']['observer_of']).to be_empty
                        expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID])
                      end
                    end

                    context 'when client workspace id is passed' do
                      before do
                        role_hash[:workspace_ids] = [client.display_id]
                        params[:workspace_ids] = [client.display_id]
                      end

                      it 'updates the agent' do
                        put :update, params: params, format: :json
                        expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                        expect(parsed_response['agent']['roles']).to eq([{ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client.display_id }])
                        expect(parsed_response['agent']['member_of']).to be_empty
                        expect(parsed_response['agent']['observer_of']).to be_empty
                        expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id])
                      end
                    end

                    context 'when multiple workspace ids are passed' do
                      before do
                        role_hash[:workspace_ids] = [client.display_id, client2.display_id, client3.display_id, client4.display_id]
                        params[:workspace_ids] = [client.display_id, client2.display_id, client3.display_id, client4.display_id]
                      end

                      it 'updates the agent' do
                        put :update, params: params, format: :json
                        expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client.display_id })
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client2.display_id })
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client3.display_id })
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client4.display_id })
                        expect(parsed_response['agent']['member_of']).to be_empty
                        expect(parsed_response['agent']['observer_of']).to be_empty
                        expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id, client2.display_id, client3.display_id, client4.display_id])
                      end
                    end
                  end
                end
              end

              context 'when multiple roles are passed' do
                let(:params) do
                  {
                    id: user.id,
                    roles: [role_hash, role_hash2]
                  }
                end

                context 'when workspace_ids is not passed' do
                  context 'when workspace_id is passed in role hash' do
                    context 'when global workspace id is passed' do
                      before do
                        role_hash[:workspace_id] = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
                        role_hash2[:workspace_id] = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
                      end

                      it 'updates the agent' do
                        put :update, params: params, format: :json
                        expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                        expect(parsed_response['agent']['member_of']).to be_empty
                        expect(parsed_response['agent']['observer_of']).to be_empty
                        expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID])
                      end
                    end

                    context 'when client workspace id is passed' do
                      before do
                        role_hash[:workspace_id] = client.display_id
                        role_hash2[:workspace_id] = client.display_id
                      end

                      it 'renders error' do
                        put :update, params: params, format: :json
                        expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                        expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => "Agent not part of the workspaces [#{client.display_id}]", 'code' => 'invalid_value', 'nested_field' => 'roles.workspaces')
                      end
                    end

                    context 'when multiple workspace ids are passed' do
                      before do
                        role_hash[:workspace_id] = client.display_id
                        role_hash2[:workspace_id] = client2.display_id
                      end

                      it 'renders error' do
                        put :update, params: params, format: :json
                        expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                        expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => "Agent not part of the workspaces [#{client.display_id}, #{client2.display_id}]", 'code' => 'invalid_value', 'nested_field' => 'roles.workspaces')
                      end
                    end

                    context 'when both global workspace id and client workspace id are passed' do
                      before do
                        role_hash[:workspace_id] = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
                        role_hash2[:workspace_id] = client.display_id
                      end

                      it 'renders error' do
                        put :update, params: params, format: :json
                        expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                        expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => "Agent not part of the workspaces [#{client.display_id}]", 'code' => 'invalid_value', 'nested_field' => 'roles.workspaces')
                      end
                    end
                  end

                  context 'when workspace_ids is passed in role hash' do
                    context 'when global workspace id is passed' do
                      before do
                        role_hash[:workspace_ids] = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
                        role_hash2[:workspace_ids] = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
                      end

                      it 'updates the agent' do
                        put :update, params: params, format: :json
                        expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                        expect(parsed_response['agent']['member_of']).to be_empty
                        expect(parsed_response['agent']['observer_of']).to be_empty
                        expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID])
                      end
                    end

                    context 'when client workspace id is passed' do
                      before do
                        role_hash[:workspace_ids] = [client.display_id]
                        role_hash2[:workspace_ids] = [client.display_id]
                      end

                      it 'renders error' do
                        put :update, params: params, format: :json
                        expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                        expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => "Agent not part of the workspaces [#{client.display_id}]", 'code' => 'invalid_value', 'nested_field' => 'roles.workspaces')
                      end
                    end

                    context 'when multiple workspace ids are passed' do
                      before do
                        role_hash[:workspace_ids] = [client.display_id, client2.display_id]
                        role_hash2[:workspace_ids] = [client3.display_id, client4.display_id]
                      end

                      it 'renders error' do
                        put :update, params: params, format: :json
                        expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                        expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => "Agent not part of the workspaces [#{client.display_id}, #{client2.display_id}, #{client3.display_id}, #{client4.display_id}]", 'code' => 'invalid_value', 'nested_field' => 'roles.workspaces')
                      end
                    end

                    context 'when both global workspace id and client workspace id are passed' do
                      before do
                        role_hash[:workspace_ids] = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
                        role_hash2[:workspace_ids] = [client.display_id]
                      end

                      it 'renders error' do
                        put :update, params: params, format: :json
                        expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                        expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => "Agent not part of the workspaces [#{client.display_id}]", 'code' => 'invalid_value', 'nested_field' => 'roles.workspaces')
                      end
                    end
                  end
                end

                context 'when workspace_ids is passed' do
                  context 'when workspace_id is passed in role hash' do
                    context 'when global workspace id is passed' do
                      before do
                        role_hash[:workspace_id] = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
                        role_hash2[:workspace_id] = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
                        params[:workspace_ids] = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
                      end

                      it 'updates the agent' do
                        put :update, params: params, format: :json
                        expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                        expect(parsed_response['agent']['member_of']).to be_empty
                        expect(parsed_response['agent']['observer_of']).to be_empty
                        expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID])
                      end
                    end

                    context 'when client workspace id is passed' do
                      before do
                        role_hash[:workspace_id] = client.display_id
                        role_hash2[:workspace_id] = client.display_id
                        params[:workspace_ids] = [client.display_id]
                      end

                      it 'updates the agent' do
                        put :update, params: params, format: :json
                        expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client.display_id })
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client.display_id })
                        expect(parsed_response['agent']['member_of']).to be_empty
                        expect(parsed_response['agent']['observer_of']).to be_empty
                        expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id])
                      end
                    end

                    context 'when multiple workspace ids are passed' do
                      before do
                        role_hash[:workspace_id] = client.display_id
                        role_hash2[:workspace_id] = client2.display_id
                        params[:workspace_ids] = [client.display_id, client2.display_id]
                      end

                      it 'updates the agent' do
                        put :update, params: params, format: :json
                        expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client.display_id })
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client2.display_id })
                        expect(parsed_response['agent']['member_of']).to be_empty
                        expect(parsed_response['agent']['observer_of']).to be_empty
                        expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id, client2.display_id])
                      end
                    end

                    context 'when both global workspace id and client workspace id are passed' do
                      before do
                        role_hash[:workspace_id] = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
                        role_hash2[:workspace_id] = client.display_id
                        params[:workspace_ids] = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id]
                      end

                      it 'updates the agent' do
                        put :update, params: params, format: :json
                        expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client.display_id })
                        expect(parsed_response['agent']['member_of']).to be_empty
                        expect(parsed_response['agent']['observer_of']).to be_empty
                        expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id])
                      end
                    end
                  end

                  context 'when workspace_ids is passed in role hash' do
                    context 'when global workspace id is passed' do
                      before do
                        role_hash[:workspace_ids] = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
                        role_hash2[:workspace_ids] = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
                        params[:workspace_ids] = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
                      end

                      it 'updates the agent' do
                        put :update, params: params, format: :json
                        expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                        expect(parsed_response['agent']['member_of']).to be_empty
                        expect(parsed_response['agent']['observer_of']).to be_empty
                        expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID])
                      end
                    end

                    context 'when client workspace id is passed' do
                      before do
                        role_hash[:workspace_ids] = [client.display_id]
                        role_hash2[:workspace_ids] = [client.display_id]
                        params[:workspace_ids] = [client.display_id]
                      end

                      it 'updates the agent' do
                        put :update, params: params, format: :json
                        expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client.display_id })
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client.display_id })
                        expect(parsed_response['agent']['member_of']).to be_empty
                        expect(parsed_response['agent']['observer_of']).to be_empty
                        expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id])
                      end
                    end

                    context 'when multiple workspace ids are passed' do
                      before do
                        role_hash[:workspace_ids] = [client.display_id, client2.display_id]
                        role_hash2[:workspace_ids] = [client3.display_id, client4.display_id]
                        params[:workspace_ids] = [client.display_id, client2.display_id, client3.display_id, client4.display_id]
                      end

                      it 'updates the agent' do
                        put :update, params: params, format: :json
                        expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client.display_id })
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client2.display_id })
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client3.display_id })
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client4.display_id })
                        expect(parsed_response['agent']['member_of']).to be_empty
                        expect(parsed_response['agent']['observer_of']).to be_empty
                        expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id, client2.display_id, client3.display_id, client4.display_id])
                      end
                    end

                    context 'when both global workspace id and client workspace id are passed' do
                      before do
                        role_hash[:workspace_ids] = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
                        role_hash2[:workspace_ids] = [client.display_id, client2.display_id]
                        params[:workspace_ids] = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id, client2.display_id]
                      end

                      it 'updates the agent' do
                        put :update, params: params, format: :json
                        expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client.display_id })
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client2.display_id })
                        expect(parsed_response['agent']['member_of']).to be_empty
                        expect(parsed_response['agent']['observer_of']).to be_empty
                        expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id, client2.display_id])
                      end
                    end
                  end
                end
              end

              context 'when group and roles are passed' do
                let(:params) do
                  {
                    id: user.id,
                    member_of: [group1.id, group2.id],
                    observer_of: [group3.id],
                    roles: [role_hash, role_hash2]
                  }
                end

                context 'when workspace_ids is not passed' do
                  context 'when workspace_id is passed in role hash' do
                    context 'when global workspace id is passed' do
                      before do
                        role_hash[:workspace_id] = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
                        role_hash2[:workspace_id] = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
                      end

                      it 'updates the agent' do
                        put :update, params: params, format: :json
                        expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                        expect(parsed_response['agent']['member_of']).to eq([group1.id, group2.id])
                        expect(parsed_response['agent']['observer_of']).to eq([group3.id])
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                        expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID])
                      end
                    end

                    context 'when client workspace id is passed' do
                      before do
                        role_hash[:workspace_id] = client.display_id
                        role_hash2[:workspace_id] = client.display_id
                      end

                      it 'renders error' do
                        put :update, params: params, format: :json
                        expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                        expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => "Agent not part of the workspaces [#{client.display_id}]", 'code' => 'invalid_value', 'nested_field' => 'roles.workspaces')
                      end
                    end

                    context 'when multiple workspace ids are passed' do
                      before do
                        role_hash[:workspace_id] = client.display_id
                        role_hash2[:workspace_id] = client2.display_id
                      end

                      it 'renders error' do
                        put :update, params: params, format: :json
                        expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                        expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => "Agent not part of the workspaces [#{client.display_id}, #{client2.display_id}]", 'code' => 'invalid_value', 'nested_field' => 'roles.workspaces')
                      end
                    end

                    context 'when both global workspace id and client workspace id are passed' do
                      before do
                        role_hash[:workspace_id] = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
                        role_hash2[:workspace_id] = client.display_id
                      end

                      it 'renders error' do
                        put :update, params: params, format: :json
                        expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                        expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => "Agent not part of the workspaces [#{client.display_id}]", 'code' => 'invalid_value', 'nested_field' => 'roles.workspaces')
                      end
                    end
                  end

                  context 'when workspace_ids is passed in role hash' do
                    context 'when global workspace id is passed' do
                      before do
                        role_hash[:workspace_ids] = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
                        role_hash2[:workspace_ids] = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
                      end

                      it 'updates the agent' do
                        put :update, params: params, format: :json
                        expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                        expect(parsed_response['agent']['member_of']).to eq([group1.id, group2.id])
                        expect(parsed_response['agent']['observer_of']).to eq([group3.id])
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                        expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID])
                      end
                    end

                    context 'when client workspace id is passed' do
                      before do
                        role_hash[:workspace_ids] = [client.display_id]
                        role_hash2[:workspace_ids] = [client2.display_id]
                      end

                      it 'renders error' do
                        put :update, params: params, format: :json
                        expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                        expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => "Agent not part of the workspaces [#{client.display_id}, #{client2.display_id}]", 'code' => 'invalid_value', 'nested_field' => 'roles.workspaces')
                      end
                    end

                    context 'when both global workspace id and client workspace id are passed' do
                      before do
                        role_hash[:workspace_ids] = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
                        role_hash2[:workspace_ids] = [client.display_id, client2.display_id]
                      end

                      it 'renders error' do
                        put :update, params: params, format: :json
                        expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                        expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => "Agent not part of the workspaces [#{client.display_id}, #{client2.display_id}]", 'code' => 'invalid_value', 'nested_field' => 'roles.workspaces')
                      end
                    end
                  end
                end

                context 'when workspace_ids is passed' do
                  context 'when workspace_id is passed in role hash' do
                    context 'when global workspace id is passed' do
                      before do
                        role_hash[:workspace_id] = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
                        role_hash2[:workspace_id] = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
                        params[:workspace_ids] = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
                      end

                      it 'updates the agent' do
                        put :update, params: params, format: :json
                        expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                        expect(parsed_response['agent']['member_of']).to eq([group1.id, group2.id])
                        expect(parsed_response['agent']['observer_of']).to eq([group3.id])
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                        expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID])
                      end

                      context 'when assignment_scope is member_groups' do
                        before do
                          role_hash[:assignment_scope] = 'member_groups'
                          role_hash2[:assignment_scope] = 'member_groups'
                        end

                        it 'updates the agent' do
                          put :update, params: params, format: :json
                          expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                          expect(parsed_response['agent']['member_of']).to eq([group1.id, group2.id])
                          expect(parsed_response['agent']['observer_of']).to eq([group3.id])
                          expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'member_groups', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                          expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'member_groups', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                          expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID])
                        end
                      end

                      context 'when assignment_scope is specified_groups' do
                        before do
                          role_hash[:assignment_scope] = 'specified_groups'
                          role_hash2[:assignment_scope] = 'specified_groups'
                        end

                        context 'when groups are not passed' do
                          it 'renders error' do
                            put :update, params: params, format: :json
                            expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                            expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => '{message: :groups_mandatory_for_assignment_scope, code: :missing_field, nested_field: :groups}', 'code' => 'invalid_value')
                          end
                        end

                        context 'when groups are passed' do
                          context 'when groups are empty' do
                            before do
                              role_hash[:groups] = []
                              role_hash2[:groups] = []
                            end

                            it 'renders error' do
                              put :update, params: params, format: :json
                              expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                              expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => '{message: :blank, nested_field: :groups}', 'code' => 'invalid_value')
                            end
                          end

                          context 'when groups are not empty' do
                            before do
                              role_hash[:groups] = [group1.id, group2.id]
                              role_hash2[:groups] = [group3.id]
                            end

                            it 'updates the agent' do
                              put :update, params: params, format: :json
                              expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                              expect(parsed_response['agent']['member_of']).to eq([group1.id, group2.id])
                              expect(parsed_response['agent']['observer_of']).to eq([group3.id])
                              expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'specified_groups', 'groups' => [group1.id, group2.id], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                              expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'specified_groups', 'groups' => [group3.id], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                              expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID])
                            end

                            context 'when member_of does not contain the groups' do
                              before do
                                params[:member_of] = [group1.id]
                                role_hash[:groups] = [group1.id, group2.id]
                                role_hash2[:groups] = [group3.id]
                              end

                              it 'renders error' do
                                put :update, params: params, format: :json
                                expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                                expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => 'Cannot assign roles to groups the agent is not a member of', 'code' => 'invalid_value', 'nested_field' => 'roles.groups')
                              end
                            end

                            context 'when admin role is passed' do
                              before do
                                role_hash[:role_id] = admin_role.id
                              end

                              it 'renders error' do
                                put :update, params: params, format: :json
                                expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                                expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => 'Admin roles can only have assignment scope as entire_helpdesk.', 'code' => 'invalid_value', 'nested_field' => 'roles.role_id')
                              end
                            end

                            context 'when invalid group id is passed' do
                              let(:invalid_group_id) { Faker::Number.number }

                              before do
                                role_hash[:groups] = [invalid_group_id]
                                role_hash2[:groups] = [invalid_group_id]
                              end

                              it 'renders error' do
                                put :update, params: params, format: :json
                                expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                                expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => "There are no records matching the ids: '#{invalid_group_id}'", 'code' => 'invalid_value', 'nested_field' => 'roles.groups')
                              end
                            end
                          end
                        end
                      end
                    end

                    context 'when client workspace id is passed' do
                      before do
                        role_hash[:workspace_id] = client.display_id
                        role_hash2[:workspace_id] = client2.display_id
                        params[:workspace_ids] = [client.display_id, client2.display_id]
                      end

                      it 'updates the agent' do
                        put :update, params: params, format: :json
                        expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                        expect(parsed_response['agent']['member_of']).to eq([group1.id, group2.id])
                        expect(parsed_response['agent']['observer_of']).to eq([group3.id])
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client.display_id })
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client2.display_id })
                        expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id, client2.display_id])
                      end

                      context 'when assignment_scope is member_groups' do
                        before do
                          role_hash[:assignment_scope] = 'member_groups'
                          role_hash2[:assignment_scope] = 'member_groups'
                        end

                        it 'updates the agent' do
                          put :update, params: params, format: :json
                          expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                          expect(parsed_response['agent']['member_of']).to eq([group1.id, group2.id])
                          expect(parsed_response['agent']['observer_of']).to eq([group3.id])
                          expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'member_groups', 'groups' => [], 'workspace_id' => client.display_id })
                          expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'member_groups', 'groups' => [], 'workspace_id' => client2.display_id })
                          expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id, client2.display_id])
                        end
                      end

                      context 'when assignment_scope is specified_groups' do
                        before do
                          role_hash[:assignment_scope] = 'specified_groups'
                          role_hash2[:assignment_scope] = 'specified_groups'
                        end

                        context 'when groups are not passed' do
                          it 'renders error' do
                            put :update, params: params, format: :json
                            expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                            expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => '{message: :groups_mandatory_for_assignment_scope, code: :missing_field, nested_field: :groups}', 'code' => 'invalid_value')
                          end
                        end

                        context 'when groups are passed' do
                          context 'when groups are empty' do
                            before do
                              role_hash[:groups] = []
                              role_hash2[:groups] = []
                            end

                            it 'renders error' do
                              put :update, params: params, format: :json
                              expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                              expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => '{message: :blank, nested_field: :groups}', 'code' => 'invalid_value')
                            end
                          end

                          context 'when groups are not empty' do
                            before do
                              role_hash[:groups] = [group1.id, group2.id]
                              role_hash2[:groups] = [group3.id]
                            end

                            it 'updates the agent' do
                              put :update, params: params, format: :json
                              expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                              expect(parsed_response['agent']['member_of']).to eq([group1.id, group2.id])
                              expect(parsed_response['agent']['observer_of']).to eq([group3.id])
                              expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'specified_groups', 'groups' => [group1.id, group2.id], 'workspace_id' => client.display_id })
                              expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'specified_groups', 'groups' => [group3.id], 'workspace_id' => client2.display_id })
                              expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id, client2.display_id])
                            end

                            context 'when member_of does not contain the groups' do
                              before do
                                params[:member_of] = [group1.id]
                                role_hash[:groups] = [group1.id, group2.id]
                                role_hash2[:groups] = [group3.id]
                              end

                              it 'renders error' do
                                put :update, params: params, format: :json
                                expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                                expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => 'Cannot assign roles to groups the agent is not a member of', 'code' => 'invalid_value', 'nested_field' => 'roles.groups')
                              end
                            end

                            context 'when admin role is passed' do
                              before do
                                role_hash[:role_id] = admin_role.id
                              end

                              it 'renders error' do
                                put :update, params: params, format: :json
                                expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                                expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => 'Admin roles can only have assignment scope as entire_helpdesk.', 'code' => 'invalid_value', 'nested_field' => 'roles.role_id')
                              end
                            end

                            context 'when invalid group id is passed' do
                              let(:invalid_group_id) { Faker::Number.number }

                              before do
                                role_hash[:groups] = [invalid_group_id]
                                role_hash2[:groups] = [invalid_group_id]
                              end

                              it 'renders error' do
                                put :update, params: params, format: :json
                                expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                                expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => "There are no records matching the ids: '#{invalid_group_id}'", 'code' => 'invalid_value', 'nested_field' => 'roles.groups')
                              end
                            end
                          end
                        end
                      end
                    end

                    context 'when both global workspace id and client workspace id are passed' do
                      before do
                        role_hash[:workspace_id] = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
                        role_hash2[:workspace_id] = client.display_id
                        params[:workspace_ids] = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id]
                      end

                      it 'updates the agent' do
                        put :update, params: params, format: :json
                        expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                        expect(parsed_response['agent']['member_of']).to eq([group1.id, group2.id])
                        expect(parsed_response['agent']['observer_of']).to eq([group3.id])
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client.display_id })
                        expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id])
                      end

                      context 'when assignment_scope is member_groups' do
                        before do
                          role_hash[:assignment_scope] = 'member_groups'
                          role_hash2[:assignment_scope] = 'member_groups'
                        end

                        it 'updates the agent' do
                          put :update, params: params, format: :json
                          expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                          expect(parsed_response['agent']['member_of']).to eq([group1.id, group2.id])
                          expect(parsed_response['agent']['observer_of']).to eq([group3.id])
                          expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'member_groups', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                          expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'member_groups', 'groups' => [], 'workspace_id' => client.display_id })
                          expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id])
                        end
                      end

                      context 'when assignment_scope is specified_groups' do
                        before do
                          role_hash[:assignment_scope] = 'specified_groups'
                          role_hash2[:assignment_scope] = 'specified_groups'
                        end

                        context 'when groups are not passed' do
                          it 'renders error' do
                            put :update, params: params, format: :json
                            expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                            expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => '{message: :groups_mandatory_for_assignment_scope, code: :missing_field, nested_field: :groups}', 'code' => 'invalid_value')
                          end
                        end

                        context 'when groups are passed' do
                          context 'when groups are empty' do
                            before do
                              role_hash[:groups] = []
                              role_hash2[:groups] = []
                            end

                            it 'renders error' do
                              put :update, params: params, format: :json
                              expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                              expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => '{message: :blank, nested_field: :groups}', 'code' => 'invalid_value')
                            end
                          end

                          context 'when groups are not empty' do
                            before do
                              role_hash[:groups] = [group1.id, group2.id]
                              role_hash2[:groups] = [group3.id]
                            end

                            it 'updates the agent' do
                              put :update, params: params, format: :json
                              expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                              expect(parsed_response['agent']['member_of']).to eq([group1.id, group2.id])
                              expect(parsed_response['agent']['observer_of']).to eq([group3.id])
                              expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'specified_groups', 'groups' => [group1.id, group2.id], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                              expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'specified_groups', 'groups' => [group3.id], 'workspace_id' => client.display_id })
                              expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id])
                            end

                            context 'when member_of does not contain the groups' do
                              before do
                                params[:member_of] = [group1.id]
                                role_hash[:groups] = [group1.id, group2.id]
                                role_hash2[:groups] = [group3.id]
                              end

                              it 'renders error' do
                                put :update, params: params, format: :json
                                expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                                expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => 'Cannot assign roles to groups the agent is not a member of', 'code' => 'invalid_value', 'nested_field' => 'roles.groups')
                              end
                            end

                            context 'when admin role is passed' do
                              before do
                                role_hash[:role_id] = admin_role.id
                              end

                              it 'renders error' do
                                put :update, params: params, format: :json
                                expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                                expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => 'Admin roles can only have assignment scope as entire_helpdesk.', 'code' => 'invalid_value', 'nested_field' => 'roles.role_id')
                              end
                            end

                            context 'when invalid group id is passed' do
                              let(:invalid_group_id) { Faker::Number.number }

                              before do
                                role_hash[:groups] = [invalid_group_id]
                                role_hash2[:groups] = [invalid_group_id]
                              end

                              it 'renders error' do
                                put :update, params: params, format: :json
                                expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                                expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => "There are no records matching the ids: '#{invalid_group_id}'", 'code' => 'invalid_value', 'nested_field' => 'roles.groups')
                              end
                            end
                          end
                        end
                      end
                    end

                    context 'when multiple workspace ids are passed' do
                      before do
                        role_hash[:workspace_id] = client.display_id
                        role_hash2[:workspace_id] = client2.display_id
                        params[:workspace_ids] = [client.display_id, client2.display_id]
                      end

                      it 'updates the agent' do
                        put :update, params: params, format: :json
                        expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                        expect(parsed_response['agent']['member_of']).to eq([group1.id, group2.id])
                        expect(parsed_response['agent']['observer_of']).to eq([group3.id])
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client.display_id })
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client2.display_id })
                        expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id, client2.display_id])
                      end

                      context 'when assignment_scope is member_groups' do
                        before do
                          role_hash[:assignment_scope] = 'member_groups'
                          role_hash2[:assignment_scope] = 'member_groups'
                        end

                        it 'updates the agent' do
                          put :update, params: params, format: :json
                          expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                          expect(parsed_response['agent']['member_of']).to eq([group1.id, group2.id])
                          expect(parsed_response['agent']['observer_of']).to eq([group3.id])
                          expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'member_groups', 'groups' => [], 'workspace_id' => client.display_id })
                          expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'member_groups', 'groups' => [], 'workspace_id' => client2.display_id })
                          expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id, client2.display_id])
                        end
                      end

                      context 'when assignment_scope is specified_groups' do
                        before do
                          role_hash[:assignment_scope] = 'specified_groups'
                          role_hash2[:assignment_scope] = 'specified_groups'
                        end

                        context 'when groups are not passed' do
                          it 'renders error' do
                            put :update, params: params, format: :json
                            expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                            expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => '{message: :groups_mandatory_for_assignment_scope, code: :missing_field, nested_field: :groups}', 'code' => 'invalid_value')
                          end
                        end

                        context 'when groups are passed' do
                          context 'when groups are empty' do
                            before do
                              role_hash[:groups] = []
                              role_hash2[:groups] = []
                            end

                            it 'renders error' do
                              put :update, params: params, format: :json
                              expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                              expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => '{message: :blank, nested_field: :groups}', 'code' => 'invalid_value')
                            end
                          end

                          context 'when groups are not empty' do
                            before do
                              role_hash[:groups] = [group1.id, group2.id]
                              role_hash2[:groups] = [group3.id]
                            end

                            it 'updates the agent' do
                              put :update, params: params, format: :json
                              expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                              expect(parsed_response['agent']['member_of']).to eq([group1.id, group2.id])
                              expect(parsed_response['agent']['observer_of']).to eq([group3.id])
                              expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'specified_groups', 'groups' => [group1.id, group2.id], 'workspace_id' => client.display_id })
                              expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'specified_groups', 'groups' => [group3.id], 'workspace_id' => client2.display_id })
                              expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id, client2.display_id])
                            end

                            context 'when member_of does not contain the groups' do
                              before do
                                params[:member_of] = [group1.id]
                                role_hash[:groups] = [group1.id, group2.id]
                                role_hash2[:groups] = [group3.id]
                              end

                              it 'renders error' do
                                put :update, params: params, format: :json
                                expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                                expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => 'Cannot assign roles to groups the agent is not a member of', 'code' => 'invalid_value', 'nested_field' => 'roles.groups')
                              end
                            end

                            context 'when admin role is passed' do
                              before do
                                role_hash[:role_id] = admin_role.id
                              end

                              it 'renders error' do
                                put :update, params: params, format: :json
                                expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                                expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => 'Admin roles can only have assignment scope as entire_helpdesk.', 'code' => 'invalid_value', 'nested_field' => 'roles.role_id')
                              end
                            end

                            context 'when invalid group id is passed' do
                              let(:invalid_group_id) { Faker::Number.number }

                              before do
                                role_hash[:groups] = [invalid_group_id]
                                role_hash2[:groups] = [invalid_group_id]
                              end

                              it 'renders error' do
                                put :update, params: params, format: :json
                                expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                                expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => "There are no records matching the ids: '#{invalid_group_id}'", 'code' => 'invalid_value', 'nested_field' => 'roles.groups')
                              end
                            end
                          end
                        end
                      end
                    end
                  end

                  context 'when workspace_ids is passed in role hash' do
                    context 'when global workspace id is passed' do
                      before do
                        role_hash[:workspace_ids] = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
                        role_hash2[:workspace_ids] = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
                        params[:workspace_ids] = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
                      end

                      it 'updates the agent' do
                        put :update, params: params, format: :json
                        expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                        expect(parsed_response['agent']['member_of']).to eq([group1.id, group2.id])
                        expect(parsed_response['agent']['observer_of']).to eq([group3.id])
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                        expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID])
                      end
                    end

                    context 'when client workspace id is passed' do
                      before do
                        role_hash[:workspace_ids] = [client.display_id]
                        role_hash2[:workspace_ids] = [client2.display_id]
                        params[:workspace_ids] = [client.display_id, client2.display_id]
                      end

                      it 'updates the agent' do
                        put :update, params: params, format: :json
                        expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                        expect(parsed_response['agent']['member_of']).to eq([group1.id, group2.id])
                        expect(parsed_response['agent']['observer_of']).to eq([group3.id])
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client.display_id })
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client2.display_id })
                        expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id, client2.display_id])
                      end
                    end

                    context 'when multiple workspace ids are passed' do
                      before do
                        role_hash[:workspace_ids] = [client.display_id, client2.display_id]
                        role_hash2[:workspace_ids] = [client3.display_id, client4.display_id]
                        params[:workspace_ids] = [client.display_id, client2.display_id, client3.display_id, client4.display_id]
                      end

                      it 'updates the agent' do
                        put :update, params: params, format: :json
                        expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                        expect(parsed_response['agent']['member_of']).to eq([group1.id, group2.id])
                        expect(parsed_response['agent']['observer_of']).to eq([group3.id])
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client.display_id })
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client2.display_id })
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client3.display_id })
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client4.display_id })
                        expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id, client2.display_id, client3.display_id, client4.display_id])
                      end
                    end

                    context 'when both global workspace id and client workspace id are passed' do
                      before do
                        role_hash[:workspace_ids] = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
                        role_hash2[:workspace_ids] = [client.display_id, client2.display_id]
                        params[:workspace_ids] = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id, client2.display_id]
                      end

                      it 'updates the agent' do
                        put :update, params: params, format: :json
                        expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                        expect(parsed_response['agent']['member_of']).to eq([group1.id, group2.id])
                        expect(parsed_response['agent']['observer_of']).to eq([group3.id])
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client.display_id })
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client2.display_id })
                        expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id, client2.display_id])
                      end
                    end
                  end
                end
              end
            end

            context 'when agent has access to multiple workspaces' do
              let(:workspace_info) do
                [
                  {
                    workspace_id: client.display_id,
                    observer_of: [],
                    member_of: [],
                    roles: [{ role_id: agent_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk'], group_id: nil }]
                  },
                  {
                    workspace_id: client2.display_id,
                    observer_of: [],
                    member_of: [],
                    roles: [{ role_id: agent_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk'], group_id: nil }]
                  },
                  {
                    workspace_id: client3.display_id,
                    observer_of: [],
                    member_of: [],
                    roles: [{ role_id: agent_role2.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk'], group_id: nil }]
                  },
                ]
              end
              let!(:user) do
                add_agent(@account, { workspace_info: workspace_info })
              end

              context 'when group is passed' do
                let(:params) do
                  {
                    id: user.id,
                    member_of: [group1.id, group2.id]
                  }
                end

                it 'updates the agent' do
                  put :update, params: params, format: :json
                  expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                  expect(parsed_response['agent']['member_of']).to eq([group1.id, group2.id])
                  expect(parsed_response['agent']['observer_of']).to eq([])
                  expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client.display_id })
                  expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client2.display_id })
                  expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client3.display_id })
                end

                context 'when workspace_ids is empty' do
                  before do
                    params[:workspace_ids] = []
                  end

                  it 'updates the agent' do
                    put :update, params: params, format: :json
                    expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                    expect(parsed_response['agent']['member_of']).to eq([group1.id, group2.id])
                    expect(parsed_response['agent']['observer_of']).to eq([])
                    expect(parsed_response['agent']['roles']).to be_empty
                    expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID])
                  end
                end
              end

              context 'when role is passed' do
                let(:params) do
                  {
                    id: user.id,
                    roles: [role_hash]
                  }
                end

                context 'when workspace_ids is not passed' do
                  context 'when workspace_id is passed in role hash' do
                    context 'when global workspace id is passed' do
                      before do
                        role_hash[:workspace_id] = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
                      end

                      it 'updates the agent' do
                        put :update, params: params, format: :json
                        expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                        expect(parsed_response['agent']['roles']).to eq([{ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }])
                        expect(parsed_response['agent']['member_of']).to be_empty
                        expect(parsed_response['agent']['observer_of']).to be_empty
                        expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID])
                      end
                    end

                    context 'when client workspace id is passed' do
                      before do
                        role_hash[:workspace_id] = client.display_id
                      end

                      it 'renders error' do
                        put :update, params: params, format: :json
                        expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                        expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => "Agent not part of the workspaces [#{client.display_id}]", 'code' => 'invalid_value', 'nested_field' => 'roles.workspaces')
                      end
                    end
                  end

                  context 'when workspace_ids is passed in role hash' do
                    context 'when global workspace id is passed' do
                      before do
                        role_hash[:workspace_ids] = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
                      end

                      it 'updates the agent' do
                        put :update, params: params, format: :json
                        expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                        expect(parsed_response['agent']['roles']).to eq([{ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }])
                        expect(parsed_response['agent']['member_of']).to be_empty
                        expect(parsed_response['agent']['observer_of']).to be_empty
                        expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID])
                      end
                    end

                    context 'when client workspace id is passed' do
                      before do
                        role_hash[:workspace_ids] = [client.display_id]
                      end

                      it 'renders error' do
                        put :update, params: params, format: :json
                        expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                        expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => "Agent not part of the workspaces [#{client.display_id}]", 'code' => 'invalid_value', 'nested_field' => 'roles.workspaces')
                      end
                    end

                    context 'when multiple workspace ids agent is part of are passed' do
                      before do
                        role_hash[:workspace_ids] = [client.display_id, client2.display_id, client3.display_id]
                      end

                      it 'renders error' do
                        put :update, params: params, format: :json
                        expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                        expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => "Agent not part of the workspaces [#{client.display_id}, #{client2.display_id}, #{client3.display_id}]", 'code' => 'invalid_value', 'nested_field' => 'roles.workspaces')
                      end
                    end
                  end

                  context 'when both workspace_id and workspace_ids are passed in role hash' do
                    before do
                      role_hash[:workspace_id] = client.display_id
                      role_hash[:workspace_ids] = [client.display_id]
                    end

                    it 'renders error' do
                      put :update, params: params, format: :json
                      expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                      expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => 'Request must contain either workspace_id or workspace_ids', 'code' => 'invalid_value')
                    end
                  end
                end

                context 'when workspace_ids is passed' do
                  context 'when workspace_id is passed in role hash' do
                    context 'when global workspace id is passed' do
                      before do
                        role_hash[:workspace_id] = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
                        params[:workspace_ids] = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
                      end

                      it 'updates the agent' do
                        put :update, params: params, format: :json
                        expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                        expect(parsed_response['agent']['roles']).to eq([{ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }])
                        expect(parsed_response['agent']['member_of']).to be_empty
                        expect(parsed_response['agent']['observer_of']).to be_empty
                        expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID])
                      end
                    end

                    context 'when client workspace id is passed' do
                      before do
                        role_hash[:workspace_id] = client.display_id
                        params[:workspace_ids] = [client.display_id]
                      end

                      it 'updates the agent' do
                        put :update, params: params, format: :json
                        expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                        expect(parsed_response['agent']['roles']).to eq([{ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client.display_id }])
                        expect(parsed_response['agent']['member_of']).to be_empty
                        expect(parsed_response['agent']['observer_of']).to be_empty
                        expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id])
                      end
                    end
                  end

                  context 'when workspace_ids is passed in role hash' do
                    context 'when global workspace id is passed' do
                      before do
                        role_hash[:workspace_ids] = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
                        params[:workspace_ids] = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
                      end

                      it 'updates the agent' do
                        put :update, params: params, format: :json
                        expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                        expect(parsed_response['agent']['roles']).to eq([{ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }])
                        expect(parsed_response['agent']['member_of']).to be_empty
                        expect(parsed_response['agent']['observer_of']).to be_empty
                        expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID])
                      end
                    end

                    context 'when client workspace id is passed' do
                      before do
                        role_hash[:workspace_ids] = [client.display_id]
                        params[:workspace_ids] = [client.display_id]
                      end

                      it 'updates the agent' do
                        put :update, params: params, format: :json
                        expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                        expect(parsed_response['agent']['roles']).to eq([{ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client.display_id }])
                        expect(parsed_response['agent']['member_of']).to be_empty
                        expect(parsed_response['agent']['observer_of']).to be_empty
                        expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id])
                      end
                    end

                    context 'when multiple workspace ids are passed' do
                      before do
                        role_hash[:workspace_ids] = [client.display_id, client2.display_id, client3.display_id, client4.display_id]
                        params[:workspace_ids] = [client.display_id, client2.display_id, client3.display_id, client4.display_id]
                      end

                      it 'updates the agent' do
                        put :update, params: params, format: :json
                        expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client.display_id })
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client2.display_id })
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client3.display_id })
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client4.display_id })
                        expect(parsed_response['agent']['member_of']).to be_empty
                        expect(parsed_response['agent']['observer_of']).to be_empty
                        expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id, client2.display_id, client3.display_id, client4.display_id])
                      end
                    end
                  end
                end
              end

              context 'when multiple roles are passed' do
                let(:params) do
                  {
                    id: user.id,
                    roles: [role_hash, role_hash2]
                  }
                end

                context 'when workspace_ids is not passed' do
                  context 'when workspace_id is passed in role hash' do
                    context 'when global workspace id is passed' do
                      before do
                        role_hash[:workspace_id] = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
                        role_hash2[:workspace_id] = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
                      end

                      it 'updates the agent' do
                        put :update, params: params, format: :json
                        expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                        expect(parsed_response['agent']['member_of']).to be_empty
                        expect(parsed_response['agent']['observer_of']).to be_empty
                        expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID])
                      end
                    end

                    context 'when client workspace id is passed' do
                      before do
                        role_hash[:workspace_id] = client.display_id
                        role_hash2[:workspace_id] = client.display_id
                      end

                      it 'renders error' do
                        put :update, params: params, format: :json
                        expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                        expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => "Agent not part of the workspaces [#{client.display_id}]", 'code' => 'invalid_value', 'nested_field' => 'roles.workspaces')
                      end
                    end

                    context 'when multiple workspace ids agent is part of are passed' do
                      before do
                        role_hash[:workspace_id] = client.display_id
                        role_hash2[:workspace_id] = client2.display_id
                      end

                      it 'renders error' do
                        put :update, params: params, format: :json
                        expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                        expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => "Agent not part of the workspaces [#{client.display_id}, #{client2.display_id}]", 'code' => 'invalid_value', 'nested_field' => 'roles.workspaces')
                      end
                    end

                    context 'when workspace id agent is not part of is passed' do
                      before do
                        role_hash[:workspace_id] = client.display_id
                        role_hash2[:workspace_id] = client4.display_id
                      end

                      it 'renders error' do
                        put :update, params: params, format: :json
                        expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                        expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => "Agent not part of the workspaces [#{client.display_id}, #{client4.display_id}]", 'code' => 'invalid_value', 'nested_field' => 'roles.workspaces')
                      end
                    end
                  end

                  context 'when workspace_ids is passed in role hash' do
                    context 'when global workspace id is passed' do
                      before do
                        role_hash[:workspace_ids] = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
                        role_hash2[:workspace_ids] = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
                      end

                      it 'updates the agent' do
                        put :update, params: params, format: :json
                        expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                        expect(parsed_response['agent']['member_of']).to be_empty
                        expect(parsed_response['agent']['observer_of']).to be_empty
                        expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID])
                      end
                    end

                    context 'when client workspace id is passed' do
                      before do
                        role_hash[:workspace_ids] = [client.display_id]
                        role_hash2[:workspace_ids] = [client.display_id]
                      end

                      it 'renders error' do
                        put :update, params: params, format: :json
                        expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                        expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => "Agent not part of the workspaces [#{client.display_id}]", 'code' => 'invalid_value', 'nested_field' => 'roles.workspaces')
                      end
                    end

                    context 'when multiple workspace ids agent is part of are passed' do
                      before do
                        role_hash[:workspace_ids] = [client.display_id, client2.display_id]
                        role_hash2[:workspace_ids] = [client3.display_id]
                      end

                      it 'renders error' do
                        put :update, params: params, format: :json
                        expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                        expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => "Agent not part of the workspaces [#{client.display_id}, #{client2.display_id}, #{client3.display_id}]", 'code' => 'invalid_value', 'nested_field' => 'roles.workspaces')
                      end
                    end

                    context 'when workspace id agent is not part of is passed' do
                      before do
                        role_hash[:workspace_ids] = [client.display_id]
                        role_hash2[:workspace_ids] = [client4.display_id]
                      end

                      it 'renders error' do
                        put :update, params: params, format: :json
                        expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                        expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => "Agent not part of the workspaces [#{client.display_id}, #{client4.display_id}]", 'code' => 'invalid_value', 'nested_field' => 'roles.workspaces')
                      end
                    end
                  end
                end

                context 'when workspace_ids is passed' do
                  context 'when workspace_id is passed in role hash' do
                    context 'when global workspace id is passed' do
                      before do
                        role_hash[:workspace_id] = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
                        role_hash2[:workspace_id] = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
                        params[:workspace_ids] = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
                      end

                      it 'updates the agent' do
                        put :update, params: params, format: :json
                        expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                        expect(parsed_response['agent']['member_of']).to be_empty
                        expect(parsed_response['agent']['observer_of']).to be_empty
                        expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID])
                      end
                    end

                    context 'when client workspace id is passed' do
                      before do
                        role_hash[:workspace_id] = client.display_id
                        role_hash2[:workspace_id] = client.display_id
                        params[:workspace_ids] = [client.display_id]
                      end

                      it 'updates the agent' do
                        put :update, params: params, format: :json
                        expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client.display_id })
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client.display_id })
                        expect(parsed_response['agent']['member_of']).to be_empty
                        expect(parsed_response['agent']['observer_of']).to be_empty
                        expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id])
                      end
                    end

                    context 'when multiple workspace ids are passed' do
                      before do
                        role_hash[:workspace_id] = client.display_id
                        role_hash2[:workspace_id] = client2.display_id
                        params[:workspace_ids] = [client.display_id, client2.display_id]
                      end

                      it 'updates the agent' do
                        put :update, params: params, format: :json
                        expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client.display_id })
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client2.display_id })
                        expect(parsed_response['agent']['member_of']).to be_empty
                        expect(parsed_response['agent']['observer_of']).to be_empty
                        expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id, client2.display_id])
                      end
                    end
                  end

                  context 'when workspace_ids is passed in role hash' do
                    context 'when global workspace id is passed' do
                      before do
                        role_hash[:workspace_ids] = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
                        role_hash2[:workspace_ids] = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
                        params[:workspace_ids] = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
                      end

                      it 'updates the agent' do
                        put :update, params: params, format: :json
                        expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                        expect(parsed_response['agent']['member_of']).to be_empty
                        expect(parsed_response['agent']['observer_of']).to be_empty
                        expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID])
                      end
                    end

                    context 'when client workspace id is passed' do
                      before do
                        role_hash[:workspace_ids] = [client.display_id]
                        role_hash2[:workspace_ids] = [client.display_id]
                        params[:workspace_ids] = [client.display_id]
                      end

                      it 'updates the agent' do
                        put :update, params: params, format: :json
                        expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client.display_id })
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client.display_id })
                        expect(parsed_response['agent']['member_of']).to be_empty
                        expect(parsed_response['agent']['observer_of']).to be_empty
                        expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id])
                      end
                    end

                    context 'when multiple workspace ids are passed' do
                      before do
                        role_hash[:workspace_ids] = [client.display_id, client2.display_id]
                        role_hash2[:workspace_ids] = [client3.display_id, client4.display_id]
                        params[:workspace_ids] = [client.display_id, client2.display_id, client3.display_id, client4.display_id]
                      end

                      it 'updates the agent' do
                        put :update, params: params, format: :json
                        expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client.display_id })
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client2.display_id })
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client3.display_id })
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client4.display_id })
                        expect(parsed_response['agent']['member_of']).to be_empty
                        expect(parsed_response['agent']['observer_of']).to be_empty
                        expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id, client2.display_id, client3.display_id, client4.display_id])
                      end
                    end
                  end
                end
              end

              context 'when group and roles are passed' do
                let(:params) do
                  {
                    id: user.id,
                    member_of: [group1.id, group2.id],
                    observer_of: [group3.id],
                    roles: [role_hash, role_hash2]
                  }
                end

                context 'when workspace_ids is not passed' do
                  context 'when workspace_id is passed in role hash' do
                    context 'when global workspace id is passed' do
                      before do
                        role_hash[:workspace_id] = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
                        role_hash2[:workspace_id] = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
                      end

                      it 'updates the agent' do
                        put :update, params: params, format: :json
                        expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                        expect(parsed_response['agent']['member_of']).to eq([group1.id, group2.id])
                        expect(parsed_response['agent']['observer_of']).to eq([group3.id])
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                        expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID])
                      end
                    end

                    context 'when client workspace id is passed' do
                      before do
                        role_hash[:workspace_id] = client.display_id
                        role_hash2[:workspace_id] = client.display_id
                      end

                      it 'renders error' do
                        put :update, params: params, format: :json
                        expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                        expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => "Agent not part of the workspaces [#{client.display_id}]", 'code' => 'invalid_value', 'nested_field' => 'roles.workspaces')
                      end
                    end

                    context 'when multiple workspace ids are passed' do
                      before do
                        role_hash[:workspace_id] = client.display_id
                        role_hash2[:workspace_id] = client2.display_id
                      end

                      it 'renders error' do
                        put :update, params: params, format: :json
                        expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                        expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => "Agent not part of the workspaces [#{client.display_id}, #{client2.display_id}]", 'code' => 'invalid_value', 'nested_field' => 'roles.workspaces')
                      end
                    end

                    context 'when both global workspace id and client workspace id are passed' do
                      before do
                        role_hash[:workspace_id] = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
                        role_hash2[:workspace_id] = client.display_id
                      end

                      it 'renders error' do
                        put :update, params: params, format: :json
                        expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                        expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => "Agent not part of the workspaces [#{client.display_id}]", 'code' => 'invalid_value', 'nested_field' => 'roles.workspaces')
                      end
                    end
                  end

                  context 'when workspace_ids is passed in role hash' do
                    context 'when global workspace id is passed' do
                      before do
                        role_hash[:workspace_ids] = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
                        role_hash2[:workspace_ids] = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
                      end

                      it 'updates the agent' do
                        put :update, params: params, format: :json
                        expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                        expect(parsed_response['agent']['member_of']).to eq([group1.id, group2.id])
                        expect(parsed_response['agent']['observer_of']).to eq([group3.id])
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                        expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID])
                      end
                    end

                    context 'when client workspace id is passed' do
                      before do
                        role_hash[:workspace_ids] = [client.display_id]
                        role_hash2[:workspace_ids] = [client2.display_id]
                      end

                      it 'renders error' do
                        put :update, params: params, format: :json
                        expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                        expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => "Agent not part of the workspaces [#{client.display_id}, #{client2.display_id}]", 'code' => 'invalid_value', 'nested_field' => 'roles.workspaces')
                      end
                    end

                    context 'when both global workspace id and client workspace id are passed' do
                      before do
                        role_hash[:workspace_ids] = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
                        role_hash2[:workspace_ids] = [client.display_id]
                      end

                      it 'renders error' do
                        put :update, params: params, format: :json
                        expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                        expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => "Agent not part of the workspaces [#{client.display_id}]", 'code' => 'invalid_value', 'nested_field' => 'roles.workspaces')
                      end
                    end
                  end
                end

                context 'when workspace_ids is passed' do
                  context 'when workspace_id is passed in role hash' do
                    context 'when global workspace id is passed' do
                      before do
                        role_hash[:workspace_id] = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
                        role_hash2[:workspace_id] = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
                        params[:workspace_ids] = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
                      end

                      it 'updates the agent' do
                        put :update, params: params, format: :json
                        expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                        expect(parsed_response['agent']['member_of']).to eq([group1.id, group2.id])
                        expect(parsed_response['agent']['observer_of']).to eq([group3.id])
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                        expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID])
                      end

                      context 'when assignment_scope is member_groups' do
                        before do
                          role_hash[:assignment_scope] = 'member_groups'
                          role_hash2[:assignment_scope] = 'member_groups'
                        end

                        it 'updates the agent' do
                          put :update, params: params, format: :json
                          expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                          expect(parsed_response['agent']['member_of']).to eq([group1.id, group2.id])
                          expect(parsed_response['agent']['observer_of']).to eq([group3.id])
                          expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'member_groups', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                          expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'member_groups', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                          expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID])
                        end
                      end

                      context 'when assignment_scope is specified_groups' do
                        before do
                          role_hash[:assignment_scope] = 'specified_groups'
                          role_hash2[:assignment_scope] = 'specified_groups'
                        end

                        context 'when groups are not passed' do
                          it 'renders error' do
                            put :update, params: params, format: :json
                            expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                            expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => '{message: :groups_mandatory_for_assignment_scope, code: :missing_field, nested_field: :groups}', 'code' => 'invalid_value')
                          end
                        end

                        context 'when groups are passed' do
                          context 'when groups are empty' do
                            before do
                              role_hash[:groups] = []
                              role_hash2[:groups] = []
                            end

                            it 'renders error' do
                              put :update, params: params, format: :json
                              expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                              expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => '{message: :blank, nested_field: :groups}', 'code' => 'invalid_value')
                            end
                          end

                          context 'when groups are not empty' do
                            before do
                              role_hash[:groups] = [group1.id, group2.id]
                              role_hash2[:groups] = [group3.id]
                            end

                            it 'updates the agent' do
                              put :update, params: params, format: :json
                              expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                              expect(parsed_response['agent']['member_of']).to eq([group1.id, group2.id])
                              expect(parsed_response['agent']['observer_of']).to eq([group3.id])
                              expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'specified_groups', 'groups' => [group1.id, group2.id], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                              expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'specified_groups', 'groups' => [group3.id], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                              expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID])
                            end

                            context 'when member_of does not contain the groups' do
                              before do
                                params[:member_of] = [group1.id]
                                role_hash[:groups] = [group1.id, group2.id]
                                role_hash2[:groups] = [group3.id]
                              end

                              it 'renders error' do
                                put :update, params: params, format: :json
                                expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                                expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => 'Cannot assign roles to groups the agent is not a member of', 'code' => 'invalid_value', 'nested_field' => 'roles.groups')
                              end
                            end

                            context 'when admin role is passed' do
                              before do
                                role_hash[:role_id] = admin_role.id
                              end

                              it 'renders error' do
                                put :update, params: params, format: :json
                                expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                                expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => 'Admin roles can only have assignment scope as entire_helpdesk.', 'code' => 'invalid_value', 'nested_field' => 'roles.role_id')
                              end
                            end

                            context 'when invalid group id is passed' do
                              let(:invalid_group_id) { Faker::Number.number }

                              before do
                                role_hash[:groups] = [invalid_group_id]
                                role_hash2[:groups] = [invalid_group_id]
                              end

                              it 'renders error' do
                                put :update, params: params, format: :json
                                expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                                expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => "There are no records matching the ids: '#{invalid_group_id}'", 'code' => 'invalid_value', 'nested_field' => 'roles.groups')
                              end
                            end
                          end
                        end
                      end
                    end

                    context 'when client workspace id is passed' do
                      before do
                        role_hash[:workspace_id] = client.display_id
                        role_hash2[:workspace_id] = client2.display_id
                        params[:workspace_ids] = [client.display_id, client2.display_id]
                      end

                      it 'updates the agent' do
                        put :update, params: params, format: :json
                        expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                        expect(parsed_response['agent']['member_of']).to eq([group1.id, group2.id])
                        expect(parsed_response['agent']['observer_of']).to eq([group3.id])
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client.display_id })
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client2.display_id })
                        expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id, client2.display_id])
                      end

                      context 'when assignment_scope is member_groups' do
                        before do
                          role_hash[:assignment_scope] = 'member_groups'
                          role_hash2[:assignment_scope] = 'member_groups'
                        end

                        it 'updates the agent' do
                          put :update, params: params, format: :json
                          expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                          expect(parsed_response['agent']['member_of']).to eq([group1.id, group2.id])
                          expect(parsed_response['agent']['observer_of']).to eq([group3.id])
                          expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'member_groups', 'groups' => [], 'workspace_id' => client.display_id })
                          expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'member_groups', 'groups' => [], 'workspace_id' => client2.display_id })
                          expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id, client2.display_id])
                        end
                      end

                      context 'when assignment_scope is specified_groups' do
                        before do
                          role_hash[:assignment_scope] = 'specified_groups'
                          role_hash2[:assignment_scope] = 'specified_groups'
                        end

                        context 'when groups are not passed' do
                          it 'renders error' do
                            put :update, params: params, format: :json
                            expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                            expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => '{message: :groups_mandatory_for_assignment_scope, code: :missing_field, nested_field: :groups}', 'code' => 'invalid_value')
                          end
                        end

                        context 'when groups are passed' do
                          context 'when groups are empty' do
                            before do
                              role_hash[:groups] = []
                              role_hash2[:groups] = []
                            end

                            it 'renders error' do
                              put :update, params: params, format: :json
                              expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                              expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => '{message: :blank, nested_field: :groups}', 'code' => 'invalid_value')
                            end
                          end

                          context 'when groups are not empty' do
                            before do
                              role_hash[:groups] = [group1.id, group2.id]
                              role_hash2[:groups] = [group3.id]
                            end

                            it 'updates the agent' do
                              put :update, params: params, format: :json
                              expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                              expect(parsed_response['agent']['member_of']).to eq([group1.id, group2.id])
                              expect(parsed_response['agent']['observer_of']).to eq([group3.id])
                              expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'specified_groups', 'groups' => [group1.id, group2.id], 'workspace_id' => client.display_id })
                              expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'specified_groups', 'groups' => [group3.id], 'workspace_id' => client2.display_id })
                              expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id, client2.display_id])
                            end

                            context 'when member_of does not contain the groups' do
                              before do
                                params[:member_of] = [group1.id]
                                role_hash[:groups] = [group1.id, group2.id]
                                role_hash2[:groups] = [group3.id]
                              end

                              it 'renders error' do
                                put :update, params: params, format: :json
                                expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                                expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => 'Cannot assign roles to groups the agent is not a member of', 'code' => 'invalid_value', 'nested_field' => 'roles.groups')
                              end
                            end

                            context 'when admin role is passed' do
                              before do
                                role_hash[:role_id] = admin_role.id
                              end

                              it 'renders error' do
                                put :update, params: params, format: :json
                                expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                                expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => 'Admin roles can only have assignment scope as entire_helpdesk.', 'code' => 'invalid_value', 'nested_field' => 'roles.role_id')
                              end
                            end

                            context 'when invalid group id is passed' do
                              let(:invalid_group_id) { Faker::Number.number }

                              before do
                                role_hash[:groups] = [invalid_group_id]
                                role_hash2[:groups] = [invalid_group_id]
                              end

                              it 'renders error' do
                                put :update, params: params, format: :json
                                expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                                expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => "There are no records matching the ids: '#{invalid_group_id}'", 'code' => 'invalid_value', 'nested_field' => 'roles.groups')
                              end
                            end
                          end
                        end
                      end
                    end

                    context 'when both global workspace id and client workspace id are passed' do
                      before do
                        role_hash[:workspace_id] = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
                        role_hash2[:workspace_id] = client.display_id
                        params[:workspace_ids] = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id]
                      end

                      it 'updates the agent' do
                        put :update, params: params, format: :json
                        expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                        expect(parsed_response['agent']['member_of']).to eq([group1.id, group2.id])
                        expect(parsed_response['agent']['observer_of']).to eq([group3.id])
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client.display_id })
                        expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id])
                      end

                      context 'when assignment_scope is member_groups' do
                        before do
                          role_hash[:assignment_scope] = 'member_groups'
                          role_hash2[:assignment_scope] = 'member_groups'
                        end

                        it 'updates the agent' do
                          put :update, params: params, format: :json
                          expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                          expect(parsed_response['agent']['member_of']).to eq([group1.id, group2.id])
                          expect(parsed_response['agent']['observer_of']).to eq([group3.id])
                          expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'member_groups', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                          expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'member_groups', 'groups' => [], 'workspace_id' => client.display_id })
                          expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id])
                        end
                      end

                      context 'when assignment_scope is specified_groups' do
                        before do
                          role_hash[:assignment_scope] = 'specified_groups'
                          role_hash2[:assignment_scope] = 'specified_groups'
                        end

                        context 'when groups are not passed' do
                          it 'renders error' do
                            put :update, params: params, format: :json
                            expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                            expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => '{message: :groups_mandatory_for_assignment_scope, code: :missing_field, nested_field: :groups}', 'code' => 'invalid_value')
                          end
                        end

                        context 'when groups are passed' do
                          context 'when groups are empty' do
                            before do
                              role_hash[:groups] = []
                              role_hash2[:groups] = []
                            end

                            it 'renders error' do
                              put :update, params: params, format: :json
                              expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                              expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => '{message: :blank, nested_field: :groups}', 'code' => 'invalid_value')
                            end
                          end

                          context 'when groups are not empty' do
                            before do
                              role_hash[:groups] = [group1.id, group2.id]
                              role_hash2[:groups] = [group3.id]
                            end

                            it 'updates the agent' do
                              put :update, params: params, format: :json
                              expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                              expect(parsed_response['agent']['member_of']).to eq([group1.id, group2.id])
                              expect(parsed_response['agent']['observer_of']).to eq([group3.id])
                              expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'specified_groups', 'groups' => [group1.id, group2.id], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                              expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'specified_groups', 'groups' => [group3.id], 'workspace_id' => client.display_id })
                              expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id])
                            end

                            context 'when member_of does not contain the groups' do
                              before do
                                params[:member_of] = [group1.id]
                                role_hash[:groups] = [group1.id, group2.id]
                                role_hash2[:groups] = [group3.id]
                              end

                              it 'renders error' do
                                put :update, params: params, format: :json
                                expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                                expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => 'Cannot assign roles to groups the agent is not a member of', 'code' => 'invalid_value', 'nested_field' => 'roles.groups')
                              end
                            end

                            context 'when admin role is passed' do
                              before do
                                role_hash[:role_id] = admin_role.id
                              end

                              it 'renders error' do
                                put :update, params: params, format: :json
                                expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                                expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => 'Admin roles can only have assignment scope as entire_helpdesk.', 'code' => 'invalid_value', 'nested_field' => 'roles.role_id')
                              end
                            end

                            context 'when invalid group id is passed' do
                              let(:invalid_group_id) { Faker::Number.number }

                              before do
                                role_hash[:groups] = [invalid_group_id]
                                role_hash2[:groups] = [invalid_group_id]
                              end

                              it 'renders error' do
                                put :update, params: params, format: :json
                                expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                                expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => "There are no records matching the ids: '#{invalid_group_id}'", 'code' => 'invalid_value', 'nested_field' => 'roles.groups')
                              end
                            end
                          end
                        end
                      end
                    end

                    context 'when multiple workspace ids are passed' do
                      before do
                        role_hash[:workspace_id] = client.display_id
                        role_hash2[:workspace_id] = client2.display_id
                        params[:workspace_ids] = [client.display_id, client2.display_id]
                      end

                      it 'updates the agent' do
                        put :update, params: params, format: :json
                        expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                        expect(parsed_response['agent']['member_of']).to eq([group1.id, group2.id])
                        expect(parsed_response['agent']['observer_of']).to eq([group3.id])
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client.display_id })
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client2.display_id })
                        expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id, client2.display_id])
                      end

                      context 'when assignment_scope is member_groups' do
                        before do
                          role_hash[:assignment_scope] = 'member_groups'
                          role_hash2[:assignment_scope] = 'member_groups'
                        end

                        it 'updates the agent' do
                          put :update, params: params, format: :json
                          expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                          expect(parsed_response['agent']['member_of']).to eq([group1.id, group2.id])
                          expect(parsed_response['agent']['observer_of']).to eq([group3.id])
                          expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'member_groups', 'groups' => [], 'workspace_id' => client.display_id })
                          expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'member_groups', 'groups' => [], 'workspace_id' => client2.display_id })
                          expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id, client2.display_id])
                        end
                      end

                      context 'when assignment_scope is specified_groups' do
                        before do
                          role_hash[:assignment_scope] = 'specified_groups'
                          role_hash2[:assignment_scope] = 'specified_groups'
                        end

                        context 'when groups are not passed' do
                          it 'renders error' do
                            put :update, params: params, format: :json
                            expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                            expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => '{message: :groups_mandatory_for_assignment_scope, code: :missing_field, nested_field: :groups}', 'code' => 'invalid_value')
                          end
                        end

                        context 'when groups are passed' do
                          context 'when groups are empty' do
                            before do
                              role_hash[:groups] = []
                              role_hash2[:groups] = []
                            end

                            it 'renders error' do
                              put :update, params: params, format: :json
                              expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                              expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => '{message: :blank, nested_field: :groups}', 'code' => 'invalid_value')
                            end
                          end

                          context 'when groups are not empty' do
                            before do
                              role_hash[:groups] = [group1.id, group2.id]
                              role_hash2[:groups] = [group3.id]
                            end

                            it 'updates the agent' do
                              put :update, params: params, format: :json
                              expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                              expect(parsed_response['agent']['member_of']).to eq([group1.id, group2.id])
                              expect(parsed_response['agent']['observer_of']).to eq([group3.id])
                              expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'specified_groups', 'groups' => [group1.id, group2.id], 'workspace_id' => client.display_id })
                              expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'specified_groups', 'groups' => [group3.id], 'workspace_id' => client2.display_id })
                              expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id, client2.display_id])
                            end

                            context 'when member_of does not contain the groups' do
                              before do
                                params[:member_of] = [group1.id]
                                role_hash[:groups] = [group1.id, group2.id]
                                role_hash2[:groups] = [group3.id]
                              end

                              it 'renders error' do
                                put :update, params: params, format: :json
                                expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                                expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => 'Cannot assign roles to groups the agent is not a member of', 'code' => 'invalid_value', 'nested_field' => 'roles.groups')
                              end
                            end

                            context 'when admin role is passed' do
                              before do
                                role_hash[:role_id] = admin_role.id
                              end

                              it 'renders error' do
                                put :update, params: params, format: :json
                                expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                                expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => 'Admin roles can only have assignment scope as entire_helpdesk.', 'code' => 'invalid_value', 'nested_field' => 'roles.role_id')
                              end
                            end

                            context 'when invalid group id is passed' do
                              let(:invalid_group_id) { Faker::Number.number }

                              before do
                                role_hash[:groups] = [invalid_group_id]
                                role_hash2[:groups] = [invalid_group_id]
                              end

                              it 'renders error' do
                                put :update, params: params, format: :json
                                expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                                expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => "There are no records matching the ids: '#{invalid_group_id}'", 'code' => 'invalid_value', 'nested_field' => 'roles.groups')
                              end
                            end
                          end
                        end
                      end
                    end
                  end

                  context 'when workspace_ids is passed in role hash' do
                    context 'when global workspace id is passed' do
                      before do
                        role_hash[:workspace_ids] = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
                        role_hash2[:workspace_ids] = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
                        params[:workspace_ids] = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
                      end

                      it 'updates the agent' do
                        put :update, params: params, format: :json
                        expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                        expect(parsed_response['agent']['member_of']).to eq([group1.id, group2.id])
                        expect(parsed_response['agent']['observer_of']).to eq([group3.id])
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                        expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID])
                      end
                    end

                    context 'when client workspace id is passed' do
                      before do
                        role_hash[:workspace_ids] = [client.display_id]
                        role_hash2[:workspace_ids] = [client2.display_id]
                        params[:workspace_ids] = [client.display_id, client2.display_id]
                      end

                      it 'updates the agent' do
                        put :update, params: params, format: :json
                        expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                        expect(parsed_response['agent']['member_of']).to eq([group1.id, group2.id])
                        expect(parsed_response['agent']['observer_of']).to eq([group3.id])
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client.display_id })
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client2.display_id })
                        expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id, client2.display_id])
                      end
                    end

                    context 'when multiple workspace ids are passed' do
                      before do
                        role_hash[:workspace_ids] = [client.display_id, client2.display_id]
                        role_hash2[:workspace_ids] = [client3.display_id, client4.display_id]
                        params[:workspace_ids] = [client.display_id, client2.display_id, client3.display_id, client4.display_id]
                      end

                      it 'updates the agent' do
                        put :update, params: params, format: :json
                        expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                        expect(parsed_response['agent']['member_of']).to eq([group1.id, group2.id])
                        expect(parsed_response['agent']['observer_of']).to eq([group3.id])
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client.display_id })
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client2.display_id })
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client3.display_id })
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client4.display_id })
                        expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id, client2.display_id, client3.display_id, client4.display_id])
                      end
                    end

                    context 'when both global workspace id and client workspace id are passed' do
                      before do
                        role_hash[:workspace_ids] = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
                        role_hash2[:workspace_ids] = [client.display_id, client2.display_id]
                        params[:workspace_ids] = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id, client2.display_id]
                      end

                      it 'updates the agent' do
                        put :update, params: params, format: :json
                        expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                        expect(parsed_response['agent']['member_of']).to eq([group1.id, group2.id])
                        expect(parsed_response['agent']['observer_of']).to eq([group3.id])
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client.display_id })
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client2.display_id })
                        expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id, client2.display_id])
                      end
                    end
                  end
                end
              end
            end
          end
        end

        context 'when agent has groups' do
          let!(:user) do
            add_agent(@account, { member_of: [group1.id, group2.id], observer_of: [group3.id] })
          end

          context 'when agent does not have any roles' do
            before do
              user.user_roles.find_by(workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID).destroy
              user.workspace_privileges.find_by(workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID).destroy
            end

            context 'when group is passed' do
              let(:group4) { create_group(@account, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID) }
              let(:group5) { create_group(@account, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID) }
              let(:group6) { create_group(@account, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID) }

              context 'when observer_of is passed' do
                let(:params) do
                  {
                    id: user.id,
                    observer_of: [group4.id, group5.id, group6.id]
                  }
                end

                it 'updates the agent' do
                  put :update, params: params, format: :json
                  expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                  expect(parsed_response['agent']['observer_of']).to eq([group4.id, group5.id, group6.id])
                  expect(parsed_response['agent']['member_of']).to eq([group1.id, group2.id])
                  expect(parsed_response['agent']['roles']).to be_blank
                  expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID])
                end

                context 'when both existing and new groups are passed' do
                  let(:params) do
                    {
                      id: user.id,
                      observer_of: [group3.id, group4.id, group5.id]
                    }
                  end

                  it 'updates the agent' do
                    put :update, params: params, format: :json
                    expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                    expect(parsed_response['agent']['observer_of']).to eq([group3.id, group4.id, group5.id])
                    expect(parsed_response['agent']['member_of']).to eq([group1.id, group2.id])
                    expect(parsed_response['agent']['roles']).to be_blank
                    expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID])
                  end
                end
              end

              context 'when member_of is passed' do
                let(:params) do
                  {
                    id: user.id,
                    member_of: [group4.id, group5.id, group6.id]
                  }
                end

                it 'updates the agent' do
                  put :update, params: params, format: :json
                  expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                  expect(parsed_response['agent']['member_of']).to eq([group4.id, group5.id, group6.id])
                  expect(parsed_response['agent']['observer_of']).to eq([group3.id])
                  expect(parsed_response['agent']['roles']).to be_blank
                  expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID])
                end

                context 'when both existing and new groups are passed' do
                  let(:params) do
                    {
                      id: user.id,
                      member_of: [group1.id, group4.id, group5.id]
                    }
                  end

                  it 'updates the agent' do
                    put :update, params: params, format: :json
                    expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                    expect(parsed_response['agent']['member_of']).to eq([group1.id, group4.id, group5.id])
                    expect(parsed_response['agent']['observer_of']).to eq([group3.id])
                    expect(parsed_response['agent']['roles']).to be_blank
                    expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID])
                  end
                end
              end

              context 'both member_of and observer_of are passed' do
                let(:params) do
                  {
                    id: user.id,
                    member_of: [group4.id, group5.id],
                    observer_of: [group6.id]
                  }
                end

                it 'updates the agent' do
                  put :update, params: params, format: :json
                  expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                  expect(parsed_response['agent']['member_of']).to eq([group4.id, group5.id])
                  expect(parsed_response['agent']['observer_of']).to eq([group6.id])
                  expect(parsed_response['agent']['roles']).to be_blank
                  expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID])
                end

                context 'when both existing and new groups are passed' do
                  let(:params) do
                    {
                      id: user.id,
                      member_of: [group1.id, group4.id, group5.id],
                      observer_of: [group3.id, group6.id]
                    }
                  end

                  it 'updates the agent' do
                    put :update, params: params, format: :json
                    expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                    expect(parsed_response['agent']['member_of']).to eq([group1.id, group4.id, group5.id])
                    expect(parsed_response['agent']['observer_of']).to eq([group3.id, group6.id])
                    expect(parsed_response['agent']['roles']).to be_blank
                    expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID])
                  end
                end
              end
            end

            context 'when multiple roles are passed' do
              let(:params) do
                {
                  id: user.id,
                  roles: [role_hash, role_hash2]
                }
              end

              context 'when workspace_ids is not passed' do
                context 'when workspace_id is passed in role hash' do
                  context 'when global workspace id is passed' do
                    before do
                      role_hash[:workspace_id] = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
                      role_hash2[:workspace_id] = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
                    end

                    it 'updates the agent' do
                      put :update, params: params, format: :json
                      expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                      expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                      expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                      expect(parsed_response['agent']['member_of']).to eq([group1.id, group2.id])
                      expect(parsed_response['agent']['observer_of']).to eq([group3.id])
                      expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID])
                    end
                  end

                  context 'when client workspace id is passed' do
                    before do
                      role_hash[:workspace_id] = client.display_id
                      role_hash2[:workspace_id] = client.display_id
                    end

                    it 'renders error' do
                      put :update, params: params, format: :json
                      expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                      expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => "Agent not part of the workspaces [#{client.display_id}]", 'code' => 'invalid_value', 'nested_field' => 'roles.workspaces')
                    end
                  end

                  context 'when multiple workspace ids are passed' do
                    before do
                      role_hash[:workspace_id] = client.display_id
                      role_hash2[:workspace_id] = client2.display_id
                    end

                    it 'renders error' do
                      put :update, params: params, format: :json
                      expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                      expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => "Agent not part of the workspaces [#{client.display_id}, #{client2.display_id}]", 'code' => 'invalid_value', 'nested_field' => 'roles.workspaces')
                    end
                  end

                  context 'when both global workspace id and client workspace id are passed' do
                    before do
                      role_hash[:workspace_id] = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
                      role_hash2[:workspace_id] = client.display_id
                    end

                    it 'renders error' do
                      put :update, params: params, format: :json
                      expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                      expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => "Agent not part of the workspaces [#{client.display_id}]", 'code' => 'invalid_value', 'nested_field' => 'roles.workspaces')
                    end
                  end
                end

                context 'when workspace_ids is passed in role hash' do
                  context 'when global workspace id is passed' do
                    before do
                      role_hash[:workspace_ids] = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
                      role_hash2[:workspace_ids] = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
                    end

                    it 'updates the agent' do
                      put :update, params: params, format: :json
                      expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                      expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                      expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                      expect(parsed_response['agent']['member_of']).to eq([group1.id, group2.id])
                      expect(parsed_response['agent']['observer_of']).to eq([group3.id])
                      expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID])
                    end
                  end

                  context 'when client workspace id is passed' do
                    before do
                      role_hash[:workspace_ids] = [client.display_id]
                      role_hash2[:workspace_ids] = [client.display_id]
                    end

                    it 'renders error' do
                      put :update, params: params, format: :json
                      expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                      expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => "Agent not part of the workspaces [#{client.display_id}]", 'code' => 'invalid_value', 'nested_field' => 'roles.workspaces')
                    end
                  end

                  context 'when multiple workspace ids are passed' do
                    before do
                      role_hash[:workspace_ids] = [client.display_id, client2.display_id]
                      role_hash2[:workspace_ids] = [client3.display_id, client4.display_id]
                    end

                    it 'renders error' do
                      put :update, params: params, format: :json
                      expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                      expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => "Agent not part of the workspaces [#{client.display_id}, #{client2.display_id}, #{client3.display_id}, #{client4.display_id}]", 'code' => 'invalid_value', 'nested_field' => 'roles.workspaces')
                    end
                  end

                  context 'when both global workspace id and client workspace id are passed' do
                    before do
                      role_hash[:workspace_ids] = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
                      role_hash2[:workspace_ids] = [client.display_id]
                    end

                    it 'renders error' do
                      put :update, params: params, format: :json
                      expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                      expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => "Agent not part of the workspaces [#{client.display_id}]", 'code' => 'invalid_value', 'nested_field' => 'roles.workspaces')
                    end
                  end
                end
              end

              context 'when workspace_ids is passed' do
                context 'when workspace_id is passed in role hash' do
                  context 'when global workspace id is passed' do
                    before do
                      role_hash[:workspace_id] = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
                      role_hash2[:workspace_id] = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
                      params[:workspace_ids] = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
                    end

                    it 'updates the agent' do
                      put :update, params: params, format: :json
                      expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                      expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                      expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                      expect(parsed_response['agent']['member_of']).to eq([group1.id, group2.id])
                      expect(parsed_response['agent']['observer_of']).to eq([group3.id])
                      expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID])
                    end
                  end

                  context 'when client workspace id is passed' do
                    before do
                      role_hash[:workspace_id] = client.display_id
                      role_hash2[:workspace_id] = client.display_id
                      params[:workspace_ids] = [client.display_id]
                    end

                    it 'updates the agent' do
                      put :update, params: params, format: :json
                      expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                      expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client.display_id })
                      expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client.display_id })
                      expect(parsed_response['agent']['member_of']).to eq([group1.id, group2.id])
                      expect(parsed_response['agent']['observer_of']).to eq([group3.id])
                      expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id])
                    end
                  end

                  context 'when multiple workspace ids are passed' do
                    before do
                      role_hash[:workspace_id] = client.display_id
                      role_hash2[:workspace_id] = client2.display_id
                      params[:workspace_ids] = [client.display_id, client2.display_id]
                    end

                    it 'updates the agent' do
                      put :update, params: params, format: :json
                      expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                      expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client.display_id })
                      expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client2.display_id })
                      expect(parsed_response['agent']['member_of']).to eq([group1.id, group2.id])
                      expect(parsed_response['agent']['observer_of']).to eq([group3.id])
                      expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id, client2.display_id])
                    end
                  end

                  context 'when both global workspace id and client workspace id are passed' do
                    before do
                      role_hash[:workspace_id] = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
                      role_hash2[:workspace_id] = client.display_id
                      params[:workspace_ids] = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id]
                    end

                    it 'updates the agent' do
                      put :update, params: params, format: :json
                      expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                      expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                      expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client.display_id })
                      expect(parsed_response['agent']['member_of']).to eq([group1.id, group2.id])
                      expect(parsed_response['agent']['observer_of']).to eq([group3.id])
                      expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id])
                    end
                  end
                end

                context 'when workspace_ids is passed in role hash' do
                  context 'when global workspace id is passed' do
                    before do
                      role_hash[:workspace_ids] = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
                      role_hash2[:workspace_ids] = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
                      params[:workspace_ids] = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
                    end

                    it 'updates the agent' do
                      put :update, params: params, format: :json
                      expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                      expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                      expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                      expect(parsed_response['agent']['member_of']).to eq([group1.id, group2.id])
                      expect(parsed_response['agent']['observer_of']).to eq([group3.id])
                      expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID])
                    end

                    context 'when assignment_scope is member_groups' do
                      before do
                        role_hash[:assignment_scope] = 'member_groups'
                        role_hash2[:assignment_scope] = 'member_groups'
                      end

                      it 'updates the agent' do
                        put :update, params: params, format: :json
                        expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'member_groups', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'member_groups', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                        expect(parsed_response['agent']['member_of']).to eq([group1.id, group2.id])
                        expect(parsed_response['agent']['observer_of']).to eq([group3.id])
                        expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID])
                      end
                    end

                    context 'when assignment_scope is specified_groups' do
                      before do
                        role_hash[:assignment_scope] = 'specified_groups'
                        role_hash2[:assignment_scope] = 'specified_groups'
                      end

                      context 'when groups are not passed' do
                        it 'renders error' do
                          put :update, params: params, format: :json
                          expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                          expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => '{message: :groups_mandatory_for_assignment_scope, code: :missing_field, nested_field: :groups}', 'code' => 'invalid_value')
                        end
                      end

                      context 'when groups are passed' do
                        context 'when groups are empty' do
                          before do
                            role_hash[:groups] = []
                            role_hash2[:groups] = []
                          end

                          it 'renders error' do
                            put :update, params: params, format: :json
                            expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                            expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => '{message: :blank, nested_field: :groups}', 'code' => 'invalid_value')
                          end
                        end

                        context 'when groups are not empty' do
                          before do
                            role_hash[:groups] = [group1.id, group2.id]
                            role_hash2[:groups] = [group3.id]
                          end

                          it 'updates the agent' do
                            put :update, params: params, format: :json
                            expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                            expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'specified_groups', 'groups' => [group1.id, group2.id], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                            expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'specified_groups', 'groups' => [group3.id], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                            expect(parsed_response['agent']['member_of']).to eq([group1.id, group2.id])
                            expect(parsed_response['agent']['observer_of']).to eq([group3.id])
                            expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID])
                          end
                        end

                        context 'when invalid group id is passed' do
                          let(:invalid_group_id) { Faker::Number.number(digits: 10) }
                          before do
                            role_hash[:groups] = [invalid_group_id]
                            role_hash2[:groups] = [invalid_group_id]
                          end

                          it 'renders error' do
                            put :update, params: params, format: :json
                            expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                            expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => "There are no records matching the ids: '#{invalid_group_id}'", 'code' => 'invalid_value', 'nested_field' => 'roles.groups')
                          end
                        end
                      end
                    end
                  end

                  context 'when client workspace id is passed' do
                    before do
                      role_hash[:workspace_ids] = [client.display_id]
                      role_hash2[:workspace_ids] = [client2.display_id]
                      params[:workspace_ids] = [client.display_id, client2.display_id]
                    end

                    it 'updates the agent' do
                      put :update, params: params, format: :json
                      expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                      expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client.display_id })
                      expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client2.display_id })
                      expect(parsed_response['agent']['member_of']).to eq([group1.id, group2.id])
                      expect(parsed_response['agent']['observer_of']).to eq([group3.id])
                      expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id, client2.display_id])
                    end

                    context 'when assignment_scope is member_groups' do
                      before do
                        role_hash[:assignment_scope] = 'member_groups'
                        role_hash2[:assignment_scope] = 'member_groups'
                      end

                      it 'updates the agent' do
                        put :update, params: params, format: :json
                        expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'member_groups', 'groups' => [], 'workspace_id' => client.display_id })
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'member_groups', 'groups' => [], 'workspace_id' => client2.display_id })
                        expect(parsed_response['agent']['member_of']).to eq([group1.id, group2.id])
                        expect(parsed_response['agent']['observer_of']).to eq([group3.id])
                        expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id, client2.display_id])
                      end
                    end

                    context 'when assignment_scope is specified_groups' do
                      before do
                        role_hash[:assignment_scope] = 'specified_groups'
                        role_hash2[:assignment_scope] = 'specified_groups'
                      end

                      context 'when groups are not passed' do
                        it 'renders error' do
                          put :update, params: params, format: :json
                          expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                          expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => '{message: :groups_mandatory_for_assignment_scope, code: :missing_field, nested_field: :groups}', 'code' => 'invalid_value')
                        end
                      end

                      context 'when groups are passed' do
                        context 'when groups are empty' do
                          before do
                            role_hash[:groups] = []
                            role_hash2[:groups] = []
                          end

                          it 'renders error' do
                            put :update, params: params, format: :json
                            expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                            expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => '{message: :blank, nested_field: :groups}', 'code' => 'invalid_value')
                          end

                          context 'when groups are not empty' do
                            before do
                              role_hash[:groups] = [group1.id, group2.id]
                              role_hash2[:groups] = [group3.id]
                            end

                            it 'updates the agent' do
                              put :update, params: params, format: :json
                              expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                              expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'specified_groups', 'groups' => [group1.id, group2.id], 'workspace_id' => client.display_id })
                              expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'specified_groups', 'groups' => [group3.id], 'workspace_id' => client2.display_id })
                              expect(parsed_response['agent']['member_of']).to eq([group1.id, group2.id])
                              expect(parsed_response['agent']['observer_of']).to eq([group3.id])
                              expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id, client2.display_id])
                            end

                            context 'when member_of does not contain the groups' do
                              before do
                                params[:member_of] = [group1.id]
                                role_hash[:groups] = [group1.id, group2.id]
                                role_hash2[:groups] = [group3.id]
                              end

                              it 'renders error' do
                                put :update, params: params, format: :json
                                expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                                expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => 'Cannot assign roles to groups the agent is not a member of', 'code' => 'invalid_value', 'nested_field' => 'roles.groups')
                              end
                            end

                            context 'when invalid group id is passed' do
                              let(:invalid_group_id) { Faker::Number.number(digits: 10) }
                              before do
                                role_hash[:groups] = [invalid_group_id]
                                role_hash2[:groups] = [invalid_group_id]
                              end

                              it 'renders error' do
                                put :update, params: params, format: :json
                                expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                                expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => "There are no records matching the ids: '#{invalid_group_id}'", 'code' => 'invalid_value', 'nested_field' => 'roles.groups')
                              end
                            end
                          end
                        end
                      end
                    end
                  end

                  context 'when multiple workspace ids are passed' do
                    before do
                      role_hash[:workspace_ids] = [client.display_id, client2.display_id]
                      role_hash2[:workspace_ids] = [client3.display_id, client4.display_id]
                      params[:workspace_ids] = [client.display_id, client2.display_id, client3.display_id, client4.display_id]
                    end

                    it 'updates the agent' do
                      put :update, params: params, format: :json
                      expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                      expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client.display_id })
                      expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client2.display_id })
                      expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client3.display_id })
                      expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client4.display_id })
                      expect(parsed_response['agent']['member_of']).to eq([group1.id, group2.id])
                      expect(parsed_response['agent']['observer_of']).to eq([group3.id])
                      expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id, client2.display_id, client3.display_id, client4.display_id])
                    end

                    context 'when assignment_scope is member_groups' do
                      before do
                        role_hash[:assignment_scope] = 'member_groups'
                        role_hash2[:assignment_scope] = 'member_groups'
                      end

                      it 'updates the agent' do
                        put :update, params: params, format: :json
                        expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'member_groups', 'groups' => [], 'workspace_id' => client.display_id })
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'member_groups', 'groups' => [], 'workspace_id' => client2.display_id })
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'member_groups', 'groups' => [], 'workspace_id' => client3.display_id })
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'member_groups', 'groups' => [], 'workspace_id' => client4.display_id })
                        expect(parsed_response['agent']['member_of']).to eq([group1.id, group2.id])
                        expect(parsed_response['agent']['observer_of']).to eq([group3.id])
                        expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id, client2.display_id, client3.display_id, client4.display_id])
                      end
                    end

                    context 'when assignment_scope is specified_groups' do
                      before do
                        role_hash[:assignment_scope] = 'specified_groups'
                        role_hash2[:assignment_scope] = 'specified_groups'
                      end

                      context 'when groups are not passed' do
                        it 'renders error' do
                          put :update, params: params, format: :json
                          expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                          expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => '{message: :groups_mandatory_for_assignment_scope, code: :missing_field, nested_field: :groups}', 'code' => 'invalid_value')
                        end
                      end

                      context 'when groups are passed' do
                        context 'when groups are empty' do
                          before do
                            role_hash[:groups] = []
                            role_hash2[:groups] = []
                          end

                          it 'renders error' do
                            put :update, params: params, format: :json
                            expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                            expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => '{message: :blank, nested_field: :groups}', 'code' => 'invalid_value')
                          end
                        end

                        context 'when groups are not empty' do
                          before do
                            role_hash[:groups] = [group1.id, group2.id]
                            role_hash2[:groups] = [group3.id]
                          end

                          it 'updates the agent' do
                            put :update, params: params, format: :json
                            expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                            expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'specified_groups', 'groups' => [group1.id, group2.id], 'workspace_id' => client.display_id })
                            expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'specified_groups', 'groups' => [group1.id, group2.id], 'workspace_id' => client2.display_id })
                            expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'specified_groups', 'groups' => [group3.id], 'workspace_id' => client3.display_id })
                            expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'specified_groups', 'groups' => [group3.id], 'workspace_id' => client4.display_id })
                            expect(parsed_response['agent']['member_of']).to eq([group1.id, group2.id])
                            expect(parsed_response['agent']['observer_of']).to eq([group3.id])
                            expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id, client2.display_id, client3.display_id, client4.display_id])
                          end

                          context 'when member_of does not contain the groups' do
                            before do
                              params[:member_of] = [group1.id]
                              role_hash[:groups] = [group1.id, group2.id]
                              role_hash2[:groups] = [group3.id]
                            end

                            it 'renders error' do
                              put :update, params: params, format: :json
                              expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                              expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => 'Cannot assign roles to groups the agent is not a member of', 'code' => 'invalid_value', 'nested_field' => 'roles.groups')
                            end
                          end

                          context 'when invalid group id is passed' do
                            let(:invalid_group_id) { Faker::Number.number(digits: 10) }
                            before do
                              role_hash[:groups] = [invalid_group_id]
                              role_hash2[:groups] = [invalid_group_id]
                            end

                            it 'renders error' do
                              put :update, params: params, format: :json
                              expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                              expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => "There are no records matching the ids: '#{invalid_group_id}'", 'code' => 'invalid_value', 'nested_field' => 'roles.groups')
                            end
                          end
                        end
                      end
                    end
                  end

                  context 'when both global workspace id and client workspace id are passed' do
                    before do
                      role_hash[:workspace_ids] = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
                      role_hash2[:workspace_ids] = [client.display_id, client2.display_id]
                      params[:workspace_ids] = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id, client2.display_id]
                    end

                    it 'updates the agent' do
                      put :update, params: params, format: :json
                      expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                      expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                      expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client.display_id })
                      expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client2.display_id })
                      expect(parsed_response['agent']['member_of']).to eq([group1.id, group2.id])
                      expect(parsed_response['agent']['observer_of']).to eq([group3.id])
                      expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id, client2.display_id])
                    end

                    context 'when assignment_scope is member_groups' do
                      before do
                        role_hash[:assignment_scope] = 'member_groups'
                        role_hash2[:assignment_scope] = 'member_groups'
                      end

                      it 'updates the agent' do
                        put :update, params: params, format: :json
                        expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'member_groups', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'member_groups', 'groups' => [], 'workspace_id' => client.display_id })
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'member_groups', 'groups' => [], 'workspace_id' => client2.display_id })
                        expect(parsed_response['agent']['member_of']).to eq([group1.id, group2.id])
                        expect(parsed_response['agent']['observer_of']).to eq([group3.id])
                        expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id, client2.display_id])
                      end
                    end

                    context 'when assignment_scope is specified_groups' do
                      before do
                        role_hash[:assignment_scope] = 'specified_groups'
                        role_hash2[:assignment_scope] = 'specified_groups'
                      end

                      context 'when groups are not passed' do
                        it 'renders error' do
                          put :update, params: params, format: :json
                          expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                          expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => '{message: :groups_mandatory_for_assignment_scope, code: :missing_field, nested_field: :groups}', 'code' => 'invalid_value')
                        end
                      end

                      context 'when groups are passed' do
                        context 'when groups are empty' do
                          before do
                            role_hash[:groups] = []
                            role_hash2[:groups] = []
                          end

                          it 'renders error' do
                            put :update, params: params, format: :json
                            expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                            expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => '{message: :blank, nested_field: :groups}', 'code' => 'invalid_value')
                          end
                        end

                        context 'when groups are not empty' do
                          before do
                            role_hash[:groups] = [group1.id, group2.id]
                            role_hash2[:groups] = [group3.id]
                          end

                          it 'updates the agent' do
                            put :update, params: params, format: :json
                            expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                            expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'specified_groups', 'groups' => [group1.id, group2.id], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                            expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'specified_groups', 'groups' => [group3.id], 'workspace_id' => client.display_id })
                            expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'specified_groups', 'groups' => [group3.id], 'workspace_id' => client2.display_id })
                            expect(parsed_response['agent']['member_of']).to eq([group1.id, group2.id])
                            expect(parsed_response['agent']['observer_of']).to eq([group3.id])
                            expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id, client2.display_id])
                          end

                          context 'when member_of does not contain the groups' do
                            before do
                              params[:member_of] = [group1.id]
                              role_hash[:groups] = [group1.id, group2.id]
                              role_hash2[:groups] = [group3.id]
                            end

                            it 'renders error' do
                              put :update, params: params, format: :json
                              expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                              expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => 'Cannot assign roles to groups the agent is not a member of', 'code' => 'invalid_value', 'nested_field' => 'roles.groups')
                            end
                          end

                          context 'when invalid group id is passed' do
                            let(:invalid_group_id) { Faker::Number.number(digits: 10) }
                            before do
                              role_hash[:groups] = [invalid_group_id]
                              role_hash2[:groups] = [invalid_group_id]
                            end

                            it 'renders error' do
                              put :update, params: params, format: :json
                              expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                              expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => "There are no records matching the ids: '#{invalid_group_id}'", 'code' => 'invalid_value', 'nested_field' => 'roles.groups')
                            end
                          end
                        end
                      end
                    end
                  end
                end
              end
            end

            context 'when group and roles are passed' do
              let(:group4) { create_group(@account, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID) }
              let(:group5) { create_group(@account, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID) }
              let(:group6) { create_group(@account, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID) }

              context 'when observer_of is passed' do
                let(:params) do
                  {
                    id: user.id,
                    observer_of: [group4.id, group5.id, group6.id],
                    roles: [role_hash, role_hash2]
                  }
                end

                context 'when workspace_ids is passed' do
                  context 'when workspace_ids is passed in role hash' do
                    context 'when global workspace id is passed' do
                      before do
                        role_hash[:workspace_ids] = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
                        role_hash2[:workspace_ids] = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
                        params[:workspace_ids] = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
                      end

                      it 'updates the agent' do
                        put :update, params: params, format: :json
                        expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                        expect(parsed_response['agent']['observer_of']).to eq([group4.id, group5.id, group6.id])
                        expect(parsed_response['agent']['member_of']).to eq([group1.id, group2.id])
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                        expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID])
                      end

                      context 'when assignment_scope is member_groups' do
                        before do
                          role_hash[:assignment_scope] = 'member_groups'
                          role_hash2[:assignment_scope] = 'member_groups'
                        end

                        it 'updates the agent' do
                          put :update, params: params, format: :json
                          expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                          expect(parsed_response['agent']['observer_of']).to eq([group4.id, group5.id, group6.id])
                          expect(parsed_response['agent']['member_of']).to eq([group1.id, group2.id])
                          expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'member_groups', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                          expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'member_groups', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                          expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID])
                        end
                      end

                      context 'when assignment_scope is specified_groups' do
                        before do
                          role_hash[:assignment_scope] = 'specified_groups'
                          role_hash2[:assignment_scope] = 'specified_groups'
                        end

                        context 'when groups are passed' do
                          context 'when groups are not empty' do
                            before do
                              role_hash[:groups] = [group1.id, group4.id]
                              role_hash2[:groups] = [group2.id, group5.id]
                            end

                            it 'updates the agent' do
                              put :update, params: params, format: :json
                              expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                              expect(parsed_response['agent']['observer_of']).to eq([group4.id, group5.id, group6.id])
                              expect(parsed_response['agent']['member_of']).to eq([group1.id, group2.id])
                              expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'specified_groups', 'groups' => [group1.id, group4.id], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                              expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'specified_groups', 'groups' => [group2.id, group5.id], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                              expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID])
                            end
                          end
                        end
                      end
                    end

                    context 'when client workspace id is passed' do
                      before do
                        role_hash[:workspace_ids] = [client.display_id]
                        role_hash2[:workspace_ids] = [client2.display_id]
                        params[:workspace_ids] = [client.display_id, client2.display_id]
                      end

                      it 'updates the agent' do
                        put :update, params: params, format: :json
                        expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                        expect(parsed_response['agent']['observer_of']).to eq([group4.id, group5.id, group6.id])
                        expect(parsed_response['agent']['member_of']).to eq([group1.id, group2.id])
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client.display_id })
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client2.display_id })
                        expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id, client2.display_id])
                      end

                      context 'when assignment_scope is member_groups' do
                        before do
                          role_hash[:assignment_scope] = 'member_groups'
                          role_hash2[:assignment_scope] = 'member_groups'
                        end

                        it 'updates the agent' do
                          put :update, params: params, format: :json
                          expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                          expect(parsed_response['agent']['observer_of']).to eq([group4.id, group5.id, group6.id])
                          expect(parsed_response['agent']['member_of']).to eq([group1.id, group2.id])
                          expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'member_groups', 'groups' => [], 'workspace_id' => client.display_id })
                          expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'member_groups', 'groups' => [], 'workspace_id' => client2.display_id })
                          expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id, client2.display_id])
                        end
                      end

                      context 'when assignment_scope is specified_groups' do
                        before do
                          role_hash[:assignment_scope] = 'specified_groups'
                          role_hash2[:assignment_scope] = 'specified_groups'
                        end

                        context 'when groups are passed' do
                          context 'when groups are not empty' do
                            before do
                              role_hash[:groups] = [group1.id, group4.id]
                              role_hash2[:groups] = [group2.id, group5.id]
                            end

                            it 'updates the agent' do
                              put :update, params: params, format: :json
                              expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                              expect(parsed_response['agent']['observer_of']).to eq([group4.id, group5.id, group6.id])
                              expect(parsed_response['agent']['member_of']).to eq([group1.id, group2.id])
                              expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'specified_groups', 'groups' => [group1.id, group4.id], 'workspace_id' => client.display_id })
                              expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'specified_groups', 'groups' => [group2.id, group5.id], 'workspace_id' => client2.display_id })
                              expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id, client2.display_id])
                            end
                          end
                        end
                      end
                    end

                    context 'when both global and client workspace ids are passed' do
                      before do
                        role_hash[:workspace_ids] = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
                        role_hash2[:workspace_ids] = [client.display_id, client2.display_id]
                        params[:workspace_ids] = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id, client2.display_id]
                      end

                      it 'updates the agent' do
                        put :update, params: params, format: :json
                        expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                        expect(parsed_response['agent']['observer_of']).to eq([group4.id, group5.id, group6.id])
                        expect(parsed_response['agent']['member_of']).to eq([group1.id, group2.id])
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client.display_id })
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client2.display_id })
                        expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id, client2.display_id])
                      end

                      context 'when assignment_scope is member_groups' do
                        before do
                          role_hash[:assignment_scope] = 'member_groups'
                          role_hash2[:assignment_scope] = 'member_groups'
                        end

                        it 'updates the agent' do
                          put :update, params: params, format: :json
                          expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                          expect(parsed_response['agent']['observer_of']).to eq([group4.id, group5.id, group6.id])
                          expect(parsed_response['agent']['member_of']).to eq([group1.id, group2.id])
                          expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'member_groups', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                          expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'member_groups', 'groups' => [], 'workspace_id' => client.display_id })
                          expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'member_groups', 'groups' => [], 'workspace_id' => client2.display_id })
                          expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id, client2.display_id])
                        end
                      end

                      context 'when assignment_scope is specified_groups' do
                        before do
                          role_hash[:assignment_scope] = 'specified_groups'
                          role_hash2[:assignment_scope] = 'specified_groups'
                        end

                        context 'when groups are passed' do
                          context 'when groups are not empty' do
                            before do
                              role_hash[:groups] = [group1.id, group4.id]
                              role_hash2[:groups] = [group2.id, group5.id]
                            end

                            it 'updates the agent' do
                              put :update, params: params, format: :json
                              expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                              expect(parsed_response['agent']['observer_of']).to eq([group4.id, group5.id, group6.id])
                              expect(parsed_response['agent']['member_of']).to eq([group1.id, group2.id])
                              expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'specified_groups', 'groups' => [group1.id, group4.id], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                              expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'specified_groups', 'groups' => [group2.id, group5.id], 'workspace_id' => client.display_id })
                              expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'specified_groups', 'groups' => [group2.id, group5.id], 'workspace_id' => client2.display_id })
                              expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id, client2.display_id])
                            end
                          end
                        end
                      end
                    end

                    context 'when multiple workspace ids are passed' do
                      before do
                        role_hash[:workspace_ids] = [client.display_id, client2.display_id]
                        role_hash2[:workspace_ids] = [client3.display_id, client4.display_id]
                        params[:workspace_ids] = [client.display_id, client2.display_id, client3.display_id, client4.display_id]
                      end

                      it 'updates the agent' do
                        put :update, params: params, format: :json
                        expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                        expect(parsed_response['agent']['observer_of']).to eq([group4.id, group5.id, group6.id])
                        expect(parsed_response['agent']['member_of']).to eq([group1.id, group2.id])
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client.display_id })
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client2.display_id })
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client3.display_id })
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client4.display_id })
                        expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id, client2.display_id, client3.display_id, client4.display_id])
                      end

                      context 'when assignment_scope is member_groups' do
                        before do
                          role_hash[:assignment_scope] = 'member_groups'
                          role_hash2[:assignment_scope] = 'member_groups'
                        end

                        it 'updates the agent' do
                          put :update, params: params, format: :json
                          expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                          expect(parsed_response['agent']['observer_of']).to eq([group4.id, group5.id, group6.id])
                          expect(parsed_response['agent']['member_of']).to eq([group1.id, group2.id])
                          expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'member_groups', 'groups' => [], 'workspace_id' => client.display_id })
                          expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'member_groups', 'groups' => [], 'workspace_id' => client2.display_id })
                          expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'member_groups', 'groups' => [], 'workspace_id' => client3.display_id })
                          expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'member_groups', 'groups' => [], 'workspace_id' => client4.display_id })
                          expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id, client2.display_id, client3.display_id, client4.display_id])
                        end
                      end

                      context 'when assignment_scope is specified_groups' do
                        before do
                          role_hash[:assignment_scope] = 'specified_groups'
                          role_hash2[:assignment_scope] = 'specified_groups'
                        end

                        context 'when groups are passed' do
                          context 'when groups are not empty' do
                            before do
                              role_hash[:groups] = [group1.id, group4.id]
                              role_hash2[:groups] = [group2.id, group5.id]
                            end

                            it 'updates the agent' do
                              put :update, params: params, format: :json
                              expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                              expect(parsed_response['agent']['observer_of']).to eq([group4.id, group5.id, group6.id])
                              expect(parsed_response['agent']['member_of']).to eq([group1.id, group2.id])
                              expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'specified_groups', 'groups' => [group1.id, group4.id], 'workspace_id' => client.display_id })
                              expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'specified_groups', 'groups' => [group1.id, group4.id], 'workspace_id' => client2.display_id })
                              expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'specified_groups', 'groups' => [group2.id, group5.id], 'workspace_id' => client3.display_id })
                              expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'specified_groups', 'groups' => [group2.id, group5.id], 'workspace_id' => client4.display_id })
                              expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id, client2.display_id, client3.display_id, client4.display_id])
                            end
                          end
                        end
                      end
                    end
                  end
                end

                context 'when both existing and new groups are passed' do
                  let(:params) do
                    {
                      id: user.id,
                      observer_of: [group3.id, group4.id, group5.id],
                      roles: [role_hash, role_hash2]
                    }
                  end

                  context 'when workspace_ids is passed' do
                    context 'when workspace_ids is passed in role hash' do
                      context 'when global workspace id is passed' do
                        before do
                          role_hash[:workspace_ids] = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
                          role_hash2[:workspace_ids] = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
                          params[:workspace_ids] = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
                        end

                        it 'updates the agent' do
                          put :update, params: params, format: :json
                          expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                          expect(parsed_response['agent']['observer_of']).to eq([group3.id, group4.id, group5.id])
                          expect(parsed_response['agent']['member_of']).to eq([group1.id, group2.id])
                          expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                          expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                          expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID])
                        end

                        context 'when assignment_scope is member_groups' do
                          before do
                            role_hash[:assignment_scope] = 'member_groups'
                            role_hash2[:assignment_scope] = 'member_groups'
                          end

                          it 'updates the agent' do
                            put :update, params: params, format: :json
                            expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                            expect(parsed_response['agent']['observer_of']).to eq([group3.id, group4.id, group5.id])
                            expect(parsed_response['agent']['member_of']).to eq([group1.id, group2.id])
                            expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'member_groups', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                            expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'member_groups', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                            expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID])
                          end
                        end

                        context 'when assignment_scope is specified_groups' do
                          before do
                            role_hash[:assignment_scope] = 'specified_groups'
                            role_hash2[:assignment_scope] = 'specified_groups'
                          end

                          context 'when groups are passed' do
                            context 'when groups are not empty' do
                              before do
                                role_hash[:groups] = [group1.id, group3.id]
                                role_hash2[:groups] = [group2.id, group5.id]
                              end

                              it 'updates the agent' do
                                put :update, params: params, format: :json
                                expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                                expect(parsed_response['agent']['observer_of']).to eq([group3.id, group4.id, group5.id])
                                expect(parsed_response['agent']['member_of']).to eq([group1.id, group2.id])
                                expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'specified_groups', 'groups' => [group1.id, group3.id], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                                expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'specified_groups', 'groups' => [group2.id, group5.id], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                                expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID])
                              end
                            end
                          end
                        end
                      end

                      context 'when client workspace id is passed' do
                        before do
                          role_hash[:workspace_ids] = [client.display_id]
                          role_hash2[:workspace_ids] = [client2.display_id]
                          params[:workspace_ids] = [client.display_id, client2.display_id]
                        end

                        it 'updates the agent' do
                          put :update, params: params, format: :json
                          expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                          expect(parsed_response['agent']['observer_of']).to eq([group3.id, group4.id, group5.id])
                          expect(parsed_response['agent']['member_of']).to eq([group1.id, group2.id])
                          expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client.display_id })
                          expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client2.display_id })
                          expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id, client2.display_id])
                        end

                        context 'when assignment_scope is member_groups' do
                          before do
                            role_hash[:assignment_scope] = 'member_groups'
                            role_hash2[:assignment_scope] = 'member_groups'
                          end

                          it 'updates the agent' do
                            put :update, params: params, format: :json
                            expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                            expect(parsed_response['agent']['observer_of']).to eq([group3.id, group4.id, group5.id])
                            expect(parsed_response['agent']['member_of']).to eq([group1.id, group2.id])
                            expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'member_groups', 'groups' => [], 'workspace_id' => client.display_id })
                            expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'member_groups', 'groups' => [], 'workspace_id' => client2.display_id })
                            expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id, client2.display_id])
                          end
                        end

                        context 'when assignment_scope is specified_groups' do
                          before do
                            role_hash[:assignment_scope] = 'specified_groups'
                            role_hash2[:assignment_scope] = 'specified_groups'
                          end

                          context 'when groups are passed' do
                            context 'when groups are not empty' do
                              before do
                                role_hash[:groups] = [group1.id, group3.id]
                                role_hash2[:groups] = [group2.id, group5.id]
                              end

                              it 'updates the agent' do
                                put :update, params: params, format: :json
                                expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                                expect(parsed_response['agent']['observer_of']).to eq([group3.id, group4.id, group5.id])
                                expect(parsed_response['agent']['member_of']).to eq([group1.id, group2.id])
                                expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'specified_groups', 'groups' => [group1.id, group3.id], 'workspace_id' => client.display_id })
                                expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'specified_groups', 'groups' => [group2.id, group5.id], 'workspace_id' => client2.display_id })
                                expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id, client2.display_id])
                              end
                            end
                          end
                        end
                      end

                      context 'when both global and client workspace ids are passed' do
                        before do
                          role_hash[:workspace_ids] = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
                          role_hash2[:workspace_ids] = [client.display_id, client2.display_id]
                          params[:workspace_ids] = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id, client2.display_id]
                        end

                        it 'updates the agent' do
                          put :update, params: params, format: :json
                          expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                          expect(parsed_response['agent']['observer_of']).to eq([group3.id, group4.id, group5.id])
                          expect(parsed_response['agent']['member_of']).to eq([group1.id, group2.id])
                          expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                          expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client.display_id })
                          expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client2.display_id })
                          expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id, client2.display_id])
                        end

                        context 'when assignment_scope is member_groups' do
                          before do
                            role_hash[:assignment_scope] = 'member_groups'
                            role_hash2[:assignment_scope] = 'member_groups'
                          end

                          it 'updates the agent' do
                            put :update, params: params, format: :json
                            expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                            expect(parsed_response['agent']['observer_of']).to eq([group3.id, group4.id, group5.id])
                            expect(parsed_response['agent']['member_of']).to eq([group1.id, group2.id])
                            expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'member_groups', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                            expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'member_groups', 'groups' => [], 'workspace_id' => client.display_id })
                            expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'member_groups', 'groups' => [], 'workspace_id' => client2.display_id })
                            expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id, client2.display_id])
                          end
                        end

                        context 'when assignment_scope is specified_groups' do
                          before do
                            role_hash[:assignment_scope] = 'specified_groups'
                            role_hash2[:assignment_scope] = 'specified_groups'
                          end

                          context 'when groups are passed' do
                            context 'when groups are not empty' do
                              before do
                                role_hash[:groups] = [group1.id, group3.id]
                                role_hash2[:groups] = [group2.id, group5.id]
                              end

                              it 'updates the agent' do
                                put :update, params: params, format: :json
                                expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                                expect(parsed_response['agent']['observer_of']).to eq([group3.id, group4.id, group5.id])
                                expect(parsed_response['agent']['member_of']).to eq([group1.id, group2.id])
                                expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'specified_groups', 'groups' => [group1.id, group3.id], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                                expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'specified_groups', 'groups' => [group2.id, group5.id], 'workspace_id' => client.display_id })
                                expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'specified_groups', 'groups' => [group2.id, group5.id], 'workspace_id' => client2.display_id })
                                expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id, client2.display_id])
                              end
                            end
                          end
                        end
                      end

                      context 'when multiple workspace ids are passed' do
                        before do
                          role_hash[:workspace_ids] = [client.display_id, client2.display_id]
                          role_hash2[:workspace_ids] = [client3.display_id, client4.display_id]
                          params[:workspace_ids] = [client.display_id, client2.display_id, client3.display_id, client4.display_id]
                        end

                        it 'updates the agent' do
                          put :update, params: params, format: :json
                          expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                          expect(parsed_response['agent']['observer_of']).to eq([group3.id, group4.id, group5.id])
                          expect(parsed_response['agent']['member_of']).to eq([group1.id, group2.id])
                          expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client.display_id })
                          expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client2.display_id })
                          expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client3.display_id })
                          expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client4.display_id })
                          expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id, client2.display_id, client3.display_id, client4.display_id])
                        end

                        context 'when assignment_scope is member_groups' do
                          before do
                            role_hash[:assignment_scope] = 'member_groups'
                            role_hash2[:assignment_scope] = 'member_groups'
                          end

                          it 'updates the agent' do
                            put :update, params: params, format: :json
                            expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                            expect(parsed_response['agent']['observer_of']).to eq([group3.id, group4.id, group5.id])
                            expect(parsed_response['agent']['member_of']).to eq([group1.id, group2.id])
                            expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'member_groups', 'groups' => [], 'workspace_id' => client.display_id })
                            expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'member_groups', 'groups' => [], 'workspace_id' => client2.display_id })
                            expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'member_groups', 'groups' => [], 'workspace_id' => client3.display_id })
                            expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'member_groups', 'groups' => [], 'workspace_id' => client4.display_id })
                            expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id, client2.display_id, client3.display_id, client4.display_id])
                          end
                        end

                        context 'when assignment_scope is specified_groups' do
                          before do
                            role_hash[:assignment_scope] = 'specified_groups'
                            role_hash2[:assignment_scope] = 'specified_groups'
                          end

                          context 'when groups are passed' do
                            context 'when groups are not empty' do
                              before do
                                role_hash[:groups] = [group1.id, group3.id]
                                role_hash2[:groups] = [group2.id, group5.id]
                              end

                              it 'updates the agent' do
                                put :update, params: params, format: :json
                                expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                                expect(parsed_response['agent']['observer_of']).to eq([group3.id, group4.id, group5.id])
                                expect(parsed_response['agent']['member_of']).to eq([group1.id, group2.id])
                                expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'specified_groups', 'groups' => [group1.id, group3.id], 'workspace_id' => client.display_id })
                                expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'specified_groups', 'groups' => [group1.id, group3.id], 'workspace_id' => client2.display_id })
                                expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'specified_groups', 'groups' => [group2.id, group5.id], 'workspace_id' => client3.display_id })
                                expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'specified_groups', 'groups' => [group2.id, group5.id], 'workspace_id' => client4.display_id })
                                expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id, client2.display_id, client3.display_id, client4.display_id])
                              end
                            end
                          end
                        end
                      end
                    end
                  end
                end
              end

              context 'when member_of is passed' do
                let(:params) do
                  {
                    id: user.id,
                    member_of: [group4.id, group5.id, group6.id],
                    roles: [role_hash, role_hash2]
                  }
                end

                context 'when workspace_ids is passed' do
                  context 'when workspace_ids is passed in role hash' do
                    context 'when global workspace id is passed' do
                      before do
                        role_hash[:workspace_ids] = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
                        role_hash2[:workspace_ids] = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
                        params[:workspace_ids] = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
                      end

                      it 'updates the agent' do
                        put :update, params: params, format: :json
                        expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                        expect(parsed_response['agent']['observer_of']).to eq([group3.id])
                        expect(parsed_response['agent']['member_of']).to eq([group4.id, group5.id, group6.id])
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                        expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID])
                      end

                      context 'when assignment_scope is member_groups' do
                        before do
                          role_hash[:assignment_scope] = 'member_groups'
                          role_hash2[:assignment_scope] = 'member_groups'
                        end

                        it 'updates the agent' do
                          put :update, params: params, format: :json
                          expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                          expect(parsed_response['agent']['observer_of']).to eq([group3.id])
                          expect(parsed_response['agent']['member_of']).to eq([group4.id, group5.id, group6.id])
                          expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'member_groups', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                          expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'member_groups', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                          expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID])
                        end
                      end

                      context 'when assignment_scope is specified_groups' do
                        before do
                          role_hash[:assignment_scope] = 'specified_groups'
                          role_hash2[:assignment_scope] = 'specified_groups'
                        end

                        context 'when groups are passed' do
                          context 'when groups are not empty' do
                            before do
                              role_hash[:groups] = [group3.id, group4.id]
                              role_hash2[:groups] = [group3.id, group5.id]
                            end

                            it 'updates the agent' do
                              put :update, params: params, format: :json
                              expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                              expect(parsed_response['agent']['observer_of']).to eq([group3.id])
                              expect(parsed_response['agent']['member_of']).to eq([group4.id, group5.id, group6.id])
                              expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'specified_groups', 'groups' => [group3.id, group4.id], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                              expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'specified_groups', 'groups' => [group3.id, group5.id], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                              expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID])
                            end
                          end
                        end
                      end
                    end

                    context 'when client workspace id is passed' do
                      before do
                        role_hash[:workspace_ids] = [client.display_id]
                        role_hash2[:workspace_ids] = [client2.display_id]
                        params[:workspace_ids] = [client.display_id, client2.display_id]
                      end

                      it 'updates the agent' do
                        put :update, params: params, format: :json
                        expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                        expect(parsed_response['agent']['observer_of']).to eq([group3.id])
                        expect(parsed_response['agent']['member_of']).to eq([group4.id, group5.id, group6.id])
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client.display_id })
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client2.display_id })
                        expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id, client2.display_id])
                      end

                      context 'when assignment_scope is member_groups' do
                        before do
                          role_hash[:assignment_scope] = 'member_groups'
                          role_hash2[:assignment_scope] = 'member_groups'
                        end

                        it 'updates the agent' do
                          put :update, params: params, format: :json
                          expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                          expect(parsed_response['agent']['observer_of']).to eq([group3.id])
                          expect(parsed_response['agent']['member_of']).to eq([group4.id, group5.id, group6.id])
                          expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'member_groups', 'groups' => [], 'workspace_id' => client.display_id })
                          expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'member_groups', 'groups' => [], 'workspace_id' => client2.display_id })
                          expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id, client2.display_id])
                        end
                      end

                      context 'when assignment_scope is specified_groups' do
                        before do
                          role_hash[:assignment_scope] = 'specified_groups'
                          role_hash2[:assignment_scope] = 'specified_groups'
                        end

                        context 'when groups are passed' do
                          context 'when groups are not empty' do
                            before do
                              role_hash[:groups] = [group3.id, group4.id]
                              role_hash2[:groups] = [group3.id, group5.id]
                            end

                            it 'updates the agent' do
                              put :update, params: params, format: :json
                              expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                              expect(parsed_response['agent']['observer_of']).to eq([group3.id])
                              expect(parsed_response['agent']['member_of']).to eq([group4.id, group5.id, group6.id])
                              expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'specified_groups', 'groups' => [group3.id, group4.id], 'workspace_id' => client.display_id })
                              expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'specified_groups', 'groups' => [group3.id, group5.id], 'workspace_id' => client2.display_id })
                              expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id, client2.display_id])
                            end
                          end
                        end
                      end
                    end

                    context 'when both global and client workspace ids are passed' do
                      before do
                        role_hash[:workspace_ids] = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
                        role_hash2[:workspace_ids] = [client.display_id, client2.display_id]
                        params[:workspace_ids] = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id, client2.display_id]
                      end

                      it 'updates the agent' do
                        put :update, params: params, format: :json
                        expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                        expect(parsed_response['agent']['observer_of']).to eq([group3.id])
                        expect(parsed_response['agent']['member_of']).to eq([group4.id, group5.id, group6.id])
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client.display_id })
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client2.display_id })
                        expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id, client2.display_id])
                      end

                      context 'when assignment_scope is member_groups' do
                        before do
                          role_hash[:assignment_scope] = 'member_groups'
                          role_hash2[:assignment_scope] = 'member_groups'
                        end

                        it 'updates the agent' do
                          put :update, params: params, format: :json
                          expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                          expect(parsed_response['agent']['observer_of']).to eq([group3.id])
                          expect(parsed_response['agent']['member_of']).to eq([group4.id, group5.id, group6.id])
                          expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'member_groups', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                          expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'member_groups', 'groups' => [], 'workspace_id' => client.display_id })
                          expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'member_groups', 'groups' => [], 'workspace_id' => client2.display_id })
                          expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id, client2.display_id])
                        end
                      end

                      context 'when assignment_scope is specified_groups' do
                        before do
                          role_hash[:assignment_scope] = 'specified_groups'
                          role_hash2[:assignment_scope] = 'specified_groups'
                        end

                        context 'when groups are passed' do
                          context 'when groups are not empty' do
                            before do
                              role_hash[:groups] = [group3.id, group4.id]
                              role_hash2[:groups] = [group3.id, group5.id]
                            end

                            it 'updates the agent' do
                              put :update, params: params, format: :json
                              expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                              expect(parsed_response['agent']['observer_of']).to eq([group3.id])
                              expect(parsed_response['agent']['member_of']).to eq([group4.id, group5.id, group6.id])
                              expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'specified_groups', 'groups' => [group3.id, group4.id], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                              expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'specified_groups', 'groups' => [group3.id, group5.id], 'workspace_id' => client.display_id })
                              expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'specified_groups', 'groups' => [group3.id, group5.id], 'workspace_id' => client2.display_id })
                              expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id, client2.display_id])
                            end
                          end
                        end
                      end
                    end

                    context 'when multiple workspace ids are passed' do
                      before do
                        role_hash[:workspace_ids] = [client.display_id, client2.display_id]
                        role_hash2[:workspace_ids] = [client3.display_id, client4.display_id]
                        params[:workspace_ids] = [client.display_id, client2.display_id, client3.display_id, client4.display_id]
                      end

                      it 'updates the agent' do
                        put :update, params: params, format: :json
                        expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                        expect(parsed_response['agent']['observer_of']).to eq([group3.id])
                        expect(parsed_response['agent']['member_of']).to eq([group4.id, group5.id, group6.id])
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client.display_id })
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client2.display_id })
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client3.display_id })
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client4.display_id })
                        expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id, client2.display_id, client3.display_id, client4.display_id])
                      end

                      context 'when assignment_scope is member_groups' do
                        before do
                          role_hash[:assignment_scope] = 'member_groups'
                          role_hash2[:assignment_scope] = 'member_groups'
                        end

                        it 'updates the agent' do
                          put :update, params: params, format: :json
                          expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                          expect(parsed_response['agent']['observer_of']).to eq([group3.id])
                          expect(parsed_response['agent']['member_of']).to eq([group4.id, group5.id, group6.id])
                          expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'member_groups', 'groups' => [], 'workspace_id' => client.display_id })
                          expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'member_groups', 'groups' => [], 'workspace_id' => client2.display_id })
                          expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'member_groups', 'groups' => [], 'workspace_id' => client3.display_id })
                          expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'member_groups', 'groups' => [], 'workspace_id' => client4.display_id })
                          expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id, client2.display_id, client3.display_id, client4.display_id])
                        end
                      end

                      context 'when assignment_scope is specified_groups' do
                        before do
                          role_hash[:assignment_scope] = 'specified_groups'
                          role_hash2[:assignment_scope] = 'specified_groups'
                        end

                        context 'when groups are passed' do
                          context 'when groups are not empty' do
                            before do
                              role_hash[:groups] = [group3.id, group4.id]
                              role_hash2[:groups] = [group3.id, group5.id]
                            end

                            it 'updates the agent' do
                              put :update, params: params, format: :json
                              expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                              expect(parsed_response['agent']['observer_of']).to eq([group3.id])
                              expect(parsed_response['agent']['member_of']).to eq([group4.id, group5.id, group6.id])
                              expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'specified_groups', 'groups' => [group3.id, group4.id], 'workspace_id' => client.display_id })
                              expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'specified_groups', 'groups' => [group3.id, group4.id], 'workspace_id' => client2.display_id })
                              expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'specified_groups', 'groups' => [group3.id, group5.id], 'workspace_id' => client3.display_id })
                              expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'specified_groups', 'groups' => [group3.id, group5.id], 'workspace_id' => client4.display_id })
                              expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id, client2.display_id, client3.display_id, client4.display_id])
                            end
                          end
                        end
                      end
                    end
                  end
                end

                context 'when both existing and new groups are passed' do
                  let(:params) do
                    {
                      id: user.id,
                      member_of: [group2.id, group4.id, group5.id],
                      roles: [role_hash, role_hash2]
                    }
                  end

                  context 'when workspace_ids is passed' do
                    context 'when workspace_ids is passed in role hash' do
                      context 'when global workspace id is passed' do
                        before do
                          role_hash[:workspace_ids] = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
                          role_hash2[:workspace_ids] = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
                          params[:workspace_ids] = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
                        end

                        it 'updates the agent' do
                          put :update, params: params, format: :json
                          expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                          expect(parsed_response['agent']['observer_of']).to eq([group3.id])
                          expect(parsed_response['agent']['member_of']).to eq([group2.id, group4.id, group5.id])
                          expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                          expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                          expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID])
                        end

                        context 'when assignment_scope is member_groups' do
                          before do
                            role_hash[:assignment_scope] = 'member_groups'
                            role_hash2[:assignment_scope] = 'member_groups'
                          end

                          it 'updates the agent' do
                            put :update, params: params, format: :json
                            expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                            expect(parsed_response['agent']['observer_of']).to eq([group3.id])
                            expect(parsed_response['agent']['member_of']).to eq([group2.id, group4.id, group5.id])
                            expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'member_groups', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                            expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'member_groups', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                            expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID])
                          end
                        end

                        context 'when assignment_scope is specified_groups' do
                          before do
                            role_hash[:assignment_scope] = 'specified_groups'
                            role_hash2[:assignment_scope] = 'specified_groups'
                          end

                          context 'when groups are passed' do
                            context 'when groups are not empty' do
                              before do
                                role_hash[:groups] = [group2.id, group3.id]
                                role_hash2[:groups] = [group2.id, group5.id]
                              end

                              it 'updates the agent' do
                                put :update, params: params, format: :json
                                expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                                expect(parsed_response['agent']['observer_of']).to eq([group3.id])
                                expect(parsed_response['agent']['member_of']).to eq([group2.id, group4.id, group5.id])
                                expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'specified_groups', 'groups' => [group2.id, group3.id], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                                expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'specified_groups', 'groups' => [group2.id, group5.id], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                                expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID])
                              end
                            end
                          end
                        end
                      end

                      context 'when client workspace id is passed' do
                        before do
                          role_hash[:workspace_ids] = [client.display_id]
                          role_hash2[:workspace_ids] = [client2.display_id]
                          params[:workspace_ids] = [client.display_id, client2.display_id]
                        end

                        it 'updates the agent' do
                          put :update, params: params, format: :json
                          expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                          expect(parsed_response['agent']['observer_of']).to eq([group3.id])
                          expect(parsed_response['agent']['member_of']).to eq([group2.id, group4.id, group5.id])
                          expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client.display_id })
                          expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client2.display_id })
                          expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id, client2.display_id])
                        end

                        context 'when assignment_scope is member_groups' do
                          before do
                            role_hash[:assignment_scope] = 'member_groups'
                            role_hash2[:assignment_scope] = 'member_groups'
                          end

                          it 'updates the agent' do
                            put :update, params: params, format: :json
                            expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                            expect(parsed_response['agent']['observer_of']).to eq([group3.id])
                            expect(parsed_response['agent']['member_of']).to eq([group2.id, group4.id, group5.id])
                            expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'member_groups', 'groups' => [], 'workspace_id' => client.display_id })
                            expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'member_groups', 'groups' => [], 'workspace_id' => client2.display_id })
                            expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id, client2.display_id])
                          end

                          context 'when assignment_scope is specified_groups' do
                            before do
                              role_hash[:assignment_scope] = 'specified_groups'
                              role_hash2[:assignment_scope] = 'specified_groups'
                            end

                            context 'when groups are passed' do
                              context 'when groups are not empty' do
                                before do
                                  role_hash[:groups] = [group2.id, group3.id]
                                  role_hash2[:groups] = [group2.id, group5.id]
                                end

                                it 'updates the agent' do
                                  put :update, params: params, format: :json
                                  expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                                  expect(parsed_response['agent']['observer_of']).to eq([group3.id])
                                  expect(parsed_response['agent']['member_of']).to eq([group2.id, group4.id, group5.id])
                                  expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'specified_groups', 'groups' => [group2.id, group3.id], 'workspace_id' => client.display_id })
                                  expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'specified_groups', 'groups' => [group2.id, group5.id], 'workspace_id' => client2.display_id })
                                  expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id, client2.display_id])
                                end
                              end
                            end
                          end
                        end
                      end

                      context 'when multiple workspace ids are passed' do
                        before do
                          role_hash[:workspace_ids] = [client.display_id, client2.display_id]
                          role_hash2[:workspace_ids] = [client3.display_id, client4.display_id]
                          params[:workspace_ids] = [client.display_id, client2.display_id, client3.display_id, client4.display_id]
                        end

                        it 'updates the agent' do
                          put :update, params: params, format: :json
                          expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                          expect(parsed_response['agent']['observer_of']).to eq([group3.id])
                          expect(parsed_response['agent']['member_of']).to eq([group2.id, group4.id, group5.id])
                          expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client.display_id })
                          expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client2.display_id })
                          expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client3.display_id })
                          expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client4.display_id })
                          expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id, client2.display_id, client3.display_id, client4.display_id])
                        end

                        context 'when assignment_scope is member_groups' do
                          before do
                            role_hash[:assignment_scope] = 'member_groups'
                            role_hash2[:assignment_scope] = 'member_groups'
                          end

                          it 'updates the agent' do
                            put :update, params: params, format: :json
                            expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                            expect(parsed_response['agent']['observer_of']).to eq([group3.id])
                            expect(parsed_response['agent']['member_of']).to eq([group2.id, group4.id, group5.id])
                            expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'member_groups', 'groups' => [], 'workspace_id' => client.display_id })
                            expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'member_groups', 'groups' => [], 'workspace_id' => client2.display_id })
                            expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'member_groups', 'groups' => [], 'workspace_id' => client3.display_id })
                            expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'member_groups', 'groups' => [], 'workspace_id' => client4.display_id })
                            expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id, client2.display_id, client3.display_id, client4.display_id])
                          end
                        end
                      end

                      context 'when both global and client workspace ids are passed' do
                        before do
                          role_hash[:workspace_ids] = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
                          role_hash2[:workspace_ids] = [client.display_id, client2.display_id]
                          params[:workspace_ids] = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id, client2.display_id]
                        end

                        it 'updates the agent' do
                          put :update, params: params, format: :json
                          expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                          expect(parsed_response['agent']['observer_of']).to eq([group3.id])
                          expect(parsed_response['agent']['member_of']).to eq([group2.id, group4.id, group5.id])
                          expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                          expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client.display_id })
                          expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client2.display_id })
                          expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id, client2.display_id])
                        end

                        context 'when assignment_scope is member_groups' do
                          before do
                            role_hash[:assignment_scope] = 'member_groups'
                            role_hash2[:assignment_scope] = 'member_groups'
                          end

                          it 'updates the agent' do
                            put :update, params: params, format: :json
                            expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                            expect(parsed_response['agent']['observer_of']).to eq([group3.id])
                            expect(parsed_response['agent']['member_of']).to eq([group2.id, group4.id, group5.id])
                            expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'member_groups', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                            expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'member_groups', 'groups' => [], 'workspace_id' => client.display_id })
                            expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'member_groups', 'groups' => [], 'workspace_id' => client2.display_id })
                            expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id, client2.display_id])
                          end

                          context 'when assignment_scope is specified_groups' do
                            before do
                              role_hash[:assignment_scope] = 'specified_groups'
                              role_hash2[:assignment_scope] = 'specified_groups'
                            end

                            context 'when groups are passed' do
                              context 'when groups are not empty' do
                                before do
                                  role_hash[:groups] = [group2.id, group3.id]
                                  role_hash2[:groups] = [group2.id, group5.id]
                                end

                                it 'updates the agent' do
                                  put :update, params: params, format: :json
                                  expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                                  expect(parsed_response['agent']['observer_of']).to eq([group3.id])
                                  expect(parsed_response['agent']['member_of']).to eq([group2.id, group4.id, group5.id])
                                  expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'specified_groups', 'groups' => [group2.id, group3.id], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                                  expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'specified_groups', 'groups' => [group2.id, group5.id], 'workspace_id' => client.display_id })
                                  expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'specified_groups', 'groups' => [group2.id, group5.id], 'workspace_id' => client2.display_id })
                                  expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id, client2.display_id])
                                end
                              end
                            end
                          end
                        end
                      end
                    end
                  end
                end
              end

              context 'both member_of and observer_of are passed' do
                let(:params) do
                  {
                    id: user.id,
                    member_of: [group4.id, group5.id],
                    observer_of: [group6.id],
                    roles: [role_hash, role_hash2]
                  }
                end

                context 'when workspace_ids is passed' do
                  context 'when workspace_ids is passed in role hash' do
                    context 'when global workspace id is passed' do
                      before do
                        role_hash[:workspace_ids] = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
                        role_hash2[:workspace_ids] = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
                        params[:workspace_ids] = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
                      end

                      it 'updates the agent' do
                        put :update, params: params, format: :json
                        expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                        expect(parsed_response['agent']['observer_of']).to eq([group6.id])
                        expect(parsed_response['agent']['member_of']).to eq([group4.id, group5.id])
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                        expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID])
                      end

                      context 'when assignment_scope is member_groups' do
                        before do
                          role_hash[:assignment_scope] = 'member_groups'
                          role_hash2[:assignment_scope] = 'member_groups'
                        end

                        it 'updates the agent' do
                          put :update, params: params, format: :json
                          expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                          expect(parsed_response['agent']['observer_of']).to eq([group6.id])
                          expect(parsed_response['agent']['member_of']).to eq([group4.id, group5.id])
                          expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'member_groups', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                          expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'member_groups', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                          expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID])
                        end
                      end

                      context 'when assignment_scope is specified_groups' do
                        before do
                          role_hash[:assignment_scope] = 'specified_groups'
                          role_hash2[:assignment_scope] = 'specified_groups'
                        end

                        context 'when groups are passed' do
                          context 'when groups are not empty' do
                            before do
                              role_hash[:groups] = [group4.id, group6.id]
                              role_hash2[:groups] = [group5.id, group6.id]
                            end

                            it 'updates the agent' do
                              put :update, params: params, format: :json
                              expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                              expect(parsed_response['agent']['observer_of']).to eq([group6.id])
                              expect(parsed_response['agent']['member_of']).to eq([group4.id, group5.id])
                              expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'specified_groups', 'groups' => [group4.id, group6.id], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                              expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'specified_groups', 'groups' => [group5.id, group6.id], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                              expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID])
                            end
                          end
                        end
                      end
                    end

                    context 'when client workspace id is passed' do
                      before do
                        role_hash[:workspace_ids] = [client.display_id]
                        role_hash2[:workspace_ids] = [client2.display_id]
                        params[:workspace_ids] = [client.display_id, client2.display_id]
                      end

                      it 'updates the agent' do
                        put :update, params: params, format: :json
                        expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                        expect(parsed_response['agent']['observer_of']).to eq([group6.id])
                        expect(parsed_response['agent']['member_of']).to eq([group4.id, group5.id])
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client.display_id })
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client2.display_id })
                        expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id, client2.display_id])
                      end

                      context 'when assignment_scope is member_groups' do
                        before do
                          role_hash[:assignment_scope] = 'member_groups'
                          role_hash2[:assignment_scope] = 'member_groups'
                        end

                        it 'updates the agent' do
                          put :update, params: params, format: :json
                          expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                          expect(parsed_response['agent']['observer_of']).to eq([group6.id])
                          expect(parsed_response['agent']['member_of']).to eq([group4.id, group5.id])
                          expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'member_groups', 'groups' => [], 'workspace_id' => client.display_id })
                          expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'member_groups', 'groups' => [], 'workspace_id' => client2.display_id })
                          expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id, client2.display_id])
                        end
                      end

                      context 'when assignment_scope is specified_groups' do
                        before do
                          role_hash[:assignment_scope] = 'specified_groups'
                          role_hash2[:assignment_scope] = 'specified_groups'
                        end

                        context 'when groups are passed' do
                          context 'when groups are not empty' do
                            before do
                              role_hash[:groups] = [group4.id, group6.id]
                              role_hash2[:groups] = [group5.id, group6.id]
                            end

                            it 'updates the agent' do
                              put :update, params: params, format: :json
                              expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                              expect(parsed_response['agent']['observer_of']).to eq([group6.id])
                              expect(parsed_response['agent']['member_of']).to eq([group4.id, group5.id])
                              expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'specified_groups', 'groups' => [group4.id, group6.id], 'workspace_id' => client.display_id })
                              expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'specified_groups', 'groups' => [group5.id, group6.id], 'workspace_id' => client2.display_id })
                              expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id, client2.display_id])
                            end
                          end
                        end
                      end
                    end

                    context 'when multiple workspace ids are passed' do
                      before do
                        role_hash[:workspace_ids] = [client.display_id, client2.display_id]
                        role_hash2[:workspace_ids] = [client3.display_id, client4.display_id]
                        params[:workspace_ids] = [client.display_id, client2.display_id, client3.display_id, client4.display_id]
                      end

                      it 'updates the agent' do
                        put :update, params: params, format: :json
                        expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                        expect(parsed_response['agent']['observer_of']).to eq([group6.id])
                        expect(parsed_response['agent']['member_of']).to eq([group4.id, group5.id])
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client.display_id })
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client2.display_id })
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client3.display_id })
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client4.display_id })
                        expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id, client2.display_id, client3.display_id, client4.display_id])
                      end

                      context 'when assignment_scope is member_groups' do
                        before do
                          role_hash[:assignment_scope] = 'member_groups'
                          role_hash2[:assignment_scope] = 'member_groups'
                        end

                        it 'updates the agent' do
                          put :update, params: params, format: :json
                          expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                          expect(parsed_response['agent']['observer_of']).to eq([group6.id])
                          expect(parsed_response['agent']['member_of']).to eq([group4.id, group5.id])
                          expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'member_groups', 'groups' => [], 'workspace_id' => client.display_id })
                          expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'member_groups', 'groups' => [], 'workspace_id' => client2.display_id })
                          expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'member_groups', 'groups' => [], 'workspace_id' => client3.display_id })
                          expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'member_groups', 'groups' => [], 'workspace_id' => client4.display_id })
                          expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id, client2.display_id, client3.display_id, client4.display_id])
                        end
                      end

                      context 'when assignment_scope is specified_groups' do
                        before do
                          role_hash[:assignment_scope] = 'specified_groups'
                          role_hash2[:assignment_scope] = 'specified_groups'
                        end

                        context 'when groups are passed' do
                          context 'when groups are not empty' do
                            before do
                              role_hash[:groups] = [group4.id, group6.id]
                              role_hash2[:groups] = [group5.id, group6.id]
                            end

                            it 'updates the agent' do
                              put :update, params: params, format: :json
                              expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                              expect(parsed_response['agent']['observer_of']).to eq([group6.id])
                              expect(parsed_response['agent']['member_of']).to eq([group4.id, group5.id])
                              expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'specified_groups', 'groups' => [group4.id, group6.id], 'workspace_id' => client.display_id })
                              expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'specified_groups', 'groups' => [group4.id, group6.id], 'workspace_id' => client2.display_id })
                              expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'specified_groups', 'groups' => [group5.id, group6.id], 'workspace_id' => client3.display_id })
                              expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'specified_groups', 'groups' => [group5.id, group6.id], 'workspace_id' => client4.display_id })
                              expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id, client2.display_id, client3.display_id, client4.display_id])
                            end
                          end
                        end
                      end
                    end

                    context 'when both global and client workspace ids are passed' do
                      before do
                        role_hash[:workspace_ids] = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
                        role_hash2[:workspace_ids] = [client.display_id, client2.display_id]
                        params[:workspace_ids] = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id, client2.display_id]
                      end

                      it 'updates the agent' do
                        put :update, params: params, format: :json
                        expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                        expect(parsed_response['agent']['observer_of']).to eq([group6.id])
                        expect(parsed_response['agent']['member_of']).to eq([group4.id, group5.id])
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client.display_id })
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client2.display_id })
                        expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id, client2.display_id])
                      end

                      context 'when assignment_scope is member_groups' do
                        before do
                          role_hash[:assignment_scope] = 'member_groups'
                          role_hash2[:assignment_scope] = 'member_groups'
                        end

                        it 'updates the agent' do
                          put :update, params: params, format: :json
                          expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                          expect(parsed_response['agent']['observer_of']).to eq([group6.id])
                          expect(parsed_response['agent']['member_of']).to eq([group4.id, group5.id])
                          expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'member_groups', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                          expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'member_groups', 'groups' => [], 'workspace_id' => client.display_id })
                          expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'member_groups', 'groups' => [], 'workspace_id' => client2.display_id })
                          expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id, client2.display_id])
                        end
                      end

                      context 'when assignment_scope is specified_groups' do
                        before do
                          role_hash[:assignment_scope] = 'specified_groups'
                          role_hash2[:assignment_scope] = 'specified_groups'
                        end

                        context 'when groups are passed' do
                          context 'when groups are not empty' do
                            before do
                              role_hash[:groups] = [group4.id, group6.id]
                              role_hash2[:groups] = [group5.id, group6.id]
                            end

                            it 'updates the agent' do
                              put :update, params: params, format: :json
                              expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                              expect(parsed_response['agent']['observer_of']).to eq([group6.id])
                              expect(parsed_response['agent']['member_of']).to eq([group4.id, group5.id])
                              expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'specified_groups', 'groups' => [group4.id, group6.id], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                              expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'specified_groups', 'groups' => [group5.id, group6.id], 'workspace_id' => client.display_id })
                              expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'specified_groups', 'groups' => [group5.id, group6.id], 'workspace_id' => client2.display_id })
                              expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id, client2.display_id])
                            end
                          end
                        end
                      end
                    end
                  end
                end

                context 'when both existing and new groups are passed' do
                  let(:params) do
                    {
                      id: user.id,
                      member_of: [group1.id, group4.id, group5.id],
                      observer_of: [group3.id, group6.id],
                      roles: [role_hash, role_hash2]
                    }
                  end

                  context 'when workspace_ids is passed' do
                    context 'when workspace_ids is passed in role hash' do
                      context 'when global workspace id is passed' do
                        before do
                          role_hash[:workspace_ids] = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
                          role_hash2[:workspace_ids] = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
                          params[:workspace_ids] = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
                        end

                        it 'updates the agent' do
                          put :update, params: params, format: :json
                          expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                          expect(parsed_response['agent']['observer_of']).to eq([group3.id, group6.id])
                          expect(parsed_response['agent']['member_of']).to eq([group1.id, group4.id, group5.id])
                          expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                          expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                          expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID])
                        end

                        context 'when assignment_scope is member_groups' do
                          before do
                            role_hash[:assignment_scope] = 'member_groups'
                            role_hash2[:assignment_scope] = 'member_groups'
                          end

                          it 'updates the agent' do
                            put :update, params: params, format: :json
                            expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                            expect(parsed_response['agent']['observer_of']).to eq([group3.id, group6.id])
                            expect(parsed_response['agent']['member_of']).to eq([group1.id, group4.id, group5.id])
                            expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'member_groups', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                            expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'member_groups', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                            expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID])
                          end
                        end

                        context 'when assignment_scope is specified_groups' do
                          before do
                            role_hash[:assignment_scope] = 'specified_groups'
                            role_hash2[:assignment_scope] = 'specified_groups'
                          end

                          context 'when groups are passed' do
                            context 'when groups are not empty' do
                              before do
                                role_hash[:groups] = [group1.id, group6.id]
                                role_hash2[:groups] = [group3.id, group4.id]
                              end

                              it 'updates the agent' do
                                put :update, params: params, format: :json
                                expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                                expect(parsed_response['agent']['observer_of']).to eq([group3.id, group6.id])
                                expect(parsed_response['agent']['member_of']).to eq([group1.id, group4.id, group5.id])
                                expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'specified_groups', 'groups' => [group1.id, group6.id], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                                expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'specified_groups', 'groups' => [group3.id, group4.id], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                                expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID])
                              end
                            end
                          end
                        end
                      end

                      context 'when client workspace id is passed' do
                        before do
                          role_hash[:workspace_ids] = [client.display_id]
                          role_hash2[:workspace_ids] = [client2.display_id]
                          params[:workspace_ids] = [client.display_id, client2.display_id]
                        end

                        it 'updates the agent' do
                          put :update, params: params, format: :json
                          expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                          expect(parsed_response['agent']['observer_of']).to eq([group3.id, group6.id])
                          expect(parsed_response['agent']['member_of']).to eq([group1.id, group4.id, group5.id])
                          expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client.display_id })
                          expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client2.display_id })
                          expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id, client2.display_id])
                        end

                        context 'when assignment_scope is member_groups' do
                          before do
                            role_hash[:assignment_scope] = 'member_groups'
                            role_hash2[:assignment_scope] = 'member_groups'
                          end

                          it 'updates the agent' do
                            put :update, params: params, format: :json
                            expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                            expect(parsed_response['agent']['observer_of']).to eq([group3.id, group6.id])
                            expect(parsed_response['agent']['member_of']).to eq([group1.id, group4.id, group5.id])
                            expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'member_groups', 'groups' => [], 'workspace_id' => client.display_id })
                            expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'member_groups', 'groups' => [], 'workspace_id' => client2.display_id })
                            expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id, client2.display_id])
                          end
                        end

                        context 'when assignment_scope is specified_groups' do
                          before do
                            role_hash[:assignment_scope] = 'specified_groups'
                            role_hash2[:assignment_scope] = 'specified_groups'
                          end

                          context 'when groups are passed' do
                            context 'when groups are not empty' do
                              before do
                                role_hash[:groups] = [group1.id, group6.id]
                                role_hash2[:groups] = [group3.id, group4.id]
                              end

                              it 'updates the agent' do
                                put :update, params: params, format: :json
                                expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                                expect(parsed_response['agent']['observer_of']).to eq([group3.id, group6.id])
                                expect(parsed_response['agent']['member_of']).to eq([group1.id, group4.id, group5.id])
                                expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'specified_groups', 'groups' => [group1.id, group6.id], 'workspace_id' => client.display_id })
                                expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'specified_groups', 'groups' => [group3.id, group4.id], 'workspace_id' => client2.display_id })
                                expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id, client2.display_id])
                              end
                            end
                          end
                        end
                      end

                      context 'when multiple workspace ids are passed' do
                        before do
                          role_hash[:workspace_ids] = [client.display_id, client2.display_id]
                          role_hash2[:workspace_ids] = [client3.display_id, client4.display_id]
                          params[:workspace_ids] = [client.display_id, client2.display_id, client3.display_id, client4.display_id]
                        end

                        it 'updates the agent' do
                          put :update, params: params, format: :json
                          expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                          expect(parsed_response['agent']['observer_of']).to eq([group3.id, group6.id])
                          expect(parsed_response['agent']['member_of']).to eq([group1.id, group4.id, group5.id])
                          expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client.display_id })
                          expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client2.display_id })
                          expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client3.display_id })
                          expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client4.display_id })
                          expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id, client2.display_id, client3.display_id, client4.display_id])
                        end

                        context 'when assignment_scope is member_groups' do
                          before do
                            role_hash[:assignment_scope] = 'member_groups'
                            role_hash2[:assignment_scope] = 'member_groups'
                          end

                          it 'updates the agent' do
                            put :update, params: params, format: :json
                            expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                            expect(parsed_response['agent']['observer_of']).to eq([group3.id, group6.id])
                            expect(parsed_response['agent']['member_of']).to eq([group1.id, group4.id, group5.id])
                            expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'member_groups', 'groups' => [], 'workspace_id' => client.display_id })
                            expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'member_groups', 'groups' => [], 'workspace_id' => client2.display_id })
                            expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'member_groups', 'groups' => [], 'workspace_id' => client3.display_id })
                            expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'member_groups', 'groups' => [], 'workspace_id' => client4.display_id })
                            expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id, client2.display_id, client3.display_id, client4.display_id])
                          end
                        end

                        context 'when assignment_scope is specified_groups' do
                          before do
                            role_hash[:assignment_scope] = 'specified_groups'
                            role_hash2[:assignment_scope] = 'specified_groups'
                          end

                          context 'when groups are passed' do
                            context 'when groups are not empty' do
                              before do
                                role_hash[:groups] = [group1.id, group6.id]
                                role_hash2[:groups] = [group3.id, group4.id]
                              end

                              it 'updates the agent' do
                                put :update, params: params, format: :json
                                expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                                expect(parsed_response['agent']['observer_of']).to eq([group3.id, group6.id])
                                expect(parsed_response['agent']['member_of']).to eq([group1.id, group4.id, group5.id])
                                expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'specified_groups', 'groups' => [group1.id, group6.id], 'workspace_id' => client.display_id })
                                expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'specified_groups', 'groups' => [group1.id, group6.id], 'workspace_id' => client2.display_id })
                                expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'specified_groups', 'groups' => [group3.id, group4.id], 'workspace_id' => client3.display_id })
                                expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'specified_groups', 'groups' => [group3.id, group4.id], 'workspace_id' => client4.display_id })
                                expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id, client2.display_id, client3.display_id, client4.display_id])
                              end
                            end
                          end
                        end
                      end

                      context 'when both global and client workspace ids are passed' do
                        before do
                          role_hash[:workspace_ids] = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
                          role_hash2[:workspace_ids] = [client.display_id, client2.display_id]
                          params[:workspace_ids] = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id, client2.display_id]
                        end

                        it 'updates the agent' do
                          put :update, params: params, format: :json
                          expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                          expect(parsed_response['agent']['observer_of']).to eq([group3.id, group6.id])
                          expect(parsed_response['agent']['member_of']).to eq([group1.id, group4.id, group5.id])
                          expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                          expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client.display_id })
                          expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], 'workspace_id' => client2.display_id })
                          expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id, client2.display_id])
                        end

                        context 'when assignment_scope is member_groups' do
                          before do
                            role_hash[:assignment_scope] = 'member_groups'
                            role_hash2[:assignment_scope] = 'member_groups'
                          end

                          it 'updates the agent' do
                            put :update, params: params, format: :json
                            expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                            expect(parsed_response['agent']['observer_of']).to eq([group3.id, group6.id])
                            expect(parsed_response['agent']['member_of']).to eq([group1.id, group4.id, group5.id])
                            expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'member_groups', 'groups' => [], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                            expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'member_groups', 'groups' => [], 'workspace_id' => client.display_id })
                            expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'member_groups', 'groups' => [], 'workspace_id' => client2.display_id })
                            expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id, client2.display_id])
                          end
                        end

                        context 'when assignment_scope is specified_groups' do
                          before do
                            role_hash[:assignment_scope] = 'specified_groups'
                            role_hash2[:assignment_scope] = 'specified_groups'
                          end

                          context 'when groups are passed' do
                            context 'when groups are not empty' do
                              before do
                                role_hash[:groups] = [group1.id, group6.id]
                                role_hash2[:groups] = [group3.id, group4.id]
                              end

                              it 'updates the agent' do
                                put :update, params: params, format: :json
                                expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                                expect(parsed_response['agent']['observer_of']).to eq([group3.id, group6.id])
                                expect(parsed_response['agent']['member_of']).to eq([group1.id, group4.id, group5.id])
                                expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'specified_groups', 'groups' => [group1.id, group6.id], 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
                                expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'specified_groups', 'groups' => [group3.id, group4.id], 'workspace_id' => client.display_id })
                                expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'specified_groups', 'groups' => [group3.id, group4.id], 'workspace_id' => client2.display_id })
                                expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client.display_id, client2.display_id])
                              end
                            end
                          end
                        end
                      end
                    end
                  end
                end
              end
            end
          end

          context 'when agent has roles' do
          end
        end
      end
    end
  end

  describe '#create' do
    let(:admin_role) do
      create_role(privilege_list: %w[admin_tasks], role_type: Role::ROLE_TYPES[:admin])
    end

    let(:agent_role) do
      create_role(privilege_list: %w[manage_tickets], role_type: Role::ROLE_TYPES[:data])
    end

    let(:role_hash) do
      {
        role_id: admin_role.id,
        assignment_scope: 'entire_helpdesk'
      }
    end

    let(:params) do
      {
        first_name: Faker::Name.name,
        last_name: Faker::Name.name,
        job_title: Faker::Name.name,
        email: Faker::Internet.email,
        time_zone: 'Chennai',
        workspace_ids: [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID],
        roles: [role_hash]
      }
    end

    context 'for ITSM account' do
      context 'when params are valid' do
        it 'successfully creates an agent' do
          post :create, params: construct_params({}, params)[:params]
          expect(response).to(have_http_status(:created), http_status_hint(response, :created))
          created_agent = @account.technicians.find_by(id: parsed_response['agent']['id'])
          expect(created_agent).to be_present
          expect(parsed_response['agent']['email']).to eq(created_agent.email)
        end
      end

      context 'when invalid params are passed' do
        it 'throws error when invalid workspace id is passed' do
          invalid_ws_id = Faker::Number.number
          params[:workspace_ids] = [invalid_ws_id]
          post :create, params: construct_params({}, params)[:params]
          expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
          expect(parsed_response['errors'][0]['message']).to eq("Workspace [#{invalid_ws_id}] not present")
        end
      end
    end

    context 'for MSP account', account_mode: :msp do
      context 'when params are valid' do
        it 'successfully creates an agent' do
          post :create, params: construct_params({}, params)[:params]
          expect(response).to(have_http_status(:created), http_status_hint(response, :created))
          created_agent = @account.technicians.find_by(id: parsed_response['agent']['id'])
          expect(created_agent).to be_present
          expect(parsed_response['agent']['email']).to eq(created_agent.email)
        end

        it 'successfully creates an agent when workspace_ids is passed in role hash' do
          params[:roles].first[:workspace_id] = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
          post :create, params: construct_params({}, params.except(:workspace_ids))[:params]
          expect(response).to(have_http_status(:created), http_status_hint(response, :created))
          created_agent = @account.technicians.find_by(id: parsed_response['agent']['id'])
          expect(created_agent).to be_present
          expect(parsed_response['agent']['email']).to eq(created_agent.email)
        end

        it 'successfully creates an agent when workspace_ids is not passed' do
          post :create, params: construct_params({}, params.except(:workspace_ids))[:params]
          expect(response).to(have_http_status(:created), http_status_hint(response, :created))
          created_agent = @account.technicians.find_by(id: parsed_response['agent']['id'])
          expect(created_agent).to be_present
          expect(parsed_response['agent']['email']).to eq(created_agent.email)
        end

        it 'successfully creates an agent while passing valid belongs to client ids passed' do
          params = { first_name: Faker::Name.name, last_name: Faker::Name.name, job_title: Faker::Name.name, email: Faker::Internet.email, belongs_to_workspace_ids: [Client::MSP_CLIENT_DISPLAY_ID] }
          post :create, params: construct_params({}, params)[:params]
          expect(response).to(have_http_status(:created), http_status_hint(response, :created))
          created_agent = @account.technicians.find_by(id: parsed_response['agent']['id'])
          expect(created_agent).to be_present
        end

        it 'successfully creates an agent while passing valid email domain of msp client is passed' do
          params = { first_name: Faker::Name.name, last_name: Faker::Name.name, job_title: Faker::Name.name, email: "test#{Faker::Number.number(digits: 4)}@testing.com", belongs_to_workspace_ids: [Client::MSP_CLIENT_DISPLAY_ID] }
          allow_any_instance_of(Workspace).to receive(:email_domains).and_return(['testing.com'])
          post :create, params: construct_params({}, params)[:params]
          expect(response).to(have_http_status(:created), http_status_hint(response, :created))
          created_agent = @account.technicians.find_by(id: parsed_response['agent']['id'])
          expect(created_agent).to be_present
        end

        it 'successfully creates an agent while passing valid email domain when secondary clients having some domains' do
          allow_any_instance_of(Account).to receive(:helpdesk_permissible_domains).and_return([HelpdeskPermissibleDomain.new(domain: 'checking.com')])
          params = { first_name: Faker::Name.name, last_name: Faker::Name.name, email: "random#{Faker::Number.number(digits: 4)}@test.com" }
          post :create, params: construct_params({}, params)[:params]
          expect(response).to(have_http_status(:created), http_status_hint(response, :created))
        end

        it 'successfully creates an agent while passing valid department ids of msp client' do
          dept = Itil::Department.create(name: 'msp', workspace_id: Client::MSP_CLIENT_DISPLAY_ID)
          params = { first_name: Faker::Name.name, last_name: Faker::Name.name, job_title: Faker::Name.name, email: Faker::Internet.email, belongs_to_workspace_ids: [Client::MSP_CLIENT_DISPLAY_ID], department_ids: [dept.id] }
          post :create, params: construct_params({}, params)[:params]
          expect(response).to(have_http_status(:created), http_status_hint(response, :created))
          created_agent = @account.technicians.find_by(id: parsed_response['agent']['id'])
          expect(created_agent).to be_present
        end

        it 'successfully creates an agent while passing valid reporting manager id of msp client' do
          test_agent = add_agent(@account)
          WorkspaceUser.create(account_id: @account.id, workspace_id: Client::MSP_CLIENT_DISPLAY_ID, user_id: test_agent.id)
          params = { first_name: Faker::Name.name, last_name: Faker::Name.name, job_title: Faker::Name.name, email: Faker::Internet.email, belongs_to_workspace_ids: [Client::MSP_CLIENT_DISPLAY_ID], reporting_manager_id: test_agent.id }
          post :create, params: construct_params({}, params)[:params]
          expect(response).to(have_http_status(:created), http_status_hint(response, :created))
          created_agent = @account.technicians.find_by(id: parsed_response['agent']['id'])
          expect(created_agent).to be_present
        end

        it 'successfully creates an agent while passing valid location id of msp client' do
          test_loc = @account.cmdb_locations.create(account_id: @account.id, workspace_id: Client::MSP_CLIENT_DISPLAY_ID, name: Faker::Name.name)
          params = { first_name: Faker::Name.name, last_name: Faker::Name.name, job_title: Faker::Name.name, email: Faker::Internet.email, belongs_to_workspace_ids: [Client::MSP_CLIENT_DISPLAY_ID], location_id: test_loc.id }
          post :create, params: construct_params({}, params)[:params]
          expect(response).to(have_http_status(:created), http_status_hint(response, :created))
          created_agent = @account.technicians.find_by(id: parsed_response['agent']['id'])
          expect(created_agent).to be_present
        end
      end

      context 'when invalid params are passed' do
        it 'throws error when workspace ids is sent as blank' do
          params[:workspace_ids] = []
          post :create, params: construct_params({}, params)[:params]
          expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
          expect(parsed_response['errors'][0]['message']).to eq("Agent not part of the workspace #{Workspace::GLOBAL_WORKSPACE_DISPLAY_ID}")
        end

        it 'throws error when non global workspace id is passed' do
          params[:workspace_ids] = [Workspace::PRIMARY_WORKSPACE_DISPLAY_ID]
          post :create, params: construct_params({}, params)[:params]
          expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
          expect(parsed_response['errors'][0]['message']).to eq('Cannot assign agent role in specific workspaces')
        end

        it 'throws error when non workspace ids is not an array' do
          params[:workspace_ids] = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID.to_s
          post :create, params: construct_params({}, params)[:params]
          expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
          expect(parsed_response['errors'][0]['message']).to eq('workspace_ids should be of type Array')
        end

        it 'throws error when invalid client details passed in params instead of msp client' do
          params = { first_name: Faker::Name.name, last_name: Faker::Name.name, email: Faker::Internet.email, belongs_to_workspace_ids: [9] }
          post :create, params: construct_params({}, params)[:params]
          expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
        end

        it 'throws error when two or more clients passed in params instead of msp client' do
          params = { first_name: Faker::Name.name, last_name: Faker::Name.name, email: Faker::Internet.email, belongs_to_workspace_ids: %w(9 10) }
          post :create, params: construct_params({}, params)[:params]
          expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
        end

        it 'throws error when invalid email domain passed' do
          allow_any_instance_of(Workspace).to receive(:email_domains).and_return(['invalid.domain'])
          params = { first_name: Faker::Name.name, last_name: Faker::Name.name, email: 'testuser@checking.com' }
          post :create, params: construct_params({}, params)[:params]
          expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
        end

        it 'throws error when email domain of another client passed' do
          allow_any_instance_of(Account).to receive(:helpdesk_permissible_domains).and_return([HelpdeskPermissibleDomain.new(domain: 'checking.com')])
          params = { first_name: Faker::Name.name, last_name: Faker::Name.name, email: 'testuser@checking.com' }
          post :create, params: construct_params({}, params)[:params]
          expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
        end

        it 'throws error when more than one department is passed' do
          params = { first_name: Faker::Name.name, last_name: Faker::Name.name, email: Faker::Internet.email, department_ids: [1, 2] }
          post :create, params: construct_params({}, params)[:params]
          expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
        end

        it 'throws error when invalid department is passed instead of msp client department' do
          params = { first_name: Faker::Name.name, last_name: Faker::Name.name, email: Faker::Internet.email, department_ids: [987] }
          post :create, params: construct_params({}, params)[:params]
          expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
        end

        it 'throws error when invalid reporting manager is passed' do
          params = { first_name: Faker::Name.name, last_name: Faker::Name.name, email: Faker::Internet.email, reporting_manager_id: 178 }
          post :create, params: construct_params({}, params)[:params]
          expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
        end

        it 'throws error when invalid location id is passed' do
          params = { first_name: Faker::Name.name, last_name: Faker::Name.name, email: Faker::Internet.email, location_id: 178 }
          post :create, params: construct_params({}, params)[:params]
          expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
        end
      end
    end
  end

  describe '#show' do
    let(:test_role) do
      create_role(privilege_list: %w[admin_tasks], role_type: Role::ROLE_TYPES[:admin])
    end

    context 'for ITSM account', account_mode: :msp do
      context 'for admin role' do
        it 'returns workspace_ids with only global ws id' do
          test_agent = add_agent(@account, { user_roles_attributes: [{ role_id: test_role.id }] })
          get :show, params: construct_params({id: test_agent.id})[:params]
          expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
          expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, Workspace::PRIMARY_WORKSPACE_DISPLAY_ID])
        end
      end
    end

    context 'for MSP account', account_mode: :msp do
      before do
        Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:global]).make_current
      end

      it 'returns workspace_ids with only global ws id' do
        test_agent = add_agent(@account, { user_roles_attributes: [{ role_id: test_role.id }] })
        get :show, params: construct_params({id: test_agent.id})[:params]
        expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
        expect(parsed_response['agent']['workspace_ids']).to eq(Array(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID))
      end
    end
  end

  describe '#get_list_of_elevated_and_blocked_permission' do
    let(:admin_role) do
      create_role(privilege_list: %w[admin_tasks], role_type: Role::ROLE_TYPES[:admin])
    end

    let(:agent_role) do
      create_role(privilege_list: %w[manage_tickets], role_type: Role::ROLE_TYPES[:data])
    end

    context 'for ITSM account' do
      it 'should return the list of elevated and blocked permission' do
        test_agent = add_agent(@account, { user_roles_attributes: [{ role_id: admin_role.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }] })
        expected_keys = %w[role_id assignment_scope scope role_name account_level_elevated account_level_report_elevated]
        get :get_list_of_elevated_and_blocked_permission, params: construct_params({id: test_agent.id})[:params]
        expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
        expect(parsed_response[Workspace::GLOBAL_WORKSPACE_DISPLAY_ID.to_s].first.keys).to be_eql(expected_keys)
      end

      it 'should return the list of elevated and blocked permission for assigned_items scope' do
        test_agent = add_agent(@account, { user_roles_attributes: [{ role_id: agent_role.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, assignment_scope: 'assigned_items' }] })
        expected_keys = %w[role_id assignment_scope scope role_name account_level_elevated account_level_report_elevated]
        get :get_list_of_elevated_and_blocked_permission, params: construct_params({id: test_agent.id})[:params]
        expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
        expect(parsed_response[Workspace::GLOBAL_WORKSPACE_DISPLAY_ID.to_s].first.keys).to be_eql(expected_keys)
      end

      context 'when ba_restrictions_p2 is enabled' do
        it 'should return the list of elevated and blocked permission for assigned_items scope' do
          test_agent = add_agent(@account, { user_roles_attributes: [{ role_id: agent_role.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, assignment_scope: 'assigned_items' }] })
          expected_keys = %w[role_id assignment_scope scope role_name account_level_elevated account_level_report_elevated]
          get :get_list_of_elevated_and_blocked_permission, params: construct_params({id: test_agent.id})[:params]
          expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
          expect(parsed_response[Workspace::GLOBAL_WORKSPACE_DISPLAY_ID.to_s].first.keys).to be_eql(expected_keys)
        end
      end

      context 'when multiple workspaces' do
        before do
          allow_any_instance_of(Account).to receive(:more_than_one_workspace?).and_return(true)
        end

        it 'should return the list of elevated and blocked permission' do
          test_agent = add_agent(@account, { user_roles_attributes: [{ role_id: admin_role.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }] })
          expected_keys = %w[role_id assignment_scope scope role_name account_level_elevated workspace_level_elevated account_level_report_elevated workspace_level_report_elevated account_level_blocked account_level_report_blocked]
          get :get_list_of_elevated_and_blocked_permission, params: construct_params({id: test_agent.id})[:params]
          expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
          expect(parsed_response[Workspace::GLOBAL_WORKSPACE_DISPLAY_ID.to_s].first.keys).to be_eql(expected_keys)
        end
      end
    end

    context 'for ESM account' do

      let(:ws_specific_priveleges_keys) do
        %w(account_level_elevated workspace_level_elevated account_level_report_elevated workspace_level_report_elevated account_level_blocked account_level_report_blocked business_ws_blocked_privileges)
      end

      let(:single_ws_response_keys) do
        %w(role_id assignment_scope scope role_name account_level_elevated account_level_report_elevated)
      end

      def assert_invalid_privileges_exclusion
        response_privileges_list = parsed_response.values.map do |ws_specific_permissions|
          ws_specific_permissions.map { |role_specific| role_specific.values_at(*(ws_specific_priveleges_keys)) }
        end.flatten.uniq
        expect(response_privileges_list & Helpdesk::Roles::ESM_CLOUD_UNACCESSIBLE_PRIVS).to be_empty
      end

      def assert_response_keys
        expect(parsed_response[Workspace::GLOBAL_WORKSPACE_DISPLAY_ID.to_s].first.keys).to be_eql(single_ws_response_keys)
      end

      it 'should return the list of elevated and blocked permission for assigned_items scope' do
        ::Subscription::CloudTypes.set_current_as(:esm)
        test_agent = add_agent(@account, { user_roles_attributes: [{ role_id: agent_role.id, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, assignment_scope: 'assigned_items' }] })
        get :get_list_of_elevated_and_blocked_permission, params: construct_params({id: test_agent.id})[:params]
        expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
        assert_response_keys
        assert_invalid_privileges_exclusion
      end

      it 'returns ESM cloud specific permissions' do
        ::Subscription::CloudTypes.set_current_as(:esm)
        test_agent = add_agent(@account, { user_roles_attributes: [{ role_id: admin_role.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }] })
        get :get_list_of_elevated_and_blocked_permission, params: construct_params({id: test_agent.id})[:params]
        expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
        assert_response_keys
        assert_invalid_privileges_exclusion
      end

      it 'returns workspace level permissions' do
        workspace = create_workspace({})
        ::Subscription::CloudTypes.set_current_as(:esm)
        custom_role = Role.new({ name: Faker::Lorem.name, privilege_list: [:view_contacts] })
        custom_role.save!
        test_agent = add_agent(@account, { user_roles_attributes: [{ role_id: custom_role.id, workspace_id: workspace.display_id, assignment_scope: 'assigned_items' }] })
        get :get_list_of_elevated_and_blocked_permission, params: construct_params({id: test_agent.id})[:params]
        expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
        expect(parsed_response[workspace.display_id.to_s].first.keys).to(
          match_array((single_ws_response_keys + ws_specific_priveleges_keys).uniq)
        )
        expected_role_config = {
          'role_id' => custom_role.id,
          'assignment_scope' => 'assigned_items',
          'role_name' => custom_role.name,
          'account_level_elevated' => ['view_contacts']
        }
        expect(parsed_response[workspace.display_id.to_s]).to(include(a_hash_including(expected_role_config)))
      end
    end

    context 'for MSP account', account_mode: :msp do
      it 'should return the list of elevated and blocked permission' do
        test_agent = add_agent(@account, { user_roles_attributes: [{ role_id: admin_role.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }] })
        expected_keys = %w[role_id assignment_scope scope role_name account_level_elevated account_level_report_elevated]
        get :get_list_of_elevated_and_blocked_permission, params: construct_params({id: test_agent.id})[:params]
        expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
        expect(parsed_response[Workspace::GLOBAL_WORKSPACE_DISPLAY_ID.to_s].first.keys).to be_eql(expected_keys)
      end
    end
  end

  context 'Deprecated Attributes' do
    before_all do
      stub_fake_services
      @account = Account.fetch_by_id(@account.id).make_current
      @global_ws = Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:global])
      @primary_ws = Workspace.primary_workspace
      SeedFu::PopulateSeed.populate(nil, ['001_roles.rb'])
      @new_workspace = create_workspace({})
      @ticket_role = create_role(privilege_list: %w[manage_tickets reply_ticket forward_ticket edit_note edit_conversation merge_or_split_ticket edit_ticket_properties manage_ticket_tasks view_time_entries edit_time_entries csat_response_view delete_ticket notify_oncall_responders])
      @account.enable_block_agent_deprecated_attrs!
    end

    it 'should throw validation exception for deprecated attributes' do
      allow_any_instance_of(ApiAgentsController).to receive(:private_api?).and_return(false)

      allow_any_instance_of(User).to receive(:privilege?).and_return(true)
      allow_any_instance_of(ApiAgentsController).to receive(:allowed_to_access?).and_return(true)
      params = {first_name: Faker::Name.name, last_name: Faker::Name.name, job_title: Faker::Name.name, email: Faker::Internet.email, time_zone: 'Chennai', workspace_ids: [@primary_ws.display_id, @new_workspace.display_id], role_ids: [ Role.find_by(name: 'Account Admin').id ], group_ids: []}
      post :create, params: construct_params({}, params)[:params]
      assert_response 400
      JSON.parse(response.body)['description'].should be_eql('Validation failed')
    end

    it 'should be successful with valid response' do
      allow(Current).to receive(:private_api?).and_return(false)
      allow_any_instance_of(Account).to receive(:features_included?).and_return(true)
      test_agent = add_test_agent(@account, role: Role.find_by(name: 'Account Admin').id)
      get :show, params: construct_params({id: test_agent.id})[:params]
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      resp = JSON.parse(response.body)
      expect(resp['agent']).not_to  include('role_ids', 'ticket_scope', 'problem_scope', 'change_scope', 'release_scope', 'group_ids', 'scopes')
    end

    it 'should not throw validation exception for deprecated attributes via private api' do
      allow_any_instance_of(ApiAgentsController).to receive(:private_api?).and_return(true)

      allow_any_instance_of(User).to receive(:privilege?).and_return(true)
      allow_any_instance_of(ApiAgentsController).to receive(:allowed_to_access?).and_return(true)
      params = {first_name: Faker::Name.name, last_name: Faker::Name.name, job_title: Faker::Name.name, email: Faker::Internet.email, time_zone: 'Chennai', workspace_ids: [@primary_ws.display_id, @new_workspace.display_id], role_ids: [ Role.find_by(name: 'Account Admin').id ], group_ids: []}
      post :create, params: construct_params({}, params)[:params]
      assert_response 201
    end

    it 'should not throw validation exception when deprecated attributes flag disabled and private api' do
      allow_any_instance_of(ApiAgentsController).to receive(:private_api?).and_return(true)
      @account.clear_block_agent_deprecated_attrs!

      allow_any_instance_of(User).to receive(:privilege?).and_return(true)
      allow_any_instance_of(ApiAgentsController).to receive(:allowed_to_access?).and_return(true)
      params = {first_name: Faker::Name.name, last_name: Faker::Name.name, job_title: Faker::Name.name, email: Faker::Internet.email, time_zone: 'Chennai', workspace_ids: [@primary_ws.display_id, @new_workspace.display_id], roles: [{ role_id: fetch_agent_role.id, assignment_scope: 'entire_helpdesk', workspace_id: @new_workspace.display_id }, { role_id: fetch_agent_role.id, assignment_scope: 'entire_helpdesk', workspace_id: @primary_ws.display_id}], group_ids: []}
      post :create, params: construct_params({}, params)[:params]
      assert_response 201
    end
  end

  it 'should not able to convert deactivated agent to requester' do
    agent = add_agent(@account)
    agent.deleted = true
    agent.save(validate: false)
    put :convert_to_requester, params: { id: agent.id }, format: :json
    expect(response.status).to eq(405)
    expect(JSON.parse(response.body)['message']).to eq("PUT method is not allowed. It should be one of these method(s): GET")
  end

  context 'Agent theme preference' do
    it 'should not allow to set invalid agent theme preference' do
      put :set_theme_preference, params: construct_params({ id: @agent.id, theme_preference: 'sample_theme' })[:params]
      assert_response 400
      response_data = JSON.parse(response.body).symbolize_keys
      expect(response_data[:code]).to eql('bad_request')
      expect(response_data[:message]).to eql('Bad Request')
    end

    it 'should not allow to set theme preference for any other agent except logged in agent' do
      agent_role = @account.roles.account_admin_role
      agent = add_agent(@account, {role_ids: [agent_role.id]})
      put :set_theme_preference, params: construct_params({ id: agent.id, theme_preference: AgentConstants::THEME_PREFERENCES.first })[:params]
      assert_response 403
      response_data = JSON.parse(response.body).symbolize_keys
      expect(response_data[:code]).to eql('access_denied')
      expect(response_data[:message]).to eql('You are not authorized to perform this action.')
    end

    it 'should able to set agent theme agent preference as system' do
      put :set_theme_preference, params: construct_params({ id: @agent.id, theme_preference: 'system' })[:params]
      assert_response 204
      expect(@agent.reload.theme_preference).to eql('system')
    end

    it 'should able to set agent theme agent preference as light' do
      put :set_theme_preference, params: construct_params({ id: @agent.id, theme_preference: 'light' })[:params]
      assert_response 204
      expect(@agent.reload.theme_preference).to eql('light')
    end

    it 'should able to set agent theme agent preference as dark' do
      put :set_theme_preference, params: construct_params({ id: @agent.id, theme_preference: 'dark' })[:params]
      assert_response 204
      expect(@agent.reload.theme_preference).to eql('dark')
    end
  end

  context 'Freshworks support agent' do
    before(:each) do
      @account.enable_er_fw_support_mode!
      @fw_agent = add_agent(@account, { agent_type: Agent::FRESHWORKS_AGENT_TYPE })
    end

    after(:each) do
      @account.clear_er_fw_support_mode!
    end

    it 'agent should not able to convert freshworks support agent to requester' do
      put :convert_to_requester, params: { id: @fw_agent.id }, format: :json
      expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      expect(JSON.parse(response.body)['message']).to eql('Freshworks support agents cannot be modified or deactivated.')
    end

    it 'agent should not able to deactivate freshworks support agent' do
      delete :destroy, params: { id: @fw_agent.id }, format: :json
      expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      expect(JSON.parse(response.body)['message']).to eql('Freshworks support agents cannot be modified or deactivated.')
    end

    it 'agent should not able to forget freshworks support agent' do
      delete :forget, params: { id: @fw_agent.id }, format: :json
      expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      expect(JSON.parse(response.body)['message']).to eql('Freshworks support agents cannot be modified or deactivated.')
    end

    it 'agent should not able to update freshworks support agent' do
      put :update, params: { id: @fw_agent.id, first_name: 'test', last_name: 'test' }, format: :json
      expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      expect(JSON.parse(response.body)['message']).to eql('Freshworks support agents cannot be modified or deactivated.')
    end

    it 'agent is allowed to update non-freshworks support agents' do
      first_name = Faker::Name.name
      last_name = Faker::Name.name
      agent = add_agent(@account)
      put :update, params: { id: agent.id, first_name: first_name, last_name: last_name }, format: :json
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      agent.reload
      expect(agent.first_name).to eql(first_name)
      expect(agent.last_name).to eql(last_name)
    end

    it 'should not list Freshworks support agents when the agent type is invalid' do
      get :index, params: controller_params({ type: 'freshworks_agent_invalid' })[:params]
      expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      expect(JSON.parse(response.body)['errors'].first['message']).to eql("It should be one of these values: '#{Agent::AGENT_TYPE_NAMES.join(',')}'")
    end

    it 'should list Freshworks support agents' do
      get :index, params: controller_params({ type: 'freshworks_agent' })[:params]
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      response = parse_response(@response.body)['agents']
      expect(response.any? { |user| user['email'] == @fw_agent.email }).to be true
    end

    it 'should list agents filtered by email ID' do
      get :index, params: controller_params({ email: @fw_agent.email })[:params]
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      response = parse_response(@response.body)['agents']
      expect(response.any? { |user| user['email'] == @fw_agent.email }).to be true
    end
  end

  context 'holiday theme' do
    def set_subscription_state(new_state)
      @account.subscription.state = new_state
      @account.subscription.save(validate: false)
      @account.clear_subscription_from_cache
    end

    it 'agent should not be allowed to toggle holiday theme without holiday theme feature' do
      put :toggle_holiday_theme, params: construct_params({id: @agent.id})[:params]
      expect(response).to(have_http_status(403), http_status_hint(response, 403))
    end

    it 'agent should able to toggle holiday theme only for themselves' do
      old_state = @account.subscription.state
      set_subscription_state('active')
      allow_any_instance_of(Account).to receive(:holiday_theme?).and_return(true)

      # Agent clicking Apply theme or toggle button in profile
      put :toggle_holiday_theme, params: construct_params({id: @agent.id})[:params]
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      JSON.parse(response.body)['theme_enabled'].should be_eql(true)

      # Agent clicking cancel button in Apply theme banner
      put :toggle_holiday_theme, params: construct_params({ id: @agent.id, opt_out_of_theme: true })[:params]
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      JSON.parse(response.body)['theme_enabled'].should be_eql(false)

      # Agent toggling with theme button in profile dropdown
      put :toggle_holiday_theme, params: construct_params({ id: @agent.id })[:params]
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      JSON.parse(response.body)['theme_enabled'].should be_eql(true)
    ensure
      set_subscription_state(old_state)
    end

    it 'agent should not be able to toggle holiday theme for other agents' do
      allow_any_instance_of(Account).to receive(:holiday_theme?).and_return(true)
      put :toggle_holiday_theme, params: construct_params({id: add_test_agent(@account, role: Role.find_by(name: 'Account Admin').id)})[:params]
      expect(response).to(have_http_status(403), http_status_hint(response, 403))
    ensure
    end
  end

  context 'entity per page' do
    before(:each) do
      stub_private_api
    end

    # Add problem during problem filter v2 implementation.
    %w(ticket change release).each do |module_name|
      it 'agent should able to set entity per page only for themselves' do
        put :entity_per_page, params: construct_params({id: @agent.id, per_page_count: 100})[:params]
        expect(response).to(have_http_status(204), http_status_hint(response, 204))
        expect(@agent.reload.agent.preferences[:per_page_count]).to eq(100)
      end

      it 'agent should not be able to set entity per page if per page count is invalid value' do
        put :entity_per_page, params: construct_params({id: @agent.id, per_page_count: 40})[:params]
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        expect(JSON.parse(response.body)['errors']).to match_json_expression([
          bad_request_error_pattern('per_page_count', :not_included, list: '30,50,80,100', code: :invalid_value)
        ])
      end

      it 'agent should not be able to set entity per page if per page count is invalid datatype' do
        put :entity_per_page, params: construct_params({id: @agent.id, per_page_count: '40'})[:params]
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        expect(JSON.parse(response.body)['errors']).to match_json_expression([
          bad_request_error_pattern('per_page_count', :datatype_mismatch, expected_data_type: 'Positive Integer', prepend_msg: :input_received, given_data_type: String)
        ])
      end

      it 'agent should not be able to toggle entity_per_page for other agents' do
        put :entity_per_page, params: construct_params({id: add_test_agent(@account, role: Role.find_by(name: 'Account Admin').id), per_page_count: 100})[:params]
        expect(response).to(have_http_status(403), http_status_hint(response, 403))
      end
    end

    it 'should store the per_page_count as per agent preference' do
      put :entity_per_page, params: construct_params({id: @agent.id, per_page_count: 100})[:params]
      expect(response).to(have_http_status(204), http_status_hint(response, 204))
      expect(@agent.reload.agent.preferences[:per_page_count]).to eq(100)
    end
  end

  # Todo: invite agent V1 code cleanup
  context '#create_bulk_agents_in_workspace - V1' do
    before_all do
      @account = Account.fetch_by_id(@account.id).make_current
      @global_ws = Account.current.workspaces.where({template_type: Workspace::TEMPLATE_TYPE[:global], display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID}).first
      @primary_ws = Workspace.primary_workspace
      @account.reload
      @account.technicians.first.make_current
      SeedFu::PopulateSeed.populate(nil, ['001_roles.rb'])
      @it_agent_role = create_role({ name: Itil::RolesConstants::IT_AGENT_ROLE_NAME, account_id: @account.id})
    end

    before(:each) do
      allow_any_instance_of(Account).to receive(:invite_agents_v2?).and_return(false)
    end

    it 'should invite multiple agents and add them to a workspace ' do
      allow_any_instance_of(ApiAgentsController).to receive(:allowed_to_access?).and_return(true)
      allow_any_instance_of(User).to receive(:privilege?).and_return(true)
      allow_any_instance_of(ApiAgentsController).to receive(:map_workspace_groups_and_roles_helper).and_return(true)
      stub_private_api
      post :create_bulk_agents_in_workspace, params: construct_params({ invited_emails:[Faker::Internet.email, Faker::Internet.email], workspace_id: @primary_ws.display_id, api_agent: { workspace_id: @primary_ws.display_id, roles: [{role_id: @it_agent_role.id, assignment_scope: 'entire_helpdesk'} ]}})[:params]
      assert_response 200
      assert_equal JSON.parse(response.body)['success_agents'].count, 2
    ensure
      stub_public_api
    end

    it 'fails to invite multiple agents and add them to a workspace' do
      allow_any_instance_of(ApiAgentsController).to receive(:allowed_to_access?).and_return(true)
      allow_any_instance_of(User).to receive(:privilege?).and_return(true)
      allow_any_instance_of(ApiAgentsController).to receive(:map_workspace_groups_and_roles_helper).and_return(false)
      with_private_api_stub do
        agent_info = {
          workspace_id: @primary_ws.display_id,
          roles: [{ role_id: @it_agent_role.id, assignment_scope: 'entire_helpdesk' }]
        }
        params = construct_params({
          invited_emails: [Faker::Internet.email, Faker::Internet.email],
          workspace_id: @primary_ws.display_id,
          api_agent: agent_info
        })[:params]
        post :create_bulk_agents_in_workspace, params: params
        assert_response(400)
      end
    end

    it 'should not invite multiple agents after exceeded agents limit' do
      allow_any_instance_of(Account).to receive(:can_add_agents?).and_return(false)
      post :create_bulk_agents_in_workspace, params: construct_params({ invited_emails:[Faker::Internet.email, Faker::Internet.email], workspace_id: @primary_ws.display_id, api_agent: { workspace_id: @primary_ws.display_id, roles: [{role_id: @it_agent_role.id, assignment_scope: 'entire_helpdesk'} ]}})[:params]
      expect(response.body).to match('You have exceeded your agents limit')
    end

    it 'should update failed_agents for unsuccessful signups' do
      user_email = Faker::Internet.email
      user_email1 = Faker::Internet.email
      allow_any_instance_of(ApiAgentsController).to receive(:allowed_to_access?).and_return(true)
      allow_any_instance_of(User).to receive(:privilege?).and_return(true)
      allow_any_instance_of(ApiAgentsController).to receive(:map_workspace_groups_and_roles_helper).and_return(true)
      user_create_instance1 = instance_double(ServiceObjects::User::UserCreate)
      allow(ServiceObjects::User::UserCreate).to receive(:new)
                               .with(hash_including(user_params: { email: user_email, helpdesk_agent: true } ))
                               .and_return(user_create_instance1)
      allow(user_create_instance1).to receive(:call).and_raise(StandardError, 'Error message')
      user_create_instance2 = instance_double(ServiceObjects::User::UserCreate)
      allow(ServiceObjects::User::UserCreate).to receive(:new)
                                                   .with(hash_including(user_params: { email: user_email1, helpdesk_agent: true } ))
                                                   .and_return(user_create_instance2)
      allow(user_create_instance2).to receive(:call).and_return(nil)
      expect(Rails.logger).to receive(:error).with(/Error creating agent: #{user_email} Error message/).once
      post :create_bulk_agents_in_workspace, params: construct_params({ invited_emails:[user_email, user_email1], workspace_id: @primary_ws.display_id, api_agent: { workspace_id: @primary_ws.display_id, roles: [{role_id: @it_agent_role.id, assignment_scope: 'entire_helpdesk'} ]}})[:params]
      assert_equal JSON.parse(response.body)['failed_agents'].count, 2
    end

    it 'should not allow to invite agent unless role is IT Ops Agent' do
      agent_role = create_role({ name: Faker::Name.name})
      post :create_bulk_agents_in_workspace, params: construct_params({ invited_emails:[Faker::Internet.email, Faker::Internet.email], workspace_id: @primary_ws.display_id, api_agent: { workspace_id: @primary_ws.display_id, roles: [{role_id: agent_role.id, assignment_scope: 'entire_helpdesk'} ]}})[:params]
      expect(response).to(have_http_status(403), http_status_hint(response, 403))
    ensure
      agent_role&.destroy
    end

    describe '#save_onboarding_progress' do
      before(:each) do
        Config.destroy_nuo_progress!
        Config.clear_cache_for(:nuo_progress)
      end

      context 'when #can_save_progress? returns true' do
        it 'should save onboarding progress' do
          allow(controller).to receive(:can_save_progress?).and_return(true)
          allow_any_instance_of(ApiAgentsController).to receive(:allowed_to_access?).and_return(true)
          allow_any_instance_of(User).to receive(:privilege?).and_return(true)
          allow_any_instance_of(ApiAgentsController).to receive(:map_workspace_groups_and_roles_helper).and_return(true)
          stub_private_api
          post :create_bulk_agents_in_workspace, params: construct_params({ invited_emails:[Faker::Internet.email], workspace_id: @primary_ws.display_id, api_agent: { workspace_id: @primary_ws.display_id, roles: [{role_id: @it_agent_role.id, assignment_scope: 'entire_helpdesk'} ]}})[:params]
          assert_response 200
          expect(Config.nuo_progress[:config]['onboarding']['invite_agents']).to be_truthy
        ensure
          stub_public_api
        end
      end

      context 'when #can_save_progress? returns false' do
        it 'should not save onboarding progress' do
          allow(controller).to receive(:can_save_progress?).and_return(false)
          allow_any_instance_of(ApiAgentsController).to receive(:allowed_to_access?).and_return(true)
          allow_any_instance_of(User).to receive(:privilege?).and_return(true)
          allow_any_instance_of(ApiAgentsController).to receive(:map_workspace_groups_and_roles_helper).and_return(true)
          stub_private_api
          post :create_bulk_agents_in_workspace, params: construct_params({ invited_emails:[Faker::Internet.email], workspace_id: @primary_ws.display_id, api_agent: { workspace_id: @primary_ws.display_id, roles: [{role_id: @it_agent_role.id, assignment_scope: 'entire_helpdesk'} ]}})[:params]
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
          expect(Config.nuo_progress).to be_nil
        ensure
          stub_public_api
        end
      end
    end
  end

  context 'Agent creation via service object' do
    it 'agent creation fails via service object' do
      params = { first_name: Faker::Name.name, last_name: Faker::Name.name, job_title: Faker::Name.name, email: Faker::Internet.email }
      allow_any_instance_of(Agent).to receive(:save!).and_raise(StandardError)
      post :create, params: construct_params({}, params)[:params]
      assert_response(500)
    end

    it 'agent creation fails via user service object when agent object is not persisted' do
      params = { first_name: Faker::Name.name, last_name: Faker::Name.name, job_title: Faker::Name.name, email: Faker::Internet.email }
      allow_any_instance_of(Agent).to receive(:save!).and_return(false)
      post :create, params: construct_params({}, params)[:params]
      assert_response(500)
    end

    it 'agent creation fails via user service object' do
      params = { first_name: Faker::Name.name, last_name: Faker::Name.name, job_title: Faker::Name.name, email: Faker::Internet.email }
      post :create, params: construct_params({}, params)[:params]
      assert_response(201)
    end

    it 'agent creation fails via user service object when user creation fails' do
      params = { first_name: Faker::Name.name, last_name: Faker::Name.name, job_title: Faker::Name.name, email: Faker::Internet.email }
      allow_any_instance_of(User).to receive(:save).and_return(false)
      allow_any_instance_of(ServiceObjects::User::UserCreate).to receive(:check_user_errors).and_return(true)
      post :create, params: construct_params({}, params)[:params]
      assert_response(500)
    end

    it 'agent creation fails via user service object when agent has errors' do
      params = { first_name: Faker::Name.name, last_name: Faker::Name.name, job_title: Faker::Name.name, email: Faker::Internet.email }
      allow_any_instance_of(User).to receive(:save).and_return(false)
      allow_any_instance_of(ServiceObjects::User::UserCreate).to receive(:check_agent_errors).and_return(true)
      post :create, params: construct_params({}, params)[:params]
      assert_response(500)
    end

    it 'agent creation fails via user service object when user has errors' do
      params = { first_name: Faker::Name.name, last_name: Faker::Name.name, job_title: Faker::Name.name, email: Faker::Internet.email }
      allow_any_instance_of(ServiceObjects::User::UserCreate).to receive(:check_user_errors).and_return(true)
      post :create, params: construct_params({}, params)[:params]
      assert_response(500)
    end
  end

  context 'API validation for IM' do
    it 'should render 403 for forbidden actions in IM' do
      current_instance = Account.current.current_instance || FactoryBot.create(:cloned_instance, { name: 'Prod', status: 'completed' })
      agent = add_test_agent(@account, name: Faker::Name.name, email: Faker::Internet.email)
      allow_any_instance_of(Account).to receive(:current_instance).and_return(current_instance)
      allow(current_instance).to receive(:cloned?).and_return(true)
      delete(:destroy, params: construct_params({ id: agent.id })[:params])
      expect(response.status).to eq(403)
    end

    it 'should perform action in prod account' do
      agent = add_test_agent(@account, name: Faker::Name.name, email: Faker::Internet.email)
      delete(:destroy, params: construct_params({ id: agent.id })[:params])
      expect(response.status).to eq(200)
    end
  end

  context 'Enable and disable the agent API key' do

    before(:each) do
      @agent.api_key_enabled = true
      @agent.save(validate: false)
    end

    after(:each) do
      @agent.api_key_enabled = false
      @agent.save(validate: false)
    end

    it 'create an agent with an api key enabled status' do
      user_email = Faker::Internet.email
      params = { first_name: Faker::Name.name, last_name: Faker::Name.name, job_title: Faker::Name.name, email: user_email, api_key_enabled: true }
      post :create, params: construct_params({}, params)[:params]
      assert_response(201)
      user = Account.current.users.find_by(email: user_email)
      expect(user.api_key_enabled?).to be_truthy
      expect(JSON.parse(response.body)['agent']['api_key_enabled']).to eq(true)
    end

    it 'suppress agent and admin api key enablement notification on sandbox creation' do
      allow_any_instance_of(Account).to receive(:im_sandbox?).and_return(true)
      allow_any_instance_of(Account).to receive(:cloned_instance).and_return(FactoryBot.build(:cloned_instance))
      expect_any_instance_of(User).not_to receive(:get_api_enablement_notif_type)
      user_email = Faker::Internet.email
      params = { first_name: Faker::Name.name, last_name: Faker::Name.name, job_title: Faker::Name.name, email: user_email, api_key_enabled: true }
      post :create, params: construct_params({}, params)[:params]
      assert_response(201)
      user = Account.current.users.find_by(email: user_email)
      expect(user.api_key_enabled?).to be_truthy
      expect(JSON.parse(response.body)['agent']['api_key_enabled']).to eq(true)
    end

    it 'create an agent with an api key enabled status and skip admin api key enablement alert' do
      key = Redis::RedisKeys.key(:skip_admin_api_key_enablement_alert, @account.id)
      BaseRedis.set_key(key, true)
      user_email = Faker::Internet.email
      params = { first_name: Faker::Name.name, last_name: Faker::Name.name, job_title: Faker::Name.name, email: user_email, api_key_enabled: true }
      post :create, params: construct_params({}, params)[:params]
      assert_response(201)
      user = Account.current.users.find_by(email: user_email)
      expect(user.api_key_enabled?).to be_truthy
      expect(JSON.parse(response.body)['agent']['api_key_enabled']).to eq(true)
    ensure
      BaseRedis.remove_key(key)
    end

    it 'create an agent and verify API key status disabled by default' do
      user_email = Faker::Internet.email
      params = { first_name: Faker::Name.name, last_name: Faker::Name.name, job_title: Faker::Name.name, email: user_email }
      post :create, params: construct_params({}, params)[:params]
      assert_response(201)
      user = Account.current.users.find_by(email: user_email)
      expect(user.api_key_enabled?).to be_falsey
      expect(JSON.parse(response.body)['agent']['api_key_enabled']).to eq(false)
    end

    it 'show an agent and verify API key status disabled by default' do
      test_agent = add_test_agent(@account, { api_key_enabled: false })
      get :show, params: construct_params({id: test_agent.id})[:params]
      assert_response(200)
      test_agent.reload
      expect(test_agent.api_key_enabled?).to be_falsey
      expect(JSON.parse(response.body)['agent']['api_key_enabled']).to eq(false)
    end

    it 'Deleted workspace ids should not come in response' do
      test_workspace = create_workspace(primary: false, name: 'Sales')
      ws_info = {
        workspace_info: [
          { workspace_id: test_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: Role.first.id  }] }
        ]
      }
      test_agent = add_test_esm_agent(@account, ws_info)
      test_workspace.state = 2
      test_workspace.save
      get :show, params: construct_params({id: test_agent.id})[:params]
      json_response = JSON.parse(response.body)
      assert_response(200)
      expect(json_response['agent']['workspace_ids']).not_to include(test_workspace.display_id)
      expect(json_response['agent']['roles'].none? { |obj| obj[:workspace_id] == test_workspace.display_id }).to be true
      expect(json_response['agent']['workspace_info'].none? { |obj| obj[:workspace_id] == test_workspace.display_id }).to be true
    end

    it 'should able to update agent API key enabled status' do
      test_agent = add_test_agent(@account, { api_key_enabled: false })
      expect(test_agent.api_key_enabled?).to be_falsey
      put :update, params: { id: test_agent.id, api_key_enabled: true }, format: :json
      assert_response(200)
      test_agent.reload
      expect(test_agent.api_key_enabled?).to be_truthy
      expect(JSON.parse(response.body)['agent']['api_key_enabled']).to eq(true)
    end

    it 'should able to update agent other field' do
      test_agent = add_test_agent(@account)
      put :update, params: { id: test_agent.id, vip_user: true }, format: :json
      assert_response(200)
      test_agent.reload
      expect(test_agent.vip_user?).to be_truthy
      expect(JSON.parse(response.body)['agent']['vip_user']).to eq(true)
    end

    it 'should not able to update deactivated agent API key enabled status' do
      test_agent = add_test_agent(@account)
      test_agent.deleted = true
      test_agent.save(validate: false)
      put :update, params: { id: test_agent.id, api_key_enabled: true }, format: :json
      assert_response(400)
      expect(JSON.parse(response.body)['message']).to eq('API key cannot be enabled for a deactivated agent')
    end

    it 'sets agent API key enabled status to disabled upon agent deactivation' do
      test_agent = add_test_agent(@account)
      test_agent.api_key_enabled = true
      test_agent.save(validate: false)
      delete :destroy, params: { id: test_agent.id }, format: :json
      assert_response(200)
      expect(test_agent.reload.api_key_enabled?).to be_falsey
    end

    it 'negative case: should not disable api_key_enabled when converting agent to requester if not an agent' do
      allow_any_instance_of(User).to receive(:customer?).and_return(false)
      user = add_agent(@account)
      user.api_key_enabled = true
      user.helpdesk_agent = false
      user.save(validate: false)
      put :convert_to_requester, params: { id: user.id }, format: :json
      expect(response.status).to eq(200)
      expect(user.reload.api_key_enabled?).to be_truthy
    end
  end

  context '#create_bulk_agents_in_workspace' do
    before_all do
      @account = Account.fetch_by_id(@account.id).make_current
      @primary_ws = Workspace.primary_workspace
      @account.reload
      @account.technicians.first.make_current
      SeedFu::PopulateSeed.populate(nil, ['001_roles.rb'])
      @it_agent_role = create_role({ name: Itil::RolesConstants::IT_AGENT_ROLE_NAME, account_id: @account.id})
      @it_supervisor_role_id = create_role({ name: Itil::RolesConstants::IT_SUPERVISOR_ROLE_NAME, account_id: @account.id})&.id
    end

    before(:each) do
      BaseRedis.set_key(Redis::RedisKeys::ENABLE_INVITE_AGENTS_V2, true)
      allow_any_instance_of(Account).to receive(:invite_agents_v2?).and_return(true)
    end

    it 'should invite multiple agents and add them to a workspace' do
      allow_any_instance_of(ApiAgentsController).to receive(:allowed_to_access?).and_return(true)
      allow_any_instance_of(User).to receive(:privilege?).and_return(true)
      allow_any_instance_of(ApiAgentsController).to receive(:map_workspace_groups_and_roles_helper).and_return(true)
      stub_private_api
      post :create_bulk_agents_in_workspace, params: construct_params({ invited_agents: [ { email: Faker::Internet.email, roles: [{ role_id: @it_supervisor_role_id, assignment_scope: 'entire_helpdesk'}]}, { email: Faker::Internet.email, roles: [{ role_id: @it_agent_role.id, assignment_scope: 'entire_helpdesk'}]}], workspace_id: @primary_ws.display_id})[:params]
      assert_response 200
      assert_equal JSON.parse(response.body)['success_agents'].count, 2
    ensure
      stub_public_api
    end

    it 'should invite agent with multiple Agent roles' do
      user_email = Faker::Internet.email
      allow_any_instance_of(ApiAgentsController).to receive(:allowed_to_access?).and_return(true)
      allow_any_instance_of(User).to receive(:privilege?).and_return(true)
      stub_private_api
      post :create_bulk_agents_in_workspace, params: construct_params({ invited_agents: [ { email: user_email, roles: [{ role_id: @it_supervisor_role_id, assignment_scope: 'entire_helpdesk'}, { role_id: @it_agent_role.id, assignment_scope: 'entire_helpdesk'}]}], workspace_id: @primary_ws.display_id})[:params]
      assert_response 200
      assert_equal JSON.parse(response.body)['success_agents'].count, 1
      expect(User.find_by(email: user_email).roles.ids).to match_array([@it_agent_role.id, @it_supervisor_role_id])
    ensure
      stub_public_api
    end

    context '#validate_agent_addition_limit' do
      it 'returns a 400 status for blank invited_agents params' do
        post :create_bulk_agents_in_workspace, params: construct_params({ invited_agents: [], workspace_id: @primary_ws.display_id })[:params]
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      end

      it 'should not invite multiple agents after exceeded agents limit' do
        allow_any_instance_of(Account).to receive(:can_add_agents?).and_return(false)
        post :create_bulk_agents_in_workspace, params: construct_params({ invited_agents: [ { email: Faker::Internet.email, roles: [{ role_id: @it_supervisor_role_id, assignment_scope: 'entire_helpdesk'}]}, { email: Faker::Internet.email, roles: [{ role_id: @it_agent_role.id, assignment_scope: 'entire_helpdesk'}]}], workspace_id: @primary_ws.display_id})[:params]
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        expect(response.body).to match('You have exceeded your agents limit')
      end

      it 'should prevent inviting agents exceeding the workspace user addition limit' do
        allow_any_instance_of(Account).to receive(:can_add_agents?).and_return(true)
        invited_agents = []
        6.times do
          invited_agents << { email: Faker::Internet.email, roles: [{ role_id: @it_supervisor_role_id, assignment_scope: 'entire_helpdesk'}] }
        end
        post :create_bulk_agents_in_workspace, params: construct_params({ invited_agents: invited_agents, workspace_id: @primary_ws.display_id})[:params]
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        expect(response.body).to include(I18n.t('js_translations.workspace.validation.user_max_limit',  max_users: Workspace::WORKSPACE_USER_ADDITION_LIMIT ))
      end
    end

    context '#validate_agent_role' do
      it 'should prevent inviting an agent with an Admin role' do
        admin_role_id = Role.find_by(name: Itil::RolesConstants::ACCOUNT_ADMIN)&.id
        post :create_bulk_agents_in_workspace, params: construct_params({ invited_agents: [ { email: Faker::Internet.email, roles: [{ role_id: admin_role_id, assignment_scope: 'entire_helpdesk'}, { role_id: @it_agent_role.id, assignment_scope: 'entire_helpdesk'}]}], workspace_id: @primary_ws.display_id})[:params]
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      end

      it 'should not invite agents with missing role_id' do
        post :create_bulk_agents_in_workspace, params: construct_params({ invited_agents: [ { email: Faker::Internet.email, roles: []}], workspace_id: @primary_ws.display_id})[:params]
        expect(response.body).to match(I18n.t('agent_import.errors.roles.empty'))
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      end

      context 'when Freddy Copilot addon is not enabled' do
        it 'returns true' do
          allow_any_instance_of(ApiAgentsController).to receive(:allowed_to_access?).and_return(true)
          allow_any_instance_of(User).to receive(:privilege?).and_return(true)
          allow_any_instance_of(Account).to receive(:freddy_copilot_addon?).and_return(false)
          stub_private_api
          post :create_bulk_agents_in_workspace, params: construct_params({ invited_agents: [ { email: Faker::Internet.email, roles: [{ role_id: @it_supervisor_role_id, assignment_scope: 'entire_helpdesk'}]}], workspace_id: @primary_ws.display_id})[:params]
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        ensure
          stub_public_api
        end
      end

      context 'when Freddy Copilot addon is enabled' do
        before do
          allow_any_instance_of(Account).to receive(:freddy_copilot_addon?).and_return(true)
          @freddy_role = create_role(role_type: Role::ROLE_TYPES[:data], name: 'Freddy Copilot', privilege_list: Itil::RolesConstants::FREDDY_AI_PRIVILEGES.map(&:to_s))
          @freddy_role.instance_variable_set(:@central_changes, nil)
          @freddy_role.update(default: true)
        end

        it 'should invite if the count is within available limit' do
          allow_any_instance_of(Account).to receive(:available_co_pilot_count).and_return(2)
          post :create_bulk_agents_in_workspace, params: construct_params({ invited_agents: [ { email: Faker::Internet.email, roles: [{ role_id: @freddy_role.id, assignment_scope: 'entire_helpdesk'}]}, {email: Faker::Internet.email, roles: [{ role_id: @it_supervisor_role_id, assignment_scope: 'entire_helpdesk'}]}], workspace_id: @primary_ws.display_id})[:params]
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        end

        it 'should invite an agent if copilot_ids_count is zero' do
          allow_any_instance_of(Account).to receive(:available_co_pilot_count).and_return(2)
          post :create_bulk_agents_in_workspace, params: construct_params({ invited_agents: [ { email: Faker::Internet.email, roles: [{ role_id: @it_supervisor_role_id, assignment_scope: 'entire_helpdesk'}]}], workspace_id: @primary_ws.display_id})[:params]
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        end

        it 'should not invite if the count exceeds available limit' do
          allow_any_instance_of(Account).to receive(:available_co_pilot_count).and_return(0)
          post :create_bulk_agents_in_workspace, params: construct_params({ invited_agents: [ { email: Faker::Internet.email, roles: [{ role_id: @freddy_role.id, assignment_scope: 'entire_helpdesk'}]}], workspace_id: @primary_ws.display_id})[:params]
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
          expect(response.body).to include(I18n.t('js_translations.user_onboarding.copilot_limit_reached'))
        end
      end
    end

    context '#validate_agent_role when account is in MSP mode', account_mode: :msp do
      let(:admin_role) { Role.find_by(name: Itil::RolesConstants::ACCOUNT_ADMIN) }
      let(:agent_role) { Role.find_by(name: Itil::RolesConstants::IT_AGENT_ROLE_NAME) }

      before do
        stub_private_api
      end

      it 'should allow inviting an agent with an admin or agent role' do
        post :create_bulk_agents_in_workspace, params: construct_params({ invited_agents: [ { email: Faker::Internet.email, roles: [{ role_id: admin_role.id, assignment_scope: 'entire_helpdesk'}, { role_id: agent_role.id, assignment_scope: 'entire_helpdesk'}]}], workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })[:params]
        expect(response).to(have_http_status(:success), http_status_hint(response, :success))
      end

      it 'should not allow inviting an agent when client is not global' do
        post :create_bulk_agents_in_workspace, params: construct_params({ invited_agents: [ { email: Faker::Internet.email, roles: [{ role_id: admin_role.id, assignment_scope: 'entire_helpdesk'}, { role_id: agent_role.id, assignment_scope: 'entire_helpdesk'}]}], workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID })[:params]
        expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
      end

      it 'should not invite agents with missing role_id' do
        post :create_bulk_agents_in_workspace, params: construct_params({ invited_agents: [ { email: Faker::Internet.email, roles: []}], workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })[:params]
        expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
      end
    end

    it 'should return if role addition fails' do
      allow_any_instance_of(ApiAgentsController).to receive(:map_workspace_groups_and_roles_helper).and_return(false)
      allow_any_instance_of(ApiAgentsController).to receive(:allowed_to_access?).and_return(true)
      allow_any_instance_of(User).to receive(:privilege?).and_return(true)
      stub_private_api
      with_private_api_stub do
        user_email = Faker::Internet.email
        agents_info = [{ email: user_email, roles: [{ role_id: @it_agent_role.id, assignment_scope: 'entire_helpdesk' }]}]
        params = construct_params({ invited_agents: agents_info, workspace_id: @primary_ws.display_id })
        post :create_bulk_agents_in_workspace, params: params[:params]
        assert_response 400
      end
    end

    it 'should skip agent creation for existing agents' do
      existing_email = add_agent(@account).email
      allow_any_instance_of(ApiAgentsController).to receive(:allowed_to_access?).and_return(true)
      allow_any_instance_of(User).to receive(:privilege?).and_return(true)
      allow_any_instance_of(ApiAgentsController).to receive(:map_workspace_groups_and_roles_helper).and_return(true)
      stub_private_api
      post :create_bulk_agents_in_workspace, params: construct_params({ invited_agents: [ { email: existing_email, roles: [{ role_id: @it_supervisor_role_id, assignment_scope: 'entire_helpdesk'}]}, { email: Faker::Internet.email, roles: [{ role_id: @it_agent_role.id, assignment_scope: 'entire_helpdesk'}]}], workspace_id: @primary_ws.display_id})[:params]
      assert_response 200
      assert_equal JSON.parse(response.body)['success_agents'].count, 1
      expect(JSON.parse(response.body)['existing_agents']).to match_array([existing_email])
    ensure
      stub_public_api
    end

    it 'should update agent with blank department names and location name with alias flag is enabled' do
      stub_public_api

      allow_any_instance_of(Workspace).to receive(:current).and_return(@primary_ws)
      admin_role = create_role(role_type: Role::ROLE_TYPES[:admin], name: Faker::Name.name, privilege_list: %w[manage_department view_department manage_account])
      user = add_agent(@account, {role_ids: [admin_role.id]})
      user.workspace_privileges.create(workspace_id: @primary_ws.display_id)
      stub_public_api
      allow_any_instance_of(Account).to(receive(:freshid_org_v2_enabled?).and_return(true))
      allow_any_instance_of(Account).to(receive(:login_with_alias?).and_return(true))
      allow_any_instance_of(User).to(receive(:update_freshid_user).and_return(true))
      put :update, params: {id: user.id, location_name: '', department_names: []}, format: :json
      assert_response 200
    ensure
      stub_private_api
    end

    describe '#save_onboarding_progress' do
      before(:each) do
        Config.destroy_nuo_progress!
        Config.clear_cache_for(:nuo_progress)
      end
      context 'when #can_save_progress? returns true' do
        it 'should save onboarding progress' do
          allow(controller).to receive(:can_save_progress?).and_return(true)
          allow_any_instance_of(ApiAgentsController).to receive(:allowed_to_access?).and_return(true)
          allow_any_instance_of(User).to receive(:privilege?).and_return(true)
          allow_any_instance_of(ApiAgentsController).to receive(:map_workspace_groups_and_roles_helper).and_return(true)
          stub_private_api
          post :create_bulk_agents_in_workspace, params: construct_params({ invited_agents: [ { email: Faker::Internet.email, roles: [{ role_id: @it_agent_role.id, assignment_scope: 'entire_helpdesk'}]}], workspace_id: @primary_ws.display_id})[:params]
          assert_response 200
          expect(Config.nuo_progress[:config]['onboarding']['invite_agents']).to be_truthy
        ensure
          stub_public_api
        end
      end
      context 'when #can_save_progress? returns false' do
        it 'should not save onboarding progress' do
          allow(controller).to receive(:can_save_progress?).and_return(false)
          allow_any_instance_of(ApiAgentsController).to receive(:allowed_to_access?).and_return(true)
          allow_any_instance_of(User).to receive(:privilege?).and_return(true)
          allow_any_instance_of(ApiAgentsController).to receive(:map_workspace_groups_and_roles_helper).and_return(true)
          stub_private_api
          post :create_bulk_agents_in_workspace, params: construct_params({ invited_agents: [ { email: Faker::Internet.email, roles: [{ role_id: @it_agent_role.id, assignment_scope: 'entire_helpdesk'}]}], workspace_id: @primary_ws.display_id})[:params]
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
          expect(Config.nuo_progress).to be_nil
        ensure
          stub_public_api
        end
      end
    end
  end

  context 'index' do
    before_all do
      stub_fake_services
      @account.make_current
      @primary_ws = Workspace.primary_workspace
      Workspace.global_workspace.make_current
      @location_id1 = create_location.id
      @location_id2 = create_location.id
      @agent1 = add_test_agent(@account, {location_id: @location_id1}).agent
      @agent2 = add_test_agent(@account, {location_id: @location_id2}).agent
    end

    describe 'index method' do

      context 'when using public API' do
        before do
          allow(controller).to receive(:private_api?).and_return(false)
        end

        it 'should render blueprint with api_v2 view without meta information' do
          get :index, params: controller_params[:params]
          expect(response).to(have_http_status(:success), http_status_hint(response, :success))
          expect(JSON.parse(response.body)['meta']).to be nil
        end
      end

      context 'when using private API' do
        before do
          allow(controller).to receive(:private_api?).and_return(true)
          allow_any_instance_of(Account).to receive(:route_iq_enabled?).and_return(true)
        end

        it 'should list agent for workspace level access' do
          global_ws = @account.global_workspace_from_cache
          test_role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: %w(view_admin view_agents manage_agents), role_type: Role::ROLE_TYPES[:admin])
          agent = add_test_agent(@account, { role: test_role.id })
          global_ws_priv = agent.workspace_privileges.find_by(workspace_id: global_ws.display_id)
          global_ws_priv.destroy
          agent.reload
          login_as(agent)
          get :index, params: controller_params[:params].merge(workspace_id: @primary_ws.display_id)
          expect(response).to(have_http_status(:success), http_status_hint(response, :success))
        end

        it 'should not list agent for unaccessed workspace with workspace level access' do
          global_ws = @account.global_workspace_from_cache
          test_role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: %w(view_admin view_agents manage_agents), role_type: Role::ROLE_TYPES[:admin])
          agent = add_test_agent(@account, { role: test_role.id })
          global_ws_priv = agent.workspace_privileges.find_by(workspace_id: global_ws.display_id)
          global_ws_priv.destroy
          agent.reload
          login_as(agent)
          get :index, params: controller_params[:params].merge(workspace_id: global_ws.display_id)
          expect(response).to(have_http_status(:forbidden), http_status_hint(response, :forbidden))
        end

        it 'should render blueprint with private_api view and meta information' do
          get :index, params: controller_params[:params]
          expect(response).to(have_http_status(:success), http_status_hint(response, :success))
          expect(JSON.parse(response.body)['meta']['total_count']).to eq(@account.all_agents.size)
        end

        it 'should not render meta information when route_iq disabled' do
          allow_any_instance_of(Account).to receive(:route_iq_enabled?).and_return(false)
          get :index, params: controller_params[:params]
          expect(response).to(have_http_status(:success), http_status_hint(response, :success))
          expect(JSON.parse(response.body)['meta']).to be nil
        end

        it 'should call load_objects_with_search when ES params are present and meta is not present when route_iq is disabled' do
          allow_any_instance_of(Account).to receive(:route_iq_enabled?).and_return(false)
          query = "location_id: #{@location_id1}"
          agent_list = [@agent1]
          stubbed_search_results = Search::Utils.wrap_paginate(agent_list, 1, 2, 1)
          allow_any_instance_of(Search::V2::QueryHandler).to(receive(:query_results).and_return(stubbed_search_results))
          allow_any_instance_of(Search::V2::QueryHandler).to(receive(:total_entries).and_return(agent_list.size))
          get :index, params: controller_params[:params].merge(query: query)
          expect(response).to(have_http_status(:success), http_status_hint(response, :success))
          expect(JSON.parse(response.body)['meta']).to be nil
        end

        it 'should call load_objects_with_search when ES params are present and meta is present when route_iq is enabled' do
          query = "location_id: #{@location_id1}"
          agent_list = [@agent1]
          stubbed_search_results = Search::Utils.wrap_paginate(agent_list, 1, 2, 1)
          allow_any_instance_of(Search::V2::QueryHandler).to(receive(:query_results).and_return(stubbed_search_results))
          allow_any_instance_of(Search::V2::QueryHandler).to(receive(:total_entries).and_return(agent_list.size))
          get :index, params: controller_params[:params].merge(query: query)
          expect(response).to(have_http_status(:success), http_status_hint(response, :success))
          expect(JSON.parse(response.body)['meta']['total_count']).to eq(agent_list.size)
        end

        it 'should call load_objects_with_search when ES params are present with multiple conditions and meta is present when route_iq is enabled' do
          query = "location_id: #{@location_id1} OR location_id: #{@location_id2}"
          agent_list = [@agent1, @agent2]
          stubbed_search_results = Search::Utils.wrap_paginate(agent_list, 1, 2, 2)
          allow_any_instance_of(Search::V2::QueryHandler).to(receive(:query_results).and_return(stubbed_search_results))
          allow_any_instance_of(Search::V2::QueryHandler).to(receive(:total_entries).and_return(agent_list.size))
          get :index, params: controller_params[:params].merge(query: query)
          expect(response).to(have_http_status(:success), http_status_hint(response, :success))
          expect(JSON.parse(response.body)['meta']['total_count']).to eq(agent_list.size)
        end

        it 'should call load_objects_with_search when ES params are present with multiple conditions and meta is present even when query is in json format' do
          query = [{ value: [@location_id1, @location_id2], condition: 'location_id', operator: 'is_in' }].to_json
          agent_list = [@agent1, @agent2]
          stubbed_search_results = Search::Utils.wrap_paginate(agent_list, 1, 2, 2)
          allow_any_instance_of(Search::V2::QueryHandler).to(receive(:query_results).and_return(stubbed_search_results))
          allow_any_instance_of(Search::V2::QueryHandler).to(receive(:total_entries).and_return(agent_list.size))
          get :index, params: controller_params[:params].merge(query: query)
          expect(response).to(have_http_status(:success), http_status_hint(response, :success))
          expect(JSON.parse(response.body)['meta']['total_count']).to eq(agent_list.size)
        end

        it 'should call load_objects_with_search when ES params are present with single conditions and meta is present even when query is in json format' do
          query = [{ value: [@location_id1], condition: 'location_id', operator: 'is_in' }].to_json
          agent_list = [@agent1]
          stubbed_search_results = Search::Utils.wrap_paginate(agent_list, 1, 2, 2)
          allow_any_instance_of(Search::V2::QueryHandler).to(receive(:query_results).and_return(stubbed_search_results))
          allow_any_instance_of(Search::V2::QueryHandler).to(receive(:total_entries).and_return(agent_list.size))
          get :index, params: controller_params[:params].merge(query: query)
          expect(response).to(have_http_status(:success), http_status_hint(response, :success))
          expect(JSON.parse(response.body)['meta']['total_count']).to eq(agent_list.size)
        end

        it 'should call load_objects_with_search when ES params are present with search_term and meta is present when route_iq is enabled' do
          query = "location_id: #{@location_id1}"
          agent_list = [@agent1]
          stubbed_search_results = Search::Utils.wrap_paginate(agent_list, 1, 2, 1)
          allow_any_instance_of(Search::V2::QueryHandler).to(receive(:query_results).and_return(stubbed_search_results))
          allow_any_instance_of(Search::V2::QueryHandler).to(receive(:total_entries).and_return(agent_list.size))
          get :index, params: controller_params[:params].merge(query: query, search_term: "#{@agent1.first_name}")
          expect(response).to(have_http_status(:success), http_status_hint(response, :success))
          expect(JSON.parse(response.body)['meta']['total_count']).to eq(agent_list.size)
        end

        it 'should return nil if invalid operator json query is passed' do
          query = [{ value: [@location_id1, @location_id2], condition: 'location_id', operator: 'invalid' }].to_json
          expect(controller.send(:transform_json_query_to_es_format, query)).to eq('')
        end

        it 'should call load_objects_from_database_with_search when ES params are present when ES serach fails' do
          agent_list = [@agent1, @agent2]
          query = "(location_id:#{@location_id1} OR location_id:#{@location_id2})"
          @controller.instance_variable_set(:@db_query_params, query)
          response = controller.send(:fallback_to_db_search)
          expect(response).to eq(agent_list.size)
        end

        it 'should render empty active record relation when load_objects_from_database_with_search fails when invalid query is passed' do
          query = "invalid_field:#{@location_id1}"
          @controller.instance_variable_set(:@db_query_params, query)
          response = controller.send(:fallback_to_db_search)
          expect(response).to be_a(ActiveRecord::AssociationRelation)
          expect(response).to be_empty
        end

        it 'should call load_objects_from_database_with_search when ES params are present when ES serach fails with serach term' do
          agent_list = [@agent1]
          query = "location_id:#{@location_id1} "
          @controller.instance_variable_set(:@db_query_params, query)
          @controller.instance_variable_set(:@search_term, "#{@agent1.first_name}")
          response = controller.send(:fallback_to_db_search)
          expect(response).to eq(agent_list.size)
        end

        it 'should call load_objects_from_database_with_search when ES params are present when ES serach fails with serach term and multiple conditions' do
          agent_list = [@agent1]
          query = "(location_id:#{@location_id1} OR location_id:#{@location_id2})"
          @controller.instance_variable_set(:@db_query_params, query)
          @controller.instance_variable_set(:@search_term, "#{@agent1.first_name}")
          response = controller.send(:fallback_to_db_search)
          expect(response).to eq(agent_list.size)
        end

        it 'should call load_objects_from_database_with_search when ES params are present when ES serach fails with serach term and no filter params' do
          agent_list = [@agent1]
          @controller.instance_variable_set(:@db_query_params, nil)
          @controller.instance_variable_set(:@search_term, "#{@agent1.first_name}")
          response = controller.send(:fallback_to_db_search)
          expect(response).to eq(agent_list.size)
        end

        it 'should call filter_options and render no meta data when route_iq is disabled' do
          query = "location_id:#{@location_id1}"
          allow_any_instance_of(Account).to receive(:route_iq_enabled?).and_return(false)
          response = controller.safe_send(:db_filter_options, query)
          expect(response.key?(:with_total_count)).to be false
        end

        it 'should not set total_count when route_iq is disabled' do
          allow_any_instance_of(Account).to receive(:route_iq_enabled?).and_return(false)
          query = "location_id: #{@location_id1}"
          get :index, params: controller_params[:params].merge(query: query)
          expect(response).to(have_http_status(:success), http_status_hint(response, :success))
          expect(JSON.parse(response.body)['meta']).to be nil
        end

        it 'should filter agents by agent_group_id when query contains agent_group_id' do
          agent_list = [@agent1]
          agent_group = create_group_with_agents(@account, {agent_list: [@agent1.id]})
          query = "agent_group_id: #{agent_group.id}"
          stubbed_search_results = Search::Utils.wrap_paginate(agent_list, 1, 2, 1)
          allow_any_instance_of(Search::V2::QueryHandler).to(receive(:query_results).and_return(stubbed_search_results))
          allow_any_instance_of(Search::V2::QueryHandler).to(receive(:total_entries).and_return(agent_list.size))
          get :index, params: controller_params[:params].merge(query: query)
          expect(response).to(have_http_status(:success), http_status_hint(response, :success))
          expect(JSON.parse(response.body)['meta']['total_count']).to eq(agent_list.size)
        end

        it 'should filter agents by workspace_id when query is given' do
          agent_list = [@agent1]
          agent_group = create_group_with_agents(@account, {agent_list: [@agent1.id]})
          query = "agent_group_id: #{agent_group.id}"
          stubbed_search_results = Search::Utils.wrap_paginate(agent_list, 1, 2, 1)
          allow_any_instance_of(Search::V2::QueryHandler).to(receive(:query_results).and_return(stubbed_search_results))
          allow_any_instance_of(Search::V2::QueryHandler).to(receive(:total_entries).and_return(agent_list.size))
          get :index, params: controller_params[:params].merge(query: query, workspace_id: @primary_ws.display_id)
          expect(response).to(have_http_status(:success), http_status_hint(response, :success))
          expect(JSON.parse(response.body)['meta']['total_count']).to eq(agent_list.size)
        end

        it 'should filter agents by workspace_id when no query is given' do
          agent_list = [@agent1]
          stubbed_search_results = Search::Utils.wrap_paginate(agent_list, 1, 2, 1)
          allow_any_instance_of(Search::V2::QueryHandler).to(receive(:query_results).and_return(stubbed_search_results))
          allow_any_instance_of(Search::V2::QueryHandler).to(receive(:total_entries).and_return(agent_list.size))
          get :index, params: controller_params[:params].merge(workspace_id: @primary_ws.display_id)
          expect(response).to(have_http_status(:success), http_status_hint(response, :success))
          expect(JSON.parse(response.body)['meta']['total_count']).to eq(agent_list.size)
        end

        it 'should filter agents requiring joins from db also when es search fails ' do
          query = "workspace_id: #{@primary_ws.display_id}"
          @controller.instance_variable_set(:@db_query_params, query)
          response = controller.send(:fallback_to_db_search)
          expect(response).to eq(1)
        end

        it 'should filter agents by multiple fields requiring multiple joins from db also when es search fails ' do
          agent_group = create_group_with_agents(@account, {agent_list: [@agent1.id]})
          query = "agent_group_id: #{agent_group.id} AND workspace_id: #{@primary_ws.display_id}"
          @controller.instance_variable_set(:@db_query_params, query)
          response = controller.send(:fallback_to_db_search)
          expect(response).to eq(0)
        end

        it 'should filter agents by single joins from db also when es search fails ' do
          filter_options = { query_str: 'workspace_privileges.workspace_id=2', preloader: [:level], order_by: 'users.name', scoper_join: :workspace_privileges, with_total_count: true }
          allow(controller).to receive(:db_filter_options).and_return(filter_options)
          query = "workspace_id: #{@primary_ws.display_id}"
          @controller.instance_variable_set(:@db_query_params, query)
          response = controller.send(:fallback_to_db_search)
          expect(response).to eq(1)
        end

        it 'handles queries with multiple special fields' do
          query = 'department_id :123 AND agent_group_id :456 AND workspace_id :2'
          result = controller.send(:transform_to_db_query, query.dup)
          expect(result).to eq('itil_department_users.department_id=123 AND agent_groups.group_id=456 AND workspace_privileges.workspace_id=2')
        end

        it 'prefixes other fields with users.' do
          query = 'name :Andrea'
          result = controller.send(:transform_to_db_query, query.dup)
          expect(result).to eq('users.name =Andrea')
        end

        it 'returns early when active param is nil' do
          agent_filter = instance_double(AgentFilterValidation, active: nil)
          controller.instance_variable_set(:@agent_filter, agent_filter)
          controller.instance_variable_set(:@es_parsed_params, 'location_id:123')
          controller.send(:append_active_filter_to_es_query)
          expect(controller.instance_variable_get(:@es_parsed_params)).to eq('location_id:123')
        end

        it 'sets deleted:false when active is true' do
          agent_filter = instance_double(AgentFilterValidation, active: 'true')
          controller.instance_variable_set(:@agent_filter, agent_filter)
          controller.instance_variable_set(:@es_parsed_params, nil)
          controller.send(:append_active_filter_to_es_query)
          expect(controller.instance_variable_get(:@es_parsed_params)).to eq('deleted:false')
        end

        it 'sets deleted:true when active is false' do
          agent_filter = instance_double(AgentFilterValidation, active: 'false')
          controller.instance_variable_set(:@agent_filter, agent_filter)
          controller.instance_variable_set(:@es_parsed_params, nil)
          controller.send(:append_active_filter_to_es_query)
          expect(controller.instance_variable_get(:@es_parsed_params)).to eq('deleted:true')
        end

        it 'appends deleted filter with AND when es_parsed_params is present' do
          agent_filter = instance_double(AgentFilterValidation, active: 'true')
          controller.instance_variable_set(:@agent_filter, agent_filter)
          controller.instance_variable_set(:@es_parsed_params, 'location_id:123')
          controller.send(:append_active_filter_to_es_query)
          expect(controller.instance_variable_get(:@es_parsed_params)).to eq('location_id:123 AND deleted:false')
        end
      end
    end
  end

  context 'workschedule' do
    before_all do
      @account.make_current
      @global_ws = Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:global]).make_current
      @agent = add_test_agent(@account)
      @work_schedule = create_work_schedule
      @account.features.route_iq.create
    end

    it 'should update agent with work schedule' do
      allow_any_instance_of(User).to receive(:manage_work_schedule_privilege?).and_return(true)
      put :update, params: { id: @agent.id, work_schedule_id: @work_schedule.id }, format: :json
      assert_response 200
    end

    it 'should not update agent with invlaid work schedule' do
      allow_any_instance_of(User).to receive(:manage_work_schedule_privilege?).and_return(true)
      put :update, params: { id: @agent.id, work_schedule_id: 9999 }, format: :json
      assert_response 400
    end

    it 'should not update agent with work schedule if they don\'t have manage_work_schedule_privilege' do
      allow_any_instance_of(User).to receive(:manage_work_schedule_privilege?).and_return(false)
      put :update, params: { id: @agent.id, work_schedule_id: @work_schedule.id }, format: :json
      assert_response 403
    end
  end

  context '#load_configs' do
    before_all do
      @account.make_current
      @agent_role = fetch_agent_role
      @primary_ws = Workspace.primary_workspace
    end

    it 'should throw validation error when load_configs is not an array' do
      user_email = Faker::Internet.email
      params = {
        first_name: Faker::Name.name,
        last_name: Faker::Name.name,
        job_title: Faker::Name.name,
        email: user_email,
        time_zone: 'Chennai',
        workload_configs: { 'module_name': 'ticket', 'load_limit': 10 }
      }
      post :create, params: construct_params({}, params)[:params]
      assert_response 400
    end

    it 'should throw validation error when load_configs has invalid keys' do
      allow_any_instance_of(Account).to receive(:route_iq_enabled?).and_return(true)
      allow_any_instance_of(User).to receive(:manage_workload_configs_privilege?).and_return(true)
      user_email = Faker::Internet.email
      params = {
        first_name: Faker::Name.name,
        last_name: Faker::Name.name,
        job_title: Faker::Name.name,
        email: user_email,
        time_zone: 'Chennai',
        workload_configs: [{ 'module_name': 'ticket', 'load_limit': 10, 'invalid_key': 'invalid_value' }]
      }
      post :create, params: construct_params({}, params)[:params]
      assert_response 400
      expect(JSON.parse(response.body)['errors'].first['field']).to eq('workload_configs')
    end

    it 'should throw error when user does not have manage_workload_configs_privilege' do
      allow_any_instance_of(Account).to receive(:route_iq_enabled?).and_return(true)
      allow_any_instance_of(User).to receive(:manage_workload_configs_privilege?).and_return(false)
      user_email = Faker::Internet.email
      params = {
        first_name: Faker::Name.name,
        last_name: Faker::Name.name,
        job_title: Faker::Name.name,
        email: user_email,
        time_zone: 'Chennai',
        workload_configs: [{ 'module_name': 'ticket', 'load_limit': 10 }]
      }
      post :create, params: construct_params({}, params)[:params]
      assert_response 403
    end

    it 'should throw access denied error when user created with load_configs when curent user has no privilege' do
      allow_any_instance_of(Account).to receive(:route_iq_enabled?).and_return(true)
      allow_any_instance_of(User).to receive(:privilege?).with(:manage_agent_load, nil, hash_including(:options)).and_return(false)
      user_email = Faker::Internet.email
      params = {
        first_name: Faker::Name.name,
        last_name: Faker::Name.name,
        job_title: Faker::Name.name,
        email: user_email,
        time_zone: 'Chennai',
        workload_configs: [{ 'module_name': 'ticket', 'load_limit': 10 }]
      }
      post :create, params: construct_params({}, params)[:params]
      assert_response 403
    end

    it 'should not throw access denied error when user created with load_configs when curent user has privilege' do
      allow_any_instance_of(Account).to receive(:route_iq_enabled?).and_return(true)
      allow_any_instance_of(User).to receive(:privilege?).and_return(false)
      allow_any_instance_of(User).to receive(:privilege?).with(:manage_agent_load, nil, hash_including(:options)).and_return(true)
      user_email = Faker::Internet.email
      params = {
        first_name: Faker::Name.name,
        last_name: Faker::Name.name,
        job_title: Faker::Name.name,
        email: user_email,
        time_zone: 'Chennai',
        workload_configs: [{ 'module_name': 'ticket', 'load_limit': 10 }]
      }
      post :create, params: construct_params({}, params)[:params]
      assert_response 201
    end

    it 'should not throw access denied error when user created with load_configs when curent user has no privilege and route_iq is disabled' do
      allow_any_instance_of(Account).to receive(:route_iq_enabled?).and_return(false)
      allow_any_instance_of(User).to receive(:privilege?).and_return(false)
      allow_any_instance_of(User).to receive(:privilege?).with(:manage_agent_load, nil, hash_including(:options)).and_return(false)
      user_email = Faker::Internet.email
      params = {
        first_name: Faker::Name.name,
        last_name: Faker::Name.name,
        job_title: Faker::Name.name,
        email: user_email,
        time_zone: 'Chennai',
        workload_configs: [{ 'module_name': 'ticket', 'load_limit': 10 }]
      }
      post :create, params: construct_params({}, params)[:params]
      assert_response 201
    end

    it 'should throw validation error when load_configs does not contain valid module_name' do
      user_email = Faker::Internet.email
      params = {
        first_name: Faker::Name.name,
        last_name: Faker::Name.name,
        job_title: Faker::Name.name,
        email: user_email,
        time_zone: 'Chennai',
        workload_configs: [{ 'module_name': 999, 'load_limit': 10 }]
      }
      post :create, params: construct_params({}, params)[:params]
      assert_response 400
    end

    it 'should throw validation error when load_configs does not contain valid load_limit' do
      user_email = Faker::Internet.email
      params = {
        first_name: Faker::Name.name,
        last_name: Faker::Name.name,
        job_title: Faker::Name.name,
        email: user_email,
        time_zone: 'Chennai',
        workload_configs: [{ 'module_name': 'ticket', 'load_limit': 'invalid' }]
      }
      post :create, params: construct_params({}, params)[:params]
      assert_response 400
    end

    it 'should not create load configs when add_load_configs? returns false' do
      allow_any_instance_of(ServiceObjects::User::UserBaseService).to receive(:add_load_configs?).and_return(false)

      user_email = Faker::Internet.email
      params = {
        first_name: Faker::Name.name,
        last_name: Faker::Name.name,
        job_title: Faker::Name.name,
        email: user_email,
        time_zone: 'Chennai',
        workload_configs: [{ 'module_name': 'ticket', 'load_limit': 10 }]
      }

      post :create, params: construct_params({}, params)[:params]
      assert_response 201

      created_user = User.find_by(email: user_email)
      expect(created_user).to be_present
      expect(created_user.workload_configs).to be_empty
    end

    it 'should create default load configs when no load_configs provided' do
      allow(Users::WorkloadConfigUtility).to receive(:seed_default_workload_config?).and_return(true)
      user_email = Faker::Internet.email
      params = {
        first_name: Faker::Name.name,
        last_name: Faker::Name.name,
        job_title: Faker::Name.name,
        email: user_email,
        time_zone: 'Chennai'
      }
      post :create, params: construct_params({}, params)[:params]
      assert_response 201
      created_user = User.find_by(email: user_email)
      expect(created_user).to be_present
      expect(created_user.workload_configs).to be_present
      expect(created_user.workload_configs.count).to be > 0
    end

    it 'should update load configs when agent is updated' do
      stub_public_api
      allow_any_instance_of(Workspace).to receive(:current).and_return(@primary_ws)
      allow_any_instance_of(Account).to receive(:route_iq_enabled?).and_return(true)

      existing_agent = add_agent(@account, { role_ids: [@agent_role.id] })
      existing_agent.workspace_privileges.create(workspace_id: @primary_ws.display_id)
      existing_agent.workload_configs.create!(module_name: 'ticket', load_limit: 10)
      existing_agent.reload
      update_params = {
          workload_configs: [
            { module_name: 'ticket', load_limit: 15 },
          ]
      }

      put :update, params: { id: existing_agent.id }.merge(construct_params({}, update_params)[:params]), format: :json
      assert_response 200

      updated_user = User.find_by(id: existing_agent.id)
      expect(updated_user.workload_configs).to be_present
      expect(updated_user.workload_configs.count).to eq(1)

      ticket_config = updated_user.workload_configs.find_by(module_name: 'ticket')
      expect(ticket_config).to be_present
      expect(ticket_config.load_limit).to eq(15)
    ensure
      stub_private_api
    end

    it 'should not update load configs when add_load_configs? returns false and load_configs are not provided' do
      stub_public_api
      allow_any_instance_of(Workspace).to receive(:current).and_return(@primary_ws)
      allow_any_instance_of(ServiceObjects::User::UserBaseService).to receive(:add_load_configs?).and_return(false)

      existing_agent = add_agent(@account, { role_ids: [@agent_role.id] })
      existing_agent.workspace_privileges.create(workspace_id: @primary_ws.display_id)

      update_params = {
        workload_configs: []
      }
      put :update, params: { id: existing_agent.id }.merge(construct_params({}, update_params)[:params]), format: :json
      assert_response 200
      updated_user = User.find_by(id: existing_agent.id)
      expect(updated_user.workload_configs).to be_empty
    end

    it 'should update existing load configs when module_name already exists' do
      stub_public_api
      allow_any_instance_of(Workspace).to receive(:current).and_return(@primary_ws)
      allow_any_instance_of(Account).to receive(:route_iq_enabled?).and_return(true)
      existing_agent = add_agent(@account, { role_ids: [@agent_role.id] })
      existing_agent.workspace_privileges.create(workspace_id: @primary_ws.display_id)

      initial_config = existing_agent.workload_configs.create!(
        module_name: 'ticket',
        load_limit: 10,
        account_id: @account.id
      )

      update_params = {
          workload_configs: [
            { module_name: 'ticket', load_limit: 25 }
          ]
        }

      put :update, params: { id: existing_agent.id }.merge(construct_params({}, update_params)[:params]), format: :json
      assert_response 200

      updated_user = User.find_by(id: existing_agent.id)
      expect(updated_user.workload_configs.count).to eq(1)

      updated_config = updated_user.workload_configs.find_by(module_name: 'ticket')
      expect(updated_config.id).to eq(initial_config.id)
      expect(updated_config.load_limit).to eq(25)
    ensure
      stub_private_api
    end
  end

  describe '#update_availability_mode' do

    before do
      @test_user = add_test_esm_agent(@account, { workspace_info: [ { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, observer_of: [], member_of: [], roles: [] } ] })
      allow(controller).to receive(:current_user).and_return(@test_user)
    end

    context 'when update is successful' do
      before do
        allow(ServiceObjects::Agent::AvailabilityModeUpdater).to receive(:new).and_return(double(call: true))
      end

      it 'returns success json' do
        patch :update_availability_mode, params: { id: @test_user.id, availability_mode: 1 }, format: :json
        assert_response(200)
        json = JSON.parse(response.body)
        expect(json['available']).to eq(@test_user.agent.reload.available)
        expect(json['availability_mode']).to eq(@test_user.agent.availability_mode)
      end
    end

    context 'when itsm_irp_agent_skills? flag is enabled', testId: %w(61764736 61764729) do

      it 'should returns agents with skill_count' do
        stub_private_api
        # Key mock by the same agent_ids fetch_agent_with_skills passes to SkillCount (from @items),
        # not Account.current.agents — those collections can differ and caused flaky nil skill_count.
        allow(::SkillCore::AgentSkills::SkillCount).to receive(:new) do |**kwargs|
          agent_ids = kwargs.fetch(:params)
          service = double('SkillCore::AgentSkills::SkillCount')
          mock_response = agent_ids.index_with { 4 }
          allow(service).to receive(:call).and_return(OpenStruct.new(success?: true, response: mock_response))
          service
        end
        allow_any_instance_of(ApiAgentsController).to receive(:allowed_to_access?).and_return(true)
        allow_any_instance_of(User).to receive(:privilege?).and_return(true)
        allow_any_instance_of(Account).to receive(:itsm_irp_agent_skills?).and_return(true)
        get :index, params: controller_params(include_skill_count: true)[:params]
        expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
        expect(parsed_response['agents'][0]['skill_count']).to be_present
      end
      it 'should not returns agents with skill_count' do
        stub_private_api
        allow_any_instance_of(ApiAgentsController).to receive(:allowed_to_access?).and_return(true)
        allow_any_instance_of(User).to receive(:privilege?).and_return(true)
        allow_any_instance_of(Account).to receive(:itsm_irp_agent_skills?).and_return(true)
        get :index, params: controller_params[:params]
        expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
        expect(parsed_response['agents'][0]['skill_count']).to be_nil
      end

      it 'should return empty hash when no agents are present' do
        stub_private_api
        allow_any_instance_of(ApiAgentsController).to receive(:allowed_to_access?).and_return(true)
        allow_any_instance_of(User).to receive(:privilege?).and_return(true)
        allow_any_instance_of(Account).to receive(:itsm_irp_agent_skills?).and_return(true)
        controller = ApiAgentsController.new
        controller.instance_variable_set(:@items, [])
        result = controller.send(:fetch_agent_with_skills)
        expect(result).to eq({})
      end
      it 'should return empty hash when skill service call fails (covers line 445 else branch)' do
        stub_private_api
        service = double('SkillCore::AgentSkills::SkillCount')
        allow(::SkillCore::AgentSkills::SkillCount).to receive(:new).and_return(service)
        allow(service).to receive(:call).and_return(OpenStruct.new(success?: false, response: nil))
        allow_any_instance_of(ApiAgentsController).to receive(:allowed_to_access?).and_return(true)
        allow_any_instance_of(User).to receive(:privilege?).and_return(true)
        allow_any_instance_of(Account).to receive(:itsm_irp_agent_skills?).and_return(true)
        get :index, params: controller_params(include_skill_count: true)[:params]
        expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
        expect(parsed_response['agents'][0]['skill_count']).to be_nil
      end
    end

    context 'when update fails' do
      before do
        allow_any_instance_of(User).to receive(:privilege?).with(:manage_agent_availability).and_return(true)
        allow(ServiceObjects::Agent::AvailabilityModeUpdater).to receive(:new).and_return(double(call: false))
      end

      it 'returns error' do
        patch :update_availability_mode, params: { id: @test_user.id, availability_mode: 1 }, format: :json
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      end
    end

    context 'throws validation for invalid mode value' do
      it 'returns error' do
        patch :update_availability_mode, params: { id: @test_user.id, availability_mode: 4 }, format: :json
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      end
    end

    context '#can_update_availability_mode?' do
      it 'should allow user to update their own availability mode' do
        allow(controller).to receive(:current_user).and_return(@test_user)
        patch :update_availability_mode, params: { id: @test_user.id, availability_mode: 1 }, format: :json
        assert_response(200)
      end

      it 'should allow user to update other agents availability mode without manage_agent_availability privilege ' do
        allow(controller).to receive(:current_user).and_return(@test_user)
        other_user = add_test_agent(@account)
        patch :update_availability_mode, params: { id: other_user.id, availability_mode: 1 }, format: :json
        assert_response(403)
      end
    end
  end

  describe 'ITSM account' do
    context '#map_groups_and_roles_workspace_bulk_update' do
      context 'when msp_client_acl flag is enabled' do
        let(:user) { add_agent(@account) }
        let!(:workspace_admin_role) { create_role(name: Itil::RolesConstants::WORKSPACE_ADMIN_ROLE_NAME) }

        before do
          allow_any_instance_of(Account).to receive(:msp_client_acl?).and_return(true)
        end

        it 'should map default roles for ws manager' do
          put :map_groups_and_roles_workspace_bulk_update, params: construct_params({ workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, user_ids: [user.id], api_agent: { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, member_of: [], roles: [], promote_as_managers: true} })[:params]
          expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
          user.reload
          default_role_ids = Workspaces::Managers::Base.cached_default_role_ids(:it_agent)
          expect(user.roles.pluck(:id)).to include(*default_role_ids)
        end
      end
    end

    context '#public create agent' do
      let(:group1) { create_group(@account, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID) }
      let(:group2) { create_group(@account, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID) }
      let(:group3) { create_group(@account, workspace_id: workspace1.display_id) }
      let(:workspace1) { create_workspace(primary: false, name: Faker::Name.name) }
      let(:workspace2) { create_workspace(primary: false, name: Faker::Name.name) }

      context 'when msp_client_acl is disabled' do
        context 'when no groups or roles are passed' do
          it 'creates an agent with no groups or roles' do
            post :create, params: construct_params({}, { first_name: Faker::Name.name, last_name: Faker::Name.name, job_title: Faker::Name.name, email: Faker::Internet.email, time_zone: 'Chennai' })[:params], format: :json
            expect(response).to(have_http_status(:created), http_status_hint(response, :created))
            expect(parsed_response['agent']['member_of']).to be_empty
            expect(parsed_response['agent']['observer_of']).to be_empty
            expect(parsed_response['agent']['roles']).to be_empty
            expect(parsed_response['agent']['workspace_ids']).to be_empty
          end
        end

        context 'when groups are passed without roles' do
          it 'should create agent when workspace_ids key itself not passed' do
            post :create, params: construct_params({}, { first_name: Faker::Name.name, last_name: Faker::Name.name, job_title: Faker::Name.name, email: Faker::Internet.email, time_zone: 'Chennai', member_of: [group1.id, group2.id] })[:params], format: :json
            expect(response).to(have_http_status(:created), http_status_hint(response, :created))
            expect(parsed_response['agent']['member_of']).to include(group1.id, group2.id)
            expect(parsed_response['agent']['roles']).to be_empty
            expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::PRIMARY_WORKSPACE_DISPLAY_ID])
          end

          it 'should throw error when workspace_ids is blank' do
            post :create, params: construct_params({}, { first_name: Faker::Name.name, last_name: Faker::Name.name, job_title: Faker::Name.name, email: Faker::Internet.email, time_zone: 'Chennai', member_of: [group1.id, group2.id], workspace_ids: [] })[:params], format: :json
            expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
            expect(parsed_response['errors'][0]).to include('field' => 'member_of', 'message' => "Agent not part of the workspace #{Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}", 'code' => 'invalid_value', 'nested_field' => 'member_of.workspaces')
          end

          it 'should add agent when groups passed are of primary workspace' do
            post :create, params: construct_params({}, { first_name: Faker::Name.name, last_name: Faker::Name.name, job_title: Faker::Name.name, email: Faker::Internet.email, time_zone: 'Chennai', member_of: [group1.id, group2.id], workspace_ids: [workspace1.display_id] })[:params], format: :json
            expect(response).to(have_http_status(:created), http_status_hint(response, :created))
            expect(parsed_response['agent']['member_of']).to include(group1.id, group2.id)
            expect(parsed_response['agent']['roles']).to be_empty
            expect(parsed_response['agent']['workspace_ids']).to include(workspace1.display_id, Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
          end

          it 'should throw error when groups passed are of non-primary workspace with incorrect workspace_ids' do
            post :create, params: construct_params({}, { first_name: Faker::Name.name, last_name: Faker::Name.name, job_title: Faker::Name.name, email: Faker::Internet.email, time_zone: 'Chennai', member_of: [group3.id], workspace_ids: [workspace2.display_id] })[:params], format: :json
            expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
            expect(parsed_response['errors'][0]).to include('field' => 'member_of', 'message' => "Agent not part of the workspace #{workspace1.display_id}", 'code' => 'invalid_value', 'nested_field' => 'member_of.workspaces')
          end

          it 'should add agent when groups passed are of non-primary workspace with correct workspace_ids' do
            post :create, params: construct_params({}, { first_name: Faker::Name.name, last_name: Faker::Name.name, job_title: Faker::Name.name, email: Faker::Internet.email, time_zone: 'Chennai', member_of: [group3.id], workspace_ids: [workspace1.display_id] })[:params], format: :json
            expect(response).to(have_http_status(:created), http_status_hint(response, :created))
            expect(parsed_response['agent']['member_of']).to include(group3.id)
            expect(parsed_response['agent']['roles']).to be_empty
            expect(parsed_response['agent']['workspace_ids']).to include(workspace1.display_id)
          end

          it 'should throw error when multiple groups of different workspaces are passed with incorrect workspace_ids' do
            post :create, params: construct_params({}, { first_name: Faker::Name.name, last_name: Faker::Name.name, job_title: Faker::Name.name, email: Faker::Internet.email, time_zone: 'Chennai', member_of: [group1.id, group3.id], workspace_ids: [Workspace::PRIMARY_WORKSPACE_DISPLAY_ID] })[:params], format: :json
            expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
            expect(parsed_response['errors'][0]).to include('field' => 'member_of', 'message' => "Agent not part of the workspace #{workspace1.display_id}", 'code' => 'invalid_value', 'nested_field' => 'member_of.workspaces')
          end

          it 'should add agent when multiple groups of different workspaces are passed with correct workspace_ids' do
            post :create, params: construct_params({}, { first_name: Faker::Name.name, last_name: Faker::Name.name, job_title: Faker::Name.name, email: Faker::Internet.email, time_zone: 'Chennai', member_of: [group1.id, group3.id], workspace_ids: [Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, workspace1.display_id] })[:params], format: :json
            expect(response).to(have_http_status(:created), http_status_hint(response, :created))
            expect(parsed_response['agent']['member_of']).to include(group1.id, group3.id)
            expect(parsed_response['agent']['roles']).to be_empty
            expect(parsed_response['agent']['workspace_ids']).to include(Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, workspace1.display_id)
          end
        end

        context 'when groups and roles are passed' do
          let(:roles_name_suffix) { SecureRandom.hex(8) }
          let(:role1) { create_role(name: "api_agents_data_role1_#{roles_name_suffix}", role_type: Role::ROLE_TYPES[:data]) }
          let(:role2) { create_role(name: "api_agents_data_role2_#{roles_name_suffix}", role_type: Role::ROLE_TYPES[:data]) }
          let(:role_hash1) do
            [
              { role_id: role1.id, assignment_scope: 'entire_helpdesk' }
            ]
          end
          let(:role_hash2) do
            [
              { role_id: role1.id, assignment_scope: 'entire_helpdesk', workspace_id: workspace1.display_id }
            ]
          end

          it 'should create agent when roles_hash is passed without nested workspace_id' do
            post :create, params: construct_params({}, { first_name: Faker::Name.name, last_name: Faker::Name.name, job_title: Faker::Name.name, email: Faker::Internet.email, time_zone: 'Chennai', member_of: [group1.id, group2.id], roles: role_hash1, workspace_ids: [Workspace::PRIMARY_WORKSPACE_DISPLAY_ID] })[:params], format: :json
            expect(response).to(have_http_status(:created), http_status_hint(response, :created))
            expect(parsed_response['agent']['member_of']).to include(group1.id, group2.id)
            expect(parsed_response['agent']['role_ids']).to eq([role1.id])
            expect(parsed_response['agent']['workspace_ids']).to include(Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
          end

          it 'should create agent when roles_hash is passed without nested workspace_id and multiple groups of different workspaces' do
            post :create, params: construct_params({}, { first_name: Faker::Name.name, last_name: Faker::Name.name, job_title: Faker::Name.name, email: Faker::Internet.email, time_zone: 'Chennai', member_of: [group1.id, group3.id], roles: role_hash1, workspace_ids: [Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, workspace1.display_id] })[:params], format: :json
            expect(response).to(have_http_status(:created), http_status_hint(response, :created))
            expect(parsed_response['agent']['member_of']).to include(group1.id, group3.id)
            expect(parsed_response['agent']['role_ids']).to eq([role1.id])
            expect(parsed_response['agent']['workspace_ids']).to include(Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, workspace1.display_id)
          end

          it 'should create agent when roles_hash is passed with nested workspace_id' do
            post :create, params: construct_params({}, { first_name: Faker::Name.name, last_name: Faker::Name.name, job_title: Faker::Name.name, email: Faker::Internet.email, time_zone: 'Chennai', member_of: [group1.id, group2.id], roles: role_hash2, workspace_ids: [workspace1.display_id] })[:params], format: :json
            expect(response).to(have_http_status(:created), http_status_hint(response, :created))
            expect(parsed_response['agent']['member_of']).to include(group1.id, group2.id)
            expect(parsed_response['agent']['role_ids']).to eq([role1.id])
            expect(parsed_response['agent']['workspace_ids']).to include(workspace1.display_id)
          end

          it 'should throw error when roles_hash is passed with incorrect nested workspace_id' do
            post :create, params: construct_params({}, { first_name: Faker::Name.name, last_name: Faker::Name.name, job_title: Faker::Name.name, email: Faker::Internet.email, time_zone: 'Chennai', member_of: [group1.id, group2.id], roles: role_hash2, workspace_ids: [workspace2.display_id] })[:params], format: :json
            expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
            expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => "Agent not part of the workspace #{workspace1.display_id}", 'code' => 'invalid_value', 'nested_field' => 'roles.workspaces')
          end

          context 'when multiple roles are passed' do
            let(:role_hash3) do
              [
                { role_id: role1.id, assignment_scope: 'member_groups', workspace_id: workspace1.display_id },
                { role_id: role2.id, assignment_scope: 'member_groups', workspace_id: workspace2.display_id }
              ]
            end

            it 'should create agent when multiple roles are passed' do
              post :create, params: construct_params({}, { first_name: Faker::Name.name, last_name: Faker::Name.name, job_title: Faker::Name.name, email: Faker::Internet.email, time_zone: 'Chennai', member_of: [group1.id, group3.id], roles: role_hash3, workspace_ids: [workspace1.display_id, workspace2.display_id] })[:params], format: :json
              expect(response).to(have_http_status(:created), http_status_hint(response, :created))
              expect(parsed_response['agent']['member_of']).to include(group1.id, group3.id)
              expect(parsed_response['agent']['role_ids']).to eq([role1.id, role2.id])
              expect(parsed_response['agent']['roles'][0]['assignment_scope']).to eq('member_groups')
              expect(parsed_response['agent']['roles'][1]['assignment_scope']).to eq('member_groups')
              expect(parsed_response['agent']['workspace_ids']).to include(workspace1.display_id, workspace2.display_id)
            end

            it 'should throw error when multiple roles are passed with incorrect workspace_ids' do
              post :create, params: construct_params({}, { first_name: Faker::Name.name, last_name: Faker::Name.name, job_title: Faker::Name.name, email: Faker::Internet.email, time_zone: 'Chennai', member_of: [group1.id], roles: role_hash3, workspace_ids: [workspace1.display_id] })[:params], format: :json
              expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
              expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => "Agent not part of the workspace #{workspace2.display_id}", 'code' => 'invalid_value', 'nested_field' => 'roles.workspaces')
            end

            context 'with specified_groups assignment_scope' do
              let(:role_hash4) do
                [
                  { role_id: role1.id, assignment_scope: 'specified_groups', groups: [], workspace_id: workspace1.display_id },
                  { role_id: role2.id, assignment_scope: 'specified_groups', groups: [], workspace_id: workspace2.display_id }
                ]
              end

              let(:role_hash5) do
                [
                  { role_id: role1.id, assignment_scope: 'specified_groups', groups: [group3.id], workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID },
                  { role_id: role2.id, assignment_scope: 'specified_groups', groups: [group1.id], workspace_id: workspace1.display_id }
                ]
              end

              let(:role_hash6) do
                [
                  { role_id: role1.id, assignment_scope: 'specified_groups', groups: [group1.id], workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID },
                  { role_id: role2.id, assignment_scope: 'specified_groups', groups: [group3.id], workspace_id: workspace1.display_id }
                ]
              end

              it 'should throw error when specified_groups assignment_scope is passed without group ids' do
                post :create, params: construct_params({}, { first_name: Faker::Name.name, last_name: Faker::Name.name, job_title: Faker::Name.name, email: Faker::Internet.email, time_zone: 'Chennai', member_of: [group1.id, group3.id], roles: role_hash4, workspace_ids: [workspace1.display_id, workspace2.display_id] })[:params], format: :json
                expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => '{message: :blank, nested_field: :groups}', 'code' => 'invalid_value')
              end

              it 'should throw error when specified_groups assignment_scope is passed with incorrect group ids' do
                post :create, params: construct_params({}, { first_name: Faker::Name.name, last_name: Faker::Name.name, job_title: Faker::Name.name, email: Faker::Internet.email, time_zone: 'Chennai', member_of: [group1.id, group3.id], roles: role_hash5, workspace_ids: [workspace1.display_id, workspace2.display_id] })[:params], format: :json
                expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => "There are no records matching the ids: '#{group3.id}'", 'code' => 'invalid_value', 'nested_field' => 'roles.groups')
              end

              it 'should create agent when specified_groups assignment_scope is passed with correct group ids' do
                post :create, params: construct_params({}, { first_name: Faker::Name.name, last_name: Faker::Name.name, job_title: Faker::Name.name, email: Faker::Internet.email, time_zone: 'Chennai', member_of: [group1.id, group3.id], roles: role_hash6, workspace_ids: [workspace1.display_id, workspace2.display_id] })[:params], format: :json
                expect(response).to(have_http_status(:created), http_status_hint(response, :created))
                expect(parsed_response['agent']['member_of']).to include(group1.id, group3.id)
                expect(parsed_response['agent']['role_ids']).to eq([role1.id, role2.id])
                expect(parsed_response['agent']['roles'][0]['assignment_scope']).to eq('specified_groups')
                expect(parsed_response['agent']['roles'][1]['assignment_scope']).to eq('specified_groups')
              end

              it 'should throw error when specified_groups assignment_scope is passed with missing group ids in member_of' do
                post :create, params: construct_params({}, { first_name: Faker::Name.name, last_name: Faker::Name.name, job_title: Faker::Name.name, email: Faker::Internet.email, time_zone: 'Chennai', member_of: [group1.id], roles: role_hash6, workspace_ids: [workspace1.display_id] })[:params], format: :json
                expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => 'Cannot assign roles to groups the agent is not a member of', 'code' => 'invalid_value', 'nested_field' => 'roles.groups')
              end
            end
          end
        end
      end

      context 'when msp_client_acl is enabled' do
        before do
          @account.enable_msp_client_acl!
        end

        after do
          @account.clear_msp_client_acl!
        end

        context 'when no groups or roles are passed' do
          it 'creates an agent with no groups or roles' do
            post :create, params: construct_params({}, { first_name: Faker::Name.name, last_name: Faker::Name.name, job_title: Faker::Name.name, email: Faker::Internet.email, time_zone: 'Chennai' })[:params], format: :json
            expect(response).to(have_http_status(:created), http_status_hint(response, :created))
            expect(parsed_response['agent']['member_of']).to be_empty
            expect(parsed_response['agent']['observer_of']).to be_empty
            expect(parsed_response['agent']['roles']).to be_empty
            expect(parsed_response['agent']['workspace_ids']).to be_empty
          end
        end

        context 'when groups are passed without roles' do
          it 'should create agent when workspace_ids key itself not passed' do
            post :create, params: construct_params({}, { first_name: Faker::Name.name, last_name: Faker::Name.name, job_title: Faker::Name.name, email: Faker::Internet.email, time_zone: 'Chennai', member_of: [group1.id, group2.id] })[:params], format: :json
            expect(response).to(have_http_status(:created), http_status_hint(response, :created))
            expect(parsed_response['agent']['member_of']).to include(group1.id, group2.id)
            expect(parsed_response['agent']['roles']).to be_empty
            expect(parsed_response['agent']['workspace_ids']).to eq([Workspace::PRIMARY_WORKSPACE_DISPLAY_ID])
          end

          it 'should throw error when workspace_ids is blank' do
            post :create, params: construct_params({}, { first_name: Faker::Name.name, last_name: Faker::Name.name, job_title: Faker::Name.name, email: Faker::Internet.email, time_zone: 'Chennai', member_of: [group1.id, group2.id], workspace_ids: [] })[:params], format: :json
            expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
            expect(parsed_response['errors'][0]).to include('field' => 'member_of', 'message' => "Agent not part of the workspace #{Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}", 'code' => 'invalid_value', 'nested_field' => 'member_of.workspaces')
          end

          it 'should add agent when groups passed are of primary workspace' do
            post :create, params: construct_params({}, { first_name: Faker::Name.name, last_name: Faker::Name.name, job_title: Faker::Name.name, email: Faker::Internet.email, time_zone: 'Chennai', member_of: [group1.id, group2.id], workspace_ids: [workspace1.display_id] })[:params], format: :json
            expect(response).to(have_http_status(:created), http_status_hint(response, :created))
            expect(parsed_response['agent']['member_of']).to include(group1.id, group2.id)
            expect(parsed_response['agent']['roles']).to be_empty
            expect(parsed_response['agent']['workspace_ids']).to include(workspace1.display_id, Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
          end

          it 'should throw error when groups passed are of non-primary workspace with incorrect workspace_ids' do
            post :create, params: construct_params({}, { first_name: Faker::Name.name, last_name: Faker::Name.name, job_title: Faker::Name.name, email: Faker::Internet.email, time_zone: 'Chennai', member_of: [group3.id], workspace_ids: [workspace2.display_id] })[:params], format: :json
            expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
            expect(parsed_response['errors'][0]).to include('field' => 'member_of', 'message' => "Agent not part of the workspace #{workspace1.display_id}", 'code' => 'invalid_value', 'nested_field' => 'member_of.workspaces')
          end

          it 'should add agent when groups passed are of non-primary workspace with correct workspace_ids' do
            post :create, params: construct_params({}, { first_name: Faker::Name.name, last_name: Faker::Name.name, job_title: Faker::Name.name, email: Faker::Internet.email, time_zone: 'Chennai', member_of: [group3.id], workspace_ids: [workspace1.display_id] })[:params], format: :json
            expect(response).to(have_http_status(:created), http_status_hint(response, :created))
            expect(parsed_response['agent']['member_of']).to include(group3.id)
            expect(parsed_response['agent']['roles']).to be_empty
            expect(parsed_response['agent']['workspace_ids']).to include(workspace1.display_id)
          end

          it 'should throw error when multiple groups of different workspaces are passed with incorrect workspace_ids' do
            post :create, params: construct_params({}, { first_name: Faker::Name.name, last_name: Faker::Name.name, job_title: Faker::Name.name, email: Faker::Internet.email, time_zone: 'Chennai', member_of: [group1.id, group3.id], workspace_ids: [Workspace::PRIMARY_WORKSPACE_DISPLAY_ID] })[:params], format: :json
            expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
            expect(parsed_response['errors'][0]).to include('field' => 'member_of', 'message' => "Agent not part of the workspace #{workspace1.display_id}", 'code' => 'invalid_value', 'nested_field' => 'member_of.workspaces')
          end

          it 'should add agent when multiple groups of different workspaces are passed with correct workspace_ids' do
            post :create, params: construct_params({}, { first_name: Faker::Name.name, last_name: Faker::Name.name, job_title: Faker::Name.name, email: Faker::Internet.email, time_zone: 'Chennai', member_of: [group1.id, group3.id], workspace_ids: [Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, workspace1.display_id] })[:params], format: :json
            expect(response).to(have_http_status(:created), http_status_hint(response, :created))
            expect(parsed_response['agent']['member_of']).to include(group1.id, group3.id)
            expect(parsed_response['agent']['roles']).to be_empty
            expect(parsed_response['agent']['workspace_ids']).to include(Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, workspace1.display_id)
          end
        end

        context 'when groups and roles are passed' do
          let(:roles_name_suffix) { SecureRandom.hex(8) }
          let(:role1) { create_role(name: "api_agents_data_role1_#{roles_name_suffix}", role_type: Role::ROLE_TYPES[:data]) }
          let(:role2) { create_role(name: "api_agents_data_role2_#{roles_name_suffix}", role_type: Role::ROLE_TYPES[:data]) }
          let(:role_hash1) do
            [
              { role_id: role1.id, assignment_scope: 'entire_helpdesk' }
            ]
          end

          let(:role_hash2) do
            [
              { role_id: role1.id, assignment_scope: 'entire_helpdesk', workspace_id: workspace1.display_id, workspace_ids: [workspace1.display_id] }
            ]
          end

          it 'should throw error when roles hash does not contain workspace_id or workspace_ids and outer workspace_ids is blank' do
            post :create, params: construct_params({}, { first_name: Faker::Name.name, last_name: Faker::Name.name, job_title: Faker::Name.name, email: Faker::Internet.email, time_zone: 'Chennai', member_of: [group1.id, group3.id], roles: role_hash1, workspace_ids: [] })[:params], format: :json
            expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
            expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => "Agent not part of the workspaces [#{Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}]", 'code' => 'invalid_value', 'nested_field' => 'roles.workspaces')
          end

          it 'should create agent when roles hash does not contain workspace_id or workspace_ids and outer workspace_ids is passed' do
            post :create, params: construct_params({}, { first_name: Faker::Name.name, last_name: Faker::Name.name, job_title: Faker::Name.name, email: Faker::Internet.email, time_zone: 'Chennai', member_of: [group1.id, group3.id], roles: role_hash1, workspace_ids: [workspace1.display_id] })[:params], format: :json
            expect(response).to(have_http_status(:created), http_status_hint(response, :created))
            expect(parsed_response['agent']['member_of']).to include(group1.id, group3.id)
            expect(parsed_response['agent']['role_ids']).to include(role1.id)
            expect(parsed_response['agent']['workspace_ids']).to include(Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, workspace1.display_id)
          end

          it 'should throw error when roles hash contains both workspace_id and workspace_ids' do
            post :create, params: construct_params({}, { first_name: Faker::Name.name, last_name: Faker::Name.name, job_title: Faker::Name.name, email: Faker::Internet.email, time_zone: 'Chennai', member_of: [group1.id, group3.id], roles: role_hash2, workspace_ids: [] })[:params], format: :json
            expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
            expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => 'Request must contain either workspace_id or workspace_ids', 'code' => 'invalid_value')
          end

          context 'with workspace_id' do
            let(:role_hash3) do
              [
                { role_id: role1.id, assignment_scope: 'entire_helpdesk', workspace_id: workspace1.display_id }
              ]
            end

            it 'should throw error when roles hash contains workspace_id but outer workspace_ids is blank' do
              post :create, params: construct_params({}, { first_name: Faker::Name.name, last_name: Faker::Name.name, job_title: Faker::Name.name, email: Faker::Internet.email, time_zone: 'Chennai', member_of: [group1.id, group3.id], roles: role_hash3, workspace_ids: [] })[:params], format: :json
              expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
              expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => "Agent not part of the workspaces [#{workspace1.display_id}]", 'code' => 'invalid_value', 'nested_field' => 'roles.workspaces')
            end

            context 'when multiple roles are passed' do
              let(:role_hash5) do
                [
                  { role_id: role1.id, assignment_scope: 'member_groups', workspace_id: workspace1.display_id },
                  { role_id: role2.id, assignment_scope: 'member_groups', workspace_id: workspace2.display_id }
                ]
              end

              it 'should create agent when multiple roles are passed with workspace_id' do
                post :create, params: construct_params({}, { first_name: Faker::Name.name, last_name: Faker::Name.name, job_title: Faker::Name.name, email: Faker::Internet.email, time_zone: 'Chennai', member_of: [group1.id, group3.id], roles: role_hash5, workspace_ids: [workspace1.display_id, workspace2.display_id] })[:params], format: :json
                expect(response).to(have_http_status(:created), http_status_hint(response, :created))
                expect(parsed_response['agent']['member_of']).to include(group1.id, group3.id)
                expect(parsed_response['agent']['role_ids']).to eq([role1.id, role2.id])
                expect(parsed_response['agent']['roles'][0]['assignment_scope']).to eq('member_groups')
                expect(parsed_response['agent']['roles'][1]['assignment_scope']).to eq('member_groups')
                expect(parsed_response['agent']['workspace_ids']).to include(workspace1.display_id, workspace2.display_id)
              end

              context 'when specified_groups assignment_scope is passed' do
                let(:role_hash7) do
                  [
                    { role_id: role1.id, assignment_scope: 'specified_groups', groups: [], workspace_id: workspace1.display_id },
                    { role_id: role2.id, assignment_scope: 'specified_groups', groups: [], workspace_id: workspace2.display_id }
                  ]
                end

                let(:role_hash8) do
                  [
                    { role_id: role1.id, assignment_scope: 'specified_groups', groups: [group3.id], workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID },
                    { role_id: role2.id, assignment_scope: 'specified_groups', groups: [group1.id], workspace_id: workspace1.display_id }
                  ]
                end

                let(:role_hash9) do
                  [
                    { role_id: role1.id, assignment_scope: 'specified_groups', groups: [group1.id], workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID },
                    { role_id: role2.id, assignment_scope: 'specified_groups', groups: [group3.id], workspace_id: workspace1.display_id }
                  ]
                end

                it 'should throw error when specified_groups assignment_scope is passed without group ids' do
                  post :create, params: construct_params({}, { first_name: Faker::Name.name, last_name: Faker::Name.name, job_title: Faker::Name.name, email: Faker::Internet.email, time_zone: 'Chennai', member_of: [group1.id, group3.id], roles: role_hash7, workspace_ids: [workspace1.display_id, workspace2.display_id] })[:params], format: :json
                  expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                  expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => '{message: :blank, nested_field: :groups}', 'code' => 'invalid_value')
                end

                it 'should throw error when specified_groups assignment_scope is passed with incorrect group ids' do
                  post :create, params: construct_params({}, { first_name: Faker::Name.name, last_name: Faker::Name.name, job_title: Faker::Name.name, email: Faker::Internet.email, time_zone: 'Chennai', member_of: [group1.id, group3.id], roles: role_hash8, workspace_ids: [workspace1.display_id] })[:params], format: :json
                  expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                  expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => "There are no records matching the ids: '#{group3.id}'", 'code' => 'invalid_value', 'nested_field' => 'roles.groups')
                end

                it 'should create agent when specified_groups assignment_scope is passed with correct group ids' do
                  post :create, params: construct_params({}, { first_name: Faker::Name.name, last_name: Faker::Name.name, job_title: Faker::Name.name, email: Faker::Internet.email, time_zone: 'Chennai', member_of: [group1.id, group3.id], roles: role_hash9, workspace_ids: [workspace1.display_id] })[:params], format: :json
                  expect(response).to(have_http_status(:created), http_status_hint(response, :created))
                  expect(parsed_response['agent']['member_of']).to include(group1.id, group3.id)
                  expect(parsed_response['agent']['role_ids']).to eq([role1.id, role2.id])
                  expect(parsed_response['agent']['roles'][0]['assignment_scope']).to eq('specified_groups')
                  expect(parsed_response['agent']['roles'][1]['assignment_scope']).to eq('specified_groups')
                  expect(parsed_response['agent']['workspace_ids']).to include(Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, workspace1.display_id)
                end

                it 'should throw error when specified_groups assignment_scope is passed with missing group ids in member_of' do
                  post :create, params: construct_params({}, { first_name: Faker::Name.name, last_name: Faker::Name.name, job_title: Faker::Name.name, email: Faker::Internet.email, time_zone: 'Chennai', member_of: [group1.id], roles: role_hash9, workspace_ids: [workspace1.display_id] })[:params], format: :json
                  expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                  expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => 'Cannot assign roles to groups the agent is not a member of', 'code' => 'invalid_value', 'nested_field' => 'roles.groups')
                end
              end
            end
          end

          context 'with workspace_ids' do
            let(:role_hash4) do
              [
                { role_id: role1.id, assignment_scope: 'entire_helpdesk', workspace_ids: [workspace1.display_id] }
              ]
            end

            let(:role_hash5) do
              [
                { role_id: role1.id, assignment_scope: 'entire_helpdesk', workspace_ids: [workspace1.display_id, workspace2.display_id] }
              ]
            end

            it 'should throw error when roles hash contains workspace_ids but outer workspace_ids is blank' do
              post :create, params: construct_params({}, { first_name: Faker::Name.name, last_name: Faker::Name.name, job_title: Faker::Name.name, email: Faker::Internet.email, time_zone: 'Chennai', member_of: [group1.id, group3.id], roles: role_hash4, workspace_ids: [] })[:params], format: :json
              expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
              expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => "Agent not part of the workspaces [#{workspace1.display_id}]", 'code' => 'invalid_value', 'nested_field' => 'roles.workspaces')
            end

            it 'should throw error when more than one workspace_ids are passed inside roles hash' do
              post :create, params: construct_params({}, { first_name: Faker::Name.name, last_name: Faker::Name.name, job_title: Faker::Name.name, email: Faker::Internet.email, time_zone: 'Chennai', member_of: [group1.id, group3.id], roles: role_hash5, workspace_ids: [workspace1.display_id, workspace2.display_id] })[:params], format: :json
              expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
              expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => "Roles cannot be assigned to multiple workspaces simultaneously. Invalid role_ids: [#{role1.id}]", 'code' => 'invalid_value')
            end

            context 'when multiple roles are passed' do
              let(:role_hash6) do
                [
                  { role_id: role1.id, assignment_scope: 'member_groups', workspace_ids: [workspace1.display_id] },
                  { role_id: role2.id, assignment_scope: 'member_groups', workspace_ids: [workspace2.display_id] }
                ]
              end

              it 'should create agent when multiple roles are passed with workspace_ids' do
                post :create, params: construct_params({}, { first_name: Faker::Name.name, last_name: Faker::Name.name, job_title: Faker::Name.name, email: Faker::Internet.email, time_zone: 'Chennai', member_of: [group1.id, group3.id], roles: role_hash6, workspace_ids: [workspace1.display_id, workspace2.display_id] })[:params], format: :json
                expect(response).to(have_http_status(:created), http_status_hint(response, :created))
                expect(parsed_response['agent']['member_of']).to include(group1.id, group3.id)
                expect(parsed_response['agent']['role_ids']).to eq([role1.id, role2.id])
                expect(parsed_response['agent']['roles'][0]['assignment_scope']).to eq('member_groups')
                expect(parsed_response['agent']['roles'][1]['assignment_scope']).to eq('member_groups')
                expect(parsed_response['agent']['workspace_ids']).to include(workspace1.display_id, workspace2.display_id)
              end

              context 'when specified_groups assignment_scope is passed' do
                let(:role_hash7) do
                  [
                    { role_id: role1.id, assignment_scope: 'specified_groups', groups: [], workspace_ids: [workspace1.display_id] },
                    { role_id: role2.id, assignment_scope: 'specified_groups', groups: [], workspace_ids: [workspace2.display_id] }
                  ]
                end

                let(:role_hash8) do
                  [
                    { role_id: role1.id, assignment_scope: 'specified_groups', groups: [group3.id], workspace_ids: [Workspace::PRIMARY_WORKSPACE_DISPLAY_ID] },
                    { role_id: role2.id, assignment_scope: 'specified_groups', groups: [group1.id], workspace_ids: [workspace1.display_id] }
                  ]
                end

                let(:role_hash9) do
                  [
                    { role_id: role1.id, assignment_scope: 'specified_groups', groups: [group1.id], workspace_ids: [Workspace::PRIMARY_WORKSPACE_DISPLAY_ID] },
                    { role_id: role2.id, assignment_scope: 'specified_groups', groups: [group3.id], workspace_ids: [workspace1.display_id] }
                  ]
                end

                it 'should throw error when specified_groups assignment_scope is passed without group ids' do
                  post :create, params: construct_params({}, { first_name: Faker::Name.name, last_name: Faker::Name.name, job_title: Faker::Name.name, email: Faker::Internet.email, time_zone: 'Chennai', member_of: [group1.id, group3.id], roles: role_hash7, workspace_ids: [workspace1.display_id, workspace2.display_id] })[:params], format: :json
                  expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                  expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => '{message: :blank, nested_field: :groups}', 'code' => 'invalid_value')
                end

                it 'should throw error when specified_groups assignment_scope is passed with incorrect group ids' do
                  post :create, params: construct_params({}, { first_name: Faker::Name.name, last_name: Faker::Name.name, job_title: Faker::Name.name, email: Faker::Internet.email, time_zone: 'Chennai', member_of: [group1.id, group3.id], roles: role_hash8, workspace_ids: [workspace1.display_id] })[:params], format: :json
                  expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                  expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => "There are no records matching the ids: '#{group3.id}'", 'code' => 'invalid_value', 'nested_field' => 'roles.groups')
                end

                it 'should create agent when specified_groups assignment_scope is passed with correct group ids' do
                  post :create, params: construct_params({}, { first_name: Faker::Name.name, last_name: Faker::Name.name, job_title: Faker::Name.name, email: Faker::Internet.email, time_zone: 'Chennai', member_of: [group1.id, group3.id], roles: role_hash9, workspace_ids: [workspace1.display_id] })[:params], format: :json
                  expect(response).to(have_http_status(:created), http_status_hint(response, :created))
                  expect(parsed_response['agent']['member_of']).to include(group1.id, group3.id)
                  expect(parsed_response['agent']['role_ids']).to eq([role1.id, role2.id])
                  expect(parsed_response['agent']['roles'][0]['assignment_scope']).to eq('specified_groups')
                  expect(parsed_response['agent']['roles'][1]['assignment_scope']).to eq('specified_groups')
                  expect(parsed_response['agent']['workspace_ids']).to include(Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, workspace1.display_id)
                end

                it 'should throw error when specified_groups assignment_scope is passed with missing group ids in member_of' do
                  post :create, params: construct_params({}, { first_name: Faker::Name.name, last_name: Faker::Name.name, job_title: Faker::Name.name, email: Faker::Internet.email, time_zone: 'Chennai', member_of: [group1.id], roles: role_hash9, workspace_ids: [workspace1.display_id] })[:params], format: :json
                  expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                  expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => 'Cannot assign roles to groups the agent is not a member of', 'code' => 'invalid_value', 'nested_field' => 'roles.groups')
                end
              end
            end
          end
        end
      end
    end

    context '#public update agent' do
      let(:workspace1) { create_workspace(primary: false, name: Faker::Name.name) }
      let(:workspace2) { create_workspace(primary: false, name: Faker::Name.name) }
      let(:workspace3) { create_workspace(primary: false, name: Faker::Name.name) }
      let(:workspace4) { create_workspace(primary: false, name: Faker::Name.name) }
      let(:admin_role) do
        create_role(privilege_list: %w[admin_tasks], role_type: Role::ROLE_TYPES[:admin])
      end
      let(:agent_role) do
        create_role(privilege_list: %w[manage_tickets], role_type: Role::ROLE_TYPES[:data])
      end
      let(:agent_role2) do
        create_role(privilege_list: %w[edit_ticket_properties], role_type: Role::ROLE_TYPES[:data])
      end
      let(:role_hash) do
        {
          role_id: agent_role.id,
          assignment_scope: 'entire_helpdesk'
        }
      end
      let(:role_hash2) do
        {
          role_id: agent_role2.id,
          assignment_scope: 'entire_helpdesk'
        }
      end
      let(:group_primary) { create_group(@account, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID) }
      let(:group_primary2) { create_group(@account, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID) }
      let(:group1) { create_group(@account, workspace_id: workspace1.display_id) }
      let(:group2) { create_group(@account, workspace_id: workspace2.display_id) }
      let(:group3) { create_group(@account, workspace_id: workspace3.display_id) }
      let(:group4) { create_group(@account, workspace_id: workspace4.display_id) }

      context 'when msp_client_acl is enabled' do
        before do
          @account.enable_msp_client_acl!
        end

        after do
          @account.clear_msp_client_acl!
        end
        
        context 'when agent does not have any groups' do
          context 'when agent does not have any roles' do
            let!(:user) { add_agent(@account) }
            before do
              user.user_roles.find_by(workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID).destroy
              user.workspace_privileges.find_by(workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID).destroy
            end

            context 'when primary workspace group is passed' do
              let(:params) do
                {
                  id: user.id,
                  member_of: [group_primary.id]
                }
              end

              it 'updates the agent' do
                put :update, params: params, format: :json
                expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                expect(parsed_response['agent']['member_of']).to include(group_primary.id)
                expect(parsed_response['agent']['observer_of']).to be_empty
                expect(parsed_response['agent']['workspace_ids']).to include(Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
              end
            end

            context 'when non-primary workspace group is passed' do
              let(:params1) do
                {
                  id: user.id,
                  member_of: [group1.id]
                }
              end

              let(:params2) do
                {
                  id: user.id,
                  member_of: [group1.id],
                  workspace_ids: [workspace1.display_id]
                }
              end

              it 'throws error when non-primary workspace group is passed without workspace_ids' do
                put :update, params: params1, format: :json
                expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                expect(parsed_response['errors'][0]).to include('field' => 'member_of', 'message' => "Agent not part of the workspace #{workspace1.display_id}", 'code' => 'invalid_value', 'nested_field' => 'member_of.workspaces')
              end

              it 'updates the agent when group is passed with workspace_ids' do
                put :update, params: params2, format: :json
                expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                expect(parsed_response['agent']['member_of']).to include(group1.id)
                expect(parsed_response['agent']['observer_of']).to be_empty
                expect(parsed_response['agent']['workspace_ids']).to include(workspace1.display_id)
              end
            end

            context 'when role is passed' do
              let(:params) do
                {
                  id: user.id,
                  roles: [role_hash]
                }
              end

              context 'when workspace_ids is not passed' do
                context 'when workspace_id or workspace_ids are not passed in role hash' do
                  it 'renders error' do
                    put :update, params: params, format: :json
                    expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                    expect(parsed_response['agent']['role_ids']).to include(agent_role.id)
                    expect(parsed_response['agent']['member_of']).to be_empty
                    expect(parsed_response['agent']['observer_of']).to be_empty
                    expect(parsed_response['agent']['workspace_ids']).to include(Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
                  end

                  context 'and workspace_ids is blank' do
                    let(:params1) do
                      {
                        id: user.id,
                        roles: [role_hash],
                        workspace_ids: []
                      }
                    end
  
                    it 'throws error' do
                      put :update, params: params1, format: :json
                      expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                      expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => "Agent not part of the workspaces [#{Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}]", 'code' => 'invalid_value', 'nested_field' => 'roles.workspaces')
                    end
                  end
                end

                context 'when workspace_id is passed in role hash' do
                  context 'when primary workspace_id is passed in role hash' do
                    before do
                      role_hash[:workspace_id] = Workspace::PRIMARY_WORKSPACE_DISPLAY_ID
                    end
  
                    it 'updates the agent' do
                      put :update, params: params, format: :json
                      expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                      expect(parsed_response['agent']['role_ids']).to include(agent_role.id)
                      expect(parsed_response['agent']['member_of']).to be_empty
                      expect(parsed_response['agent']['observer_of']).to be_empty
                      expect(parsed_response['agent']['workspace_ids']).to include(Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
                    end
                  end
  
                  context 'when non-primary workspace_id is passed in role hash' do
                    before do
                      role_hash[:workspace_id] = workspace1.display_id
                    end
  
                    it 'throws error' do
                      put :update, params: params, format: :json
                      expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                      expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => "Agent not part of the workspaces [#{workspace1.display_id}]", 'code' => 'invalid_value', 'nested_field' => 'roles.workspaces')
                    end
                  end
                end

                context 'when workspace_ids is passed in role hash' do
                  context 'when primary workspace_ids is passed in role hash' do
                    before do
                      role_hash[:workspace_ids] = [Workspace::PRIMARY_WORKSPACE_DISPLAY_ID]
                    end
  
                    it 'updates the agent' do
                      put :update, params: params, format: :json
                      expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                      expect(parsed_response['agent']['role_ids']).to include(agent_role.id)
                      expect(parsed_response['agent']['member_of']).to be_empty
                      expect(parsed_response['agent']['observer_of']).to be_empty
                      expect(parsed_response['agent']['workspace_ids']).to include(Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
                    end
                  end
  
                  context 'when non-primary workspace_ids is passed in role hash' do
                    before do
                      role_hash[:workspace_ids] = [workspace1.display_id]
                    end
  
                    it 'throws error' do
                      put :update, params: params, format: :json
                      expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                      expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => "Agent not part of the workspaces [#{workspace1.display_id}]", 'code' => 'invalid_value', 'nested_field' => 'roles.workspaces')
                    end
  
                    context 'when multiple workspace ids are passed' do
                      before do
                        role_hash[:workspace_ids] = [workspace1.display_id, workspace2.display_id]
                      end
  
                      it 'throws error' do
                        put :update, params: params, format: :json
                        expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                        expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => "Roles cannot be assigned to multiple workspaces simultaneously. Invalid role_ids: [#{role_hash[:role_id]}]", 'code' => 'invalid_value', 'nested_field' => 'roles.workspace_ids')
                      end
                    end
                  end
                end

                context 'when both workspace_id and workspace_ids are passed in role hash' do
                  before do
                    role_hash[:workspace_id] = workspace1.display_id
                    role_hash[:workspace_ids] = [workspace1.display_id]
                  end

                  it 'throws error' do
                    put :update, params: params, format: :json
                    expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                    expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => 'Request must contain either workspace_id or workspace_ids', 'code' => 'invalid_value')
                  end
                end
              end

              context 'when workspace_ids is passed' do
                context 'when workspace_id is passed in role hash' do
                  before do
                    role_hash[:workspace_id] = workspace1.display_id
                    params[:workspace_ids] = [workspace1.display_id]
                  end

                  it 'updates the agent' do
                    put :update, params: params, format: :json
                    expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                    expect(parsed_response['agent']['role_ids']).to include(agent_role.id)
                    expect(parsed_response['agent']['member_of']).to be_empty
                    expect(parsed_response['agent']['observer_of']).to be_empty
                    expect(parsed_response['agent']['workspace_ids']).to include(workspace1.display_id)
                  end
                end

                context 'when workspace_ids is passed in role hash' do
                  before do
                    role_hash[:workspace_ids] = [workspace1.display_id]
                    params[:workspace_ids] = [workspace1.display_id]
                  end

                  it 'updates the agent' do
                    put :update, params: params, format: :json
                    expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                    expect(parsed_response['agent']['role_ids']).to include(agent_role.id)
                    expect(parsed_response['agent']['member_of']).to be_empty
                    expect(parsed_response['agent']['observer_of']).to be_empty
                    expect(parsed_response['agent']['workspace_ids']).to include(workspace1.display_id)
                  end

                  context 'when multiple workspace ids are passed' do
                    before do
                      role_hash[:workspace_ids] = [workspace1.display_id, workspace2.display_id]
                      params[:workspace_ids] = [workspace1.display_id, workspace2.display_id]
                    end

                    it 'throws error' do
                      put :update, params: params, format: :json
                      expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                      expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => "Roles cannot be assigned to multiple workspaces simultaneously. Invalid role_ids: [#{role_hash[:role_id]}]", 'code' => 'invalid_value', 'nested_field' => 'roles.workspace_ids')
                    end
                  end
                end
              end
            end

            context 'when multiple roles are passed' do
              let(:params) do
                {
                  id: user.id,
                  roles: [role_hash, role_hash2]
                }
              end

              context 'when workspace_ids is not passed' do
                context 'when workspace_id is passed in role hash' do
                  context 'when primary workspace_id is passed in role hash' do
                    before do
                      role_hash[:workspace_id] = Workspace::PRIMARY_WORKSPACE_DISPLAY_ID
                      role_hash2[:workspace_id] = Workspace::PRIMARY_WORKSPACE_DISPLAY_ID
                    end
  
                    it 'updates the agent' do
                      put :update, params: params, format: :json
                      expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                      expect(parsed_response['agent']['role_ids']).to include(agent_role.id, agent_role2.id)
                      expect(parsed_response['agent']['member_of']).to be_empty
                      expect(parsed_response['agent']['observer_of']).to be_empty
                      expect(parsed_response['agent']['workspace_ids']).to include(Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
                    end
                  end
  
                  context 'when non-primary workspace_id is passed in role hash' do
                    before do
                      role_hash[:workspace_id] = workspace1.display_id
                      role_hash2[:workspace_id] = workspace2.display_id
                    end
  
                    it 'throws error' do
                      put :update, params: params, format: :json
                      expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                      expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => "Agent not part of the workspaces [#{workspace1.display_id}]", 'code' => 'invalid_value', 'nested_field' => 'roles.workspaces')
                    end
                  end
                end

                context 'when workspace_ids is passed in role hash' do
                  context 'when primary workspace_ids is passed in role hash' do
                    before do
                      role_hash[:workspace_ids] = [Workspace::PRIMARY_WORKSPACE_DISPLAY_ID]
                      role_hash2[:workspace_ids] = [Workspace::PRIMARY_WORKSPACE_DISPLAY_ID]
                    end
  
                    it 'updates the agent' do
                      put :update, params: params, format: :json
                      expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                      expect(parsed_response['agent']['role_ids']).to include(agent_role.id, agent_role2.id)
                      expect(parsed_response['agent']['member_of']).to be_empty
                      expect(parsed_response['agent']['observer_of']).to be_empty
                      expect(parsed_response['agent']['workspace_ids']).to include(Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
                    end
                  end
  
                  context 'when non-primary workspace_ids is passed in role hash' do
                    before do
                      role_hash[:workspace_ids] = [workspace1.display_id]
                      role_hash2[:workspace_ids] = [workspace2.display_id]
                    end
  
                    it 'throws error' do
                      put :update, params: params, format: :json
                      expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                      expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => "Agent not part of the workspaces [#{workspace1.display_id}]", 'code' => 'invalid_value', 'nested_field' => 'roles.workspaces')
                    end
  
                    context 'when multiple workspace ids are passed' do
                      before do
                        role_hash[:workspace_ids] = [workspace1.display_id, workspace2.display_id]
                        role_hash2[:workspace_ids] = [workspace3.display_id, workspace4.display_id]
                      end
  
                      it 'throws error' do
                        put :update, params: params, format: :json
                        expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                        expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => "Roles cannot be assigned to multiple workspaces simultaneously. Invalid role_ids: [#{role_hash[:role_id]}]", 'code' => 'invalid_value', 'nested_field' => 'roles.workspace_ids')
                      end
                    end
                  end
                end
              end

              context 'when workspace_ids is passed' do
                context 'when workspace_id is passed in role hash' do
                  before do
                    role_hash[:workspace_id] = workspace1.display_id
                    role_hash2[:workspace_id] = workspace2.display_id
                    params[:workspace_ids] = [workspace1.display_id, workspace2.display_id]
                  end

                  it 'updates the agent' do
                    put :update, params: params, format: :json
                    expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                    expect(parsed_response['agent']['role_ids']).to include(agent_role.id, agent_role2.id)
                    expect(parsed_response['agent']['member_of']).to be_empty
                    expect(parsed_response['agent']['observer_of']).to be_empty
                    expect(parsed_response['agent']['workspace_ids']).to include(workspace1.display_id, workspace2.display_id)
                  end
                end

                context 'when workspace_ids is passed in role hash' do
                  before do
                    role_hash[:workspace_ids] = [workspace1.display_id]
                    role_hash2[:workspace_ids] = [workspace2.display_id]
                    params[:workspace_ids] = [workspace1.display_id, workspace2.display_id]
                  end

                  it 'updates the agent' do
                    put :update, params: params, format: :json
                    expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                    expect(parsed_response['agent']['role_ids']).to include(agent_role.id, agent_role2.id)
                    expect(parsed_response['agent']['member_of']).to be_empty
                    expect(parsed_response['agent']['observer_of']).to be_empty
                    expect(parsed_response['agent']['workspace_ids']).to include(workspace1.display_id, workspace2.display_id)
                  end

                  context 'when multiple workspace ids are passed' do
                    before do
                      role_hash[:workspace_ids] = [workspace1.display_id, workspace2.display_id]
                      role_hash2[:workspace_ids] = [workspace3.display_id, workspace4.display_id]
                      params[:workspace_ids] = [workspace1.display_id, workspace2.display_id, workspace3.display_id, workspace4.display_id]
                    end

                    it 'throws error' do
                      put :update, params: params, format: :json
                      expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                      expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => "Roles cannot be assigned to multiple workspaces simultaneously. Invalid role_ids: [#{role_hash[:role_id]}]", 'code' => 'invalid_value', 'nested_field' => 'roles.workspace_ids')
                    end
                  end
                end
              end
            end

            context 'when group and roles are passed' do
              let(:params) do
                {
                  id: user.id,
                  member_of: [group1.id, group2.id],
                  observer_of: [group3.id],
                  roles: [role_hash, role_hash2]
                }
              end

              context 'when workspace_ids is not passed' do
                let(:params) do
                  {
                    id: user.id,
                    member_of: [group_primary.id],
                    observer_of: [group_primary2.id],
                    roles: [role_hash, role_hash2]
                  }
                end

                context 'when workspace_id is passed in role hash' do
                  context 'when primary workspace id is passed' do
                    before do
                      role_hash[:workspace_id] = Workspace::PRIMARY_WORKSPACE_DISPLAY_ID
                      role_hash2[:workspace_id] = Workspace::PRIMARY_WORKSPACE_DISPLAY_ID
                    end

                    it 'updates the agent' do
                      put :update, params: params, format: :json
                      expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                      expect(parsed_response['agent']['member_of']).to eq([group_primary.id])
                      expect(parsed_response['agent']['observer_of']).to eq([group_primary2.id])
                      expect(parsed_response['agent']['role_ids']).to include(agent_role.id, agent_role2.id)
                      expect(parsed_response['agent']['workspace_ids']).to include(Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
                    end
                  end

                  context 'when non-primary workspace id is passed' do
                    before do
                      role_hash[:workspace_id] = workspace1.display_id
                      role_hash2[:workspace_id] = workspace2.display_id
                    end

                    it 'throws error' do
                      put :update, params: params, format: :json
                      expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                      expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => "Agent not part of the workspaces [#{workspace1.display_id}]", 'code' => 'invalid_value', 'nested_field' => 'roles.workspaces')
                    end
                  end
                end

                context 'when workspace_ids is passed in role hash' do
                  context 'when primary workspace ids is passed' do
                    before do
                      role_hash[:workspace_ids] = [Workspace::PRIMARY_WORKSPACE_DISPLAY_ID]
                      role_hash2[:workspace_ids] = [Workspace::PRIMARY_WORKSPACE_DISPLAY_ID]
                    end
  
                    it 'updates the agent' do
                      put :update, params: params, format: :json
                      expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                      expect(parsed_response['agent']['member_of']).to eq([group_primary.id])
                      expect(parsed_response['agent']['observer_of']).to eq([group_primary2.id])
                      expect(parsed_response['agent']['role_ids']).to include(agent_role.id, agent_role2.id)
                      expect(parsed_response['agent']['workspace_ids']).to include(Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
                    end
                  end

                  context 'when non-primary workspace ids is passed' do
                    before do
                      role_hash[:workspace_ids] = [workspace1.display_id]
                      role_hash2[:workspace_ids] = [workspace2.display_id]
                    end

                    it 'throws error' do
                      put :update, params: params, format: :json
                      expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                      expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => "Agent not part of the workspaces [#{workspace1.display_id}]", 'code' => 'invalid_value', 'nested_field' => 'roles.workspaces')
                    end
                  end
                end
              end

              context 'when workspace_ids is passed' do
                context 'when workspace_id is passed in role hash' do
                  context 'when primary workspace id is passed' do
                    let(:params) do
                      {
                        id: user.id,
                        member_of: [group_primary.id],
                        observer_of: [group_primary2.id],
                        roles: [role_hash, role_hash2],
                        workspace_ids: [Workspace::PRIMARY_WORKSPACE_DISPLAY_ID]
                      }
                    end

                    before do
                      role_hash[:workspace_id] = Workspace::PRIMARY_WORKSPACE_DISPLAY_ID
                      role_hash2[:workspace_id] = Workspace::PRIMARY_WORKSPACE_DISPLAY_ID
                    end
  
                    it 'updates the agent' do
                      put :update, params: params, format: :json
                      expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                      expect(parsed_response['agent']['member_of']).to eq([group_primary.id])
                      expect(parsed_response['agent']['observer_of']).to eq([group_primary2.id])
                      expect(parsed_response['agent']['role_ids']).to include(agent_role.id, agent_role2.id)
                      expect(parsed_response['agent']['workspace_ids']).to include(Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
                    end
  
                    context 'when assignment_scope is member_groups' do
                      before do
                        role_hash[:assignment_scope] = 'member_groups'
                        role_hash2[:assignment_scope] = 'member_groups'
                      end
  
                      it 'updates the agent' do
                        put :update, params: params, format: :json
                        expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                        expect(parsed_response['agent']['member_of']).to eq([group_primary.id])
                        expect(parsed_response['agent']['observer_of']).to eq([group_primary2.id])
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'member_groups', 'groups' => [] })
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'member_groups', 'groups' => [] })
                        expect(parsed_response['agent']['workspace_ids']).to include(Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
                      end
                    end
  
                    context 'when assignment_scope is specified_groups' do
                      before do
                        role_hash[:assignment_scope] = 'specified_groups'
                        role_hash2[:assignment_scope] = 'specified_groups'
                      end
  
                      context 'when groups are not passed' do
                        it 'renders error' do
                          put :update, params: params, format: :json
                          expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                          expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => '{message: :groups_mandatory_for_assignment_scope, code: :missing_field, nested_field: :groups}', 'code' => 'invalid_value')
                        end
                      end
  
                      context 'when groups are passed' do
                        context 'when groups are empty' do
                          before do
                            role_hash[:groups] = []
                            role_hash2[:groups] = []
                          end
  
                          it 'renders error' do
                            put :update, params: params, format: :json
                            expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                            expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => '{message: :blank, nested_field: :groups}', 'code' => 'invalid_value')
                          end
                        end
  
                        context 'when groups are not empty' do
                          before do
                            role_hash[:groups] = [group_primary.id, group_primary2.id]
                            role_hash2[:groups] = [group_primary2.id]
                          end
  
                          it 'updates the agent' do
                            put :update, params: params, format: :json
                            expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                            expect(parsed_response['agent']['member_of']).to eq([group_primary.id])
                            expect(parsed_response['agent']['observer_of']).to eq([group_primary2.id])
                            expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'specified_groups', 'groups' => [group_primary.id, group_primary2.id] })
                            expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'specified_groups', 'groups' => [group_primary2.id] })
                            expect(parsed_response['agent']['workspace_ids']).to include(Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
                          end
  
                          context 'when member_of does not contain the groups' do
                            before do
                              params[:member_of] = [group_primary.id]
                              params[:observer_of] = []
                              role_hash[:groups] = [group_primary.id, group_primary2.id]
                              role_hash2[:groups] = [group_primary2.id]
                            end
  
                            it 'renders error' do
                              put :update, params: params, format: :json
                              expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                              expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => 'Cannot assign roles to groups the agent is not a member of', 'code' => 'invalid_value', 'nested_field' => 'roles.groups')
                            end
                          end
  
                          context 'when admin role is passed' do
                            before do
                              role_hash[:role_id] = admin_role.id
                            end
  
                            it 'renders error' do
                              put :update, params: params, format: :json
                              expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                              expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => 'Admin roles can only have assignment scope as entire_helpdesk.', 'code' => 'invalid_value', 'nested_field' => 'roles.role_id')
                            end
                          end
  
                          context 'when invalid group id is passed' do
                            let(:invalid_group_id) { Faker::Number.number }
  
                            before do
                              role_hash[:groups] = [invalid_group_id]
                              role_hash2[:groups] = [invalid_group_id]
                            end
  
                            it 'renders error' do
                              put :update, params: params, format: :json
                              expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                              expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => "There are no records matching the ids: '#{invalid_group_id}'", 'code' => 'invalid_value', 'nested_field' => 'roles.groups')
                            end
                          end
                        end
                      end
                    end
                  end

                  context 'when non-primary workspace id is passed' do
                    before do
                      role_hash[:workspace_id] = workspace1.display_id
                      role_hash2[:workspace_id] = workspace2.display_id
                      params[:workspace_ids] = [workspace1.display_id, workspace2.display_id, workspace3.display_id]
                    end
  
                    it 'updates the agent' do
                      put :update, params: params, format: :json
                      expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                      expect(parsed_response['agent']['member_of']).to eq([group1.id, group2.id])
                      expect(parsed_response['agent']['observer_of']).to eq([group3.id])
                      expect(parsed_response['agent']['role_ids']).to include(agent_role.id, agent_role2.id)
                      expect(parsed_response['agent']['workspace_ids']).to include(workspace1.display_id, workspace2.display_id)
                    end
  
                    context 'when assignment_scope is member_groups' do
                      before do
                        role_hash[:assignment_scope] = 'member_groups'
                        role_hash2[:assignment_scope] = 'member_groups'
                      end
  
                      it 'updates the agent' do
                        put :update, params: params, format: :json
                        expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                        expect(parsed_response['agent']['member_of']).to eq([group1.id, group2.id])
                        expect(parsed_response['agent']['observer_of']).to eq([group3.id])
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'member_groups', 'groups' => [], "workspace_id" => workspace1.display_id })
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'member_groups', 'groups' => [], "workspace_id" => workspace2.display_id })
                        expect(parsed_response['agent']['workspace_ids']).to include(workspace1.display_id, workspace2.display_id)
                      end
                    end
  
                    context 'when assignment_scope is specified_groups' do
                      before do
                        role_hash[:assignment_scope] = 'specified_groups'
                        role_hash2[:assignment_scope] = 'specified_groups'
                      end
  
                      context 'when groups are not passed' do
                        it 'renders error' do
                          put :update, params: params, format: :json
                          expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                          expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => '{message: :groups_mandatory_for_assignment_scope, code: :missing_field, nested_field: :groups}', 'code' => 'invalid_value')
                        end
                      end
  
                      context 'when groups are passed' do
                        context 'when groups are empty' do
                          before do
                            role_hash[:groups] = []
                            role_hash2[:groups] = []
                          end
  
                          it 'renders error' do
                            put :update, params: params, format: :json
                            expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                            expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => '{message: :blank, nested_field: :groups}', 'code' => 'invalid_value')
                          end
                        end
  
                        context 'when groups are not empty' do
                          before do
                            role_hash[:groups] = [group1.id]
                            role_hash2[:groups] = [group2.id]
                          end
  
                          it 'updates the agent' do
                            put :update, params: params, format: :json
                            expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                            expect(parsed_response['agent']['member_of']).to eq([group1.id, group2.id])
                            expect(parsed_response['agent']['observer_of']).to eq([group3.id])
                            expect(parsed_response['agent']['roles']).to include(a_hash_including({ 'role_id' => agent_role.id, 'assignment_scope' => 'specified_groups', 'groups' => [group1.id] }))
                            expect(parsed_response['agent']['roles']).to include(a_hash_including({ 'role_id' => agent_role2.id, 'assignment_scope' => 'specified_groups', 'groups' => [group2.id] }))
                            expect(parsed_response['agent']['workspace_ids']).to include(workspace1.display_id, workspace2.display_id)
                          end
  
                          context 'when member_of does not contain the groups' do
                            before do
                              params[:member_of] = [group1.id]
                              role_hash[:groups] = [group1.id]
                              role_hash2[:groups] = [group2.id]
                            end
  
                            it 'renders error' do
                              put :update, params: params, format: :json
                              expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                              expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => "Cannot assign roles to groups the agent is not a member of", 'code' => 'invalid_value', 'nested_field' => 'roles.groups')
                            end
                          end
  
                          context 'when admin role is passed' do
                            before do
                              role_hash[:role_id] = admin_role.id
                            end
  
                            it 'renders error' do
                              put :update, params: params, format: :json
                              expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                              expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => 'Roles with the "Play God" permission can only be granted account-wide.', 'code' => 'invalid_value', 'nested_field' => 'roles.role_id')
                            end
                          end
  
                          context 'when invalid group id is passed' do
                            let(:invalid_group_id) { Faker::Number.number }
  
                            before do
                              role_hash[:groups] = [invalid_group_id]
                              role_hash2[:groups] = [invalid_group_id]
                            end
  
                            it 'renders error' do
                              put :update, params: params, format: :json
                              expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                              expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => "There are no records matching the ids: '#{invalid_group_id}'", 'code' => 'invalid_value', 'nested_field' => 'roles.groups')
                            end
                          end
                        end
                      end
                    end
                  end
                end

                context 'when workspace_ids is passed in role hash' do
                  context 'when primary workspace ids is passed' do
                    let(:params) do
                      {
                        id: user.id,
                        member_of: [group_primary.id],
                        observer_of: [group_primary2.id],
                        roles: [role_hash, role_hash2],
                        workspace_ids: [Workspace::PRIMARY_WORKSPACE_DISPLAY_ID]
                      }
                    end
                    
                    before do
                      role_hash[:workspace_ids] = [Workspace::PRIMARY_WORKSPACE_DISPLAY_ID]
                      role_hash2[:workspace_ids] = [Workspace::PRIMARY_WORKSPACE_DISPLAY_ID]
                      params[:workspace_ids] = [Workspace::PRIMARY_WORKSPACE_DISPLAY_ID]
                    end

                    it 'updates the agent' do
                      put :update, params: params, format: :json
                      expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                      expect(parsed_response['agent']['member_of']).to eq([group_primary.id])
                      expect(parsed_response['agent']['observer_of']).to eq([group_primary2.id])
                      expect(parsed_response['agent']['role_ids']).to include(agent_role.id, agent_role2.id)
                      expect(parsed_response['agent']['workspace_ids']).to include(Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
                    end

                    context 'when assignment_scope is member_groups' do
                      before do
                        role_hash[:assignment_scope] = 'member_groups'
                        role_hash2[:assignment_scope] = 'member_groups'
                      end

                      it 'updates the agent' do
                        put :update, params: params, format: :json
                        expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                        expect(parsed_response['agent']['member_of']).to eq([group_primary.id])
                        expect(parsed_response['agent']['observer_of']).to eq([group_primary2.id])
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'member_groups', 'groups' => [] })
                        expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'member_groups', 'groups' => [] })
                        expect(parsed_response['agent']['workspace_ids']).to include(Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
                      end
                    end

                    context 'when assignment_scope is specified_groups' do
                      before do
                        role_hash[:assignment_scope] = 'specified_groups'
                        role_hash2[:assignment_scope] = 'specified_groups'
                      end

                      context 'when groups are not passed' do
                        it 'renders error' do
                          put :update, params: params, format: :json
                          expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                          expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => '{message: :groups_mandatory_for_assignment_scope, code: :missing_field, nested_field: :groups}', 'code' => 'invalid_value')
                        end
                      end

                      context 'when groups are passed' do
                        context 'when groups are empty' do
                          before do
                            role_hash[:groups] = []
                            role_hash2[:groups] = []
                          end

                          it 'renders error' do
                            put :update, params: params, format: :json
                            expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                            expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => '{message: :blank, nested_field: :groups}', 'code' => 'invalid_value')
                          end
                        end

                        context 'when groups are not empty' do
                          before do
                            role_hash[:groups] = [group_primary.id]
                            role_hash2[:groups] = [group_primary2.id]
                          end

                          it 'updates the agent' do
                            put :update, params: params, format: :json
                            expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                            expect(parsed_response['agent']['member_of']).to eq([group_primary.id])
                            expect(parsed_response['agent']['observer_of']).to eq([group_primary2.id])
                            expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role.id, 'assignment_scope' => 'specified_groups', 'groups' => [group_primary.id] })
                            expect(parsed_response['agent']['roles']).to include({ 'role_id' => agent_role2.id, 'assignment_scope' => 'specified_groups', 'groups' => [group_primary2.id] })
                            expect(parsed_response['agent']['workspace_ids']).to include(Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
                          end

                          context 'when member_of does not contain the groups' do
                            before do
                              params[:member_of] = [group_primary.id]
                              params[:observer_of] = []
                            end

                            it 'renders error' do
                              put :update, params: params, format: :json
                              expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                              expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => "Cannot assign roles to groups the agent is not a member of", 'code' => 'invalid_value', 'nested_field' => 'roles.groups')
                            end
                          end

                          context 'when admin role is passed' do
                            before do
                              role_hash[:role_id] = admin_role.id
                            end

                            it 'renders error' do
                              put :update, params: params, format: :json
                              expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                              expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => 'Admin roles can only have assignment scope as entire_helpdesk.', 'code' => 'invalid_value', 'nested_field' => 'roles.role_id')
                            end
                          end

                          context 'when invalid group id is passed' do
                            let(:invalid_group_id) { Faker::Number.number }

                            before do
                              role_hash[:groups] = [invalid_group_id]
                              role_hash2[:groups] = [invalid_group_id]
                            end

                            it 'renders error' do
                              put :update, params: params, format: :json
                              expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                              expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => "There are no records matching the ids: '#{invalid_group_id}'", 'code' => 'invalid_value', 'nested_field' => 'roles.groups')
                            end
                          end
                        end
                      end
                    end
                  end

                  context 'when non-primary workspace ids is passed' do
                    before do
                      role_hash[:workspace_ids] = [workspace1.display_id]
                      role_hash2[:workspace_ids] = [workspace2.display_id]
                      params[:workspace_ids] = [workspace1.display_id, workspace2.display_id, workspace3.display_id]
                    end

                    it 'updates the agent' do
                      put :update, params: params, format: :json
                      expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                      expect(parsed_response['agent']['member_of']).to eq([group1.id, group2.id])
                      expect(parsed_response['agent']['observer_of']).to eq([group3.id])
                      expect(parsed_response['agent']['roles']).to include(a_hash_including({ 'role_id' => agent_role.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], "workspace_id" => workspace1.display_id }))
                      expect(parsed_response['agent']['roles']).to include(a_hash_including({ 'role_id' => agent_role2.id, 'assignment_scope' => 'entire_helpdesk', 'groups' => [], "workspace_id" => workspace2.display_id }))
                      expect(parsed_response['agent']['workspace_ids']).to include(workspace1.display_id, workspace2.display_id)
                    end

                    context 'when assignment_scope is member_groups' do
                      before do
                        role_hash[:assignment_scope] = 'member_groups'
                        role_hash2[:assignment_scope] = 'member_groups'
                      end

                      it 'updates the agent' do
                        put :update, params: params, format: :json
                        expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                        expect(parsed_response['agent']['member_of']).to eq([group1.id, group2.id])
                        expect(parsed_response['agent']['observer_of']).to eq([group3.id])
                        expect(parsed_response['agent']['roles']).to include(a_hash_including({ 'role_id' => agent_role.id, 'assignment_scope' => 'member_groups', 'groups' => [], "workspace_id" => workspace1.display_id }))
                        expect(parsed_response['agent']['roles']).to include(a_hash_including({ 'role_id' => agent_role2.id, 'assignment_scope' => 'member_groups', 'groups' => [], "workspace_id" => workspace2.display_id }))
                        expect(parsed_response['agent']['workspace_ids']).to include(workspace1.display_id, workspace2.display_id)
                      end
                    end

                    context 'when assignment_scope is specified_groups' do
                      before do
                        role_hash[:assignment_scope] = 'specified_groups'
                        role_hash2[:assignment_scope] = 'specified_groups'
                      end

                      context 'when groups are not passed' do
                        it 'renders error' do
                          put :update, params: params, format: :json
                          expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                          expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => '{message: :groups_mandatory_for_assignment_scope, code: :missing_field, nested_field: :groups}', 'code' => 'invalid_value')
                        end
                      end

                      context 'when groups are passed' do
                        context 'when groups are empty' do
                          before do
                            role_hash[:groups] = []
                            role_hash2[:groups] = []
                          end

                          it 'renders error' do
                            put :update, params: params, format: :json
                            expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                            expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => '{message: :blank, nested_field: :groups}', 'code' => 'invalid_value')
                          end
                        end

                        context 'when groups are not empty' do
                          before do
                            role_hash[:groups] = [group1.id]
                            role_hash2[:groups] = [group2.id]
                          end

                          it 'updates the agent' do
                            put :update, params: params, format: :json
                            expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
                            expect(parsed_response['agent']['member_of']).to eq([group1.id, group2.id])
                            expect(parsed_response['agent']['observer_of']).to eq([group3.id])
                            expect(parsed_response['agent']['roles']).to include(a_hash_including({ 'role_id' => agent_role.id, 'assignment_scope' => 'specified_groups', 'groups' => [group1.id] }))
                            expect(parsed_response['agent']['roles']).to include(a_hash_including({ 'role_id' => agent_role2.id, 'assignment_scope' => 'specified_groups', 'groups' => [group2.id] }))
                            expect(parsed_response['agent']['workspace_ids']).to include(workspace1.display_id, workspace2.display_id)
                          end

                          context 'when member_of does not contain the groups' do
                            before do
                              params[:member_of] = [group1.id]
                              params[:observer_of] = []
                            end

                            it 'renders error' do
                              put :update, params: params, format: :json
                              expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                              expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => "Cannot assign roles to groups the agent is not a member of", 'code' => 'invalid_value', 'nested_field' => 'roles.groups')
                            end
                          end

                          context 'when admin role is passed' do
                            before do
                              role_hash[:role_id] = admin_role.id
                            end

                            it 'renders error' do
                              put :update, params: params, format: :json
                              expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                              expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => 'Roles with the "Play God" permission can only be granted account-wide.', 'code' => 'invalid_value', 'nested_field' => 'roles.role_id')
                            end
                          end

                          context 'when invalid group id is passed' do
                            let(:invalid_group_id) { Faker::Number.number }

                            before do
                              role_hash[:groups] = [invalid_group_id]
                              role_hash2[:groups] = [invalid_group_id]
                            end

                            it 'renders error' do
                              put :update, params: params, format: :json
                              expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                              expect(parsed_response['errors'][0]).to include('field' => 'roles', 'message' => "There are no records matching the ids: '#{invalid_group_id}'", 'code' => 'invalid_value', 'nested_field' => 'roles.groups')
                            end
                          end
                        end
                      end
                    end
                  end

                  context 'when multiple workspace ids are passed' do
                    before do
                      role_hash[:workspace_ids] = [workspace1.display_id, workspace2.display_id]
                      role_hash2[:workspace_ids] = [workspace3.display_id, workspace4.display_id]
                      params[:workspace_ids] = [workspace1.display_id, workspace2.display_id, workspace3.display_id, workspace4.display_id]
                    end

                    it 'throws error' do
                      put :update, params: params, format: :json
                      expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                      expect(parsed_response['errors'][0]).to include('field' => 'roles', 'code' => 'invalid_value', 'nested_field' => 'roles.workspace_ids')
                      expect(parsed_response['errors'][0]['message']).to include('Roles cannot be assigned to multiple workspaces simultaneously. Invalid role_ids: [')
                    end
                  end
                end
              end
            end
          end
        end
      end
    end
  end

  private

  def fetch_agent_role
    @agent_role ||= begin
      agent_role = @account.roles.find_by(name: Helpdesk::Roles::GENERIC_SIGNUP_ITSM_ROLES[0][0])
      agent_role = @account.roles.find_by(name: SpecConstants::AGENT) if agent_role.blank?
      agent_role
    end
  end

  def create_dropdown_field(account, options = {})
    create_contact_field(cf_params(type: 'dropdown', field_type: options[:field_type] || 'custom_dropdown', label: options[:label] || 'dropdown_field', editable_in_signup: options[:editable_in_signup] || 'true'))
    created_dd_field = account.contact_form.fields.find_by(name: "cf_#{options[:label]}")
    options[:choices].each_with_index do |choice_value, index|
      choice = created_dd_field.custom_field_choices.new(value: choice_value, position: index + 1)
      choice.account_id = account.id
      choice.save
    end
  end

  describe 'running_timer' do
    include TicketHelper
    include Itil::ItilModuleHelper
    include Itil::ChangeHelper
    include Itil::ProblemHelper
    include Itil::ReleaseHelper

    let(:workspace) { Workspace.primary_workspace }
    let(:ticket) { create_ticket({ status: 2, workspace_id: workspace.display_id }) }
    let(:task_for_ticket) do
      task_params = { title: 'Task 1', taskable_type: ticket.class.name, taskable_id: ticket.id }
      create_task(task_params)
    end

    before do
      @account.make_current
      workspace&.make_current
      User.current = @agent
      allow(controller).to receive(:current_user).and_return(@agent)
      allow_any_instance_of(::TimeTracking::ProxyService).to receive(:perform).and_return(nil)
    end

    it 'returns 403 when agent does not have access to agents module' do
      agent_without_access = add_test_agent(@account)
      allow(controller).to receive(:current_user).and_return(agent_without_access)
      allow(controller).to receive(:allowed_to_access?).and_return(false)
      get :running_timer, params: { id: agent_without_access.id }, format: :json
      expect(response.status).to eq(403)
      expect(parsed_response['code']).to eq('access_denied')
    end

    it 'returns single running timer with workspace and parent_workable details' do
      tt_service_response = {
        time_entries: [
          {
            id: '170',
            user_id: @agent.id,
            timer_running: true,
            time_spent: 3600,
            start_time: '2025-10-03T05:39:03.000Z',
            executed_at: '2025-10-03T05:39:03.000Z',
            workable_id: task_for_ticket.display_id,
            workspace_id: workspace.display_id,
            parent_workable_id: ticket.display_id,
            parent_workable_type: ticket.class.name,
            billable: true,
            note: 'Working on ticket'
          }
        ]
      }.to_json
      allow_any_instance_of(::TimeTracking::ProxyService).to receive(:perform).and_return(tt_service_response)
      get :running_timer, params: { id: @agent.id }, format: :json
      expect(response).to be_successful
      expect(parsed_response.keys).to match_array(['time_entry'])
      expect(parsed_response['time_entry']).to be_present
      entry = parsed_response['time_entry']
      expect(entry.keys).to match_array(%w[id executed_at workspace parent_workable])
      expect(entry['id']).to eq('170')
      expect(entry['executed_at']).to eq('2025-10-03T05:39:03.000Z')
      expect(entry['workspace']).to be_present
      expect(entry['workspace']['id']).to eq(workspace.display_id)
      expect(entry['workspace']['name']).to eq(workspace.name)
      expect(entry['workspace']).to have_key('logo_url')
      expect(entry['parent_workable']).to be_present
      expect(entry['parent_workable']['display_id']).to eq(ticket.display_id.to_s)
      expect(entry['parent_workable']['human_display_id']).to eq(ticket.human_display_id)
      expect(entry['parent_workable']['model']).to eq('ticket')
    end

    it 'returns null when agent has no running timers' do
      tt_service_response = { time_entries: [] }.to_json
      allow_any_instance_of(::TimeTracking::ProxyService).to receive(:perform).and_return(tt_service_response)
      get :running_timer, params: { id: @agent.id }, format: :json
      expect(response).to be_successful
      expect(parsed_response['time_entry']).to be_nil
      parsed = JSON.parse(tt_service_response)
      expect(parsed['time_entries']).to eq([])
      expect(parsed['time_entries'].first).to be_nil
    end

    it 'returns null when microservice returns blank response' do
      allow_any_instance_of(::TimeTracking::ProxyService).to receive(:perform).and_return(nil)
      get :running_timer, params: { id: @agent.id }, format: :json
      expect(response).to be_successful
      expect(parsed_response['time_entry']).to be_nil
    end

    it 'returns null when response does not contain time_entries key' do
      tt_service_response = { other_key: 'value' }.to_json
      allow_any_instance_of(::TimeTracking::ProxyService).to receive(:perform).and_return(tt_service_response)
      get :running_timer, params: { id: @agent.id }, format: :json
      expect(response).to be_successful
      expect(parsed_response['time_entry']).to be_nil
    end

    it 'handles missing parent_workable gracefully' do
      tt_service_response = {
        time_entries: [
          {
            id: '170',
            user_id: @agent.id,
            timer_running: true,
            time_spent: 3600,
            executed_at: '2025-10-03T05:39:03.000Z',
            workable_id: task_for_ticket.display_id,
            workspace_id: workspace.display_id,
            billable: true,
            note: 'Working on ticket'
          }
        ]
      }.to_json
      allow_any_instance_of(::TimeTracking::ProxyService).to receive(:perform).and_return(tt_service_response)
      get :running_timer, params: { id: @agent.id }, format: :json
      expect(response).to be_successful
      entry = parsed_response['time_entry']
      expect(entry['parent_workable']).to be_nil
      expect(entry['workspace']).to be_present
    end

    it 'handles missing workspace gracefully' do
      tt_service_response = {
        time_entries: [
          {
            id: '170',
            user_id: @agent.id,
            timer_running: true,
            time_spent: 3600,
            executed_at: '2025-10-03T05:39:03.000Z',
            workable_id: task_for_ticket.display_id,
            parent_workable_id: ticket.display_id,
            parent_workable_type: ticket.class.name,
            billable: true,
            note: 'Working on ticket'
          }
        ]
      }.to_json
      allow_any_instance_of(::TimeTracking::ProxyService).to receive(:perform).and_return(tt_service_response)
      get :running_timer, params: { id: @agent.id }, format: :json
      expect(response).to be_successful
      entry = parsed_response['time_entry']
      expect(entry['workspace']).to be_nil
      expect(entry['parent_workable']).to be_present
    end

    context 'with different parent workable types' do
      let(:change) { create_change({ workspace_id: workspace.display_id }) }
      let(:problem) { create_problem({ workspace_id: workspace.display_id }) }
      let(:release) { create_release({ workspace_id: workspace.display_id }) }

      it 'handles change parent workable correctly' do
        task_for_change = create_task({ title: 'Task 1', taskable_type: change.class.name, taskable_id: change.id })
        tt_service_response = {
          time_entries: [
            {
              id: '170',
              user_id: @agent.id,
              timer_running: true,
              time_spent: 3600,
              executed_at: '2025-10-03T05:39:03.000Z',
              workable_id: task_for_change.display_id,
              workspace_id: workspace.display_id,
              parent_workable_id: change.display_id,
              parent_workable_type: change.class.name,
              billable: true
            }
          ]
        }.to_json
        allow_any_instance_of(::TimeTracking::ProxyService).to receive(:perform).and_return(tt_service_response)
        get :running_timer, params: { id: @agent.id }, format: :json
        expect(response).to be_successful
        entry = parsed_response['time_entry']
        expect(entry['parent_workable']['model']).to eq('change')
        expect(entry['parent_workable']['human_display_id']).to eq(change.human_display_id)
      end

      it 'handles problem parent workable correctly' do
        task_for_problem = create_task({ title: 'Task 1', taskable_type: problem.class.name, taskable_id: problem.id })
        tt_service_response = {
          time_entries: [
            {
              id: '170',
              user_id: @agent.id,
              timer_running: true,
              time_spent: 3600,
              executed_at: '2025-10-03T05:39:03.000Z',
              workable_id: task_for_problem.display_id,
              workspace_id: workspace.display_id,
              parent_workable_id: problem.display_id,
              parent_workable_type: problem.class.name,
              billable: true
            }
          ]
        }.to_json
        allow_any_instance_of(::TimeTracking::ProxyService).to receive(:perform).and_return(tt_service_response)
        get :running_timer, params: { id: @agent.id }, format: :json
        expect(response).to be_successful
        entry = parsed_response['time_entry']
        expect(entry['parent_workable']['model']).to eq('problem')
        expect(entry['parent_workable']['human_display_id']).to eq(problem.human_display_id)
      end

      it 'handles release parent workable correctly' do
        task_for_release = create_task({ title: 'Task 1', taskable_type: release.class.name, taskable_id: release.id })
        tt_service_response = {
          time_entries: [
            {
              id: '170',
              user_id: @agent.id,
              timer_running: true,
              time_spent: 3600,
              executed_at: '2025-10-03T05:39:03.000Z',
              workable_id: task_for_release.display_id,
              workspace_id: workspace.display_id,
              parent_workable_id: release.display_id,
              parent_workable_type: release.class.name,
              billable: true
            }
          ]
        }.to_json
        allow_any_instance_of(::TimeTracking::ProxyService).to receive(:perform).and_return(tt_service_response)
        get :running_timer, params: { id: @agent.id }, format: :json
        expect(response).to be_successful
        entry = parsed_response['time_entry']
        expect(entry['parent_workable']['model']).to eq('release')
        expect(entry['parent_workable']['human_display_id']).to eq(release.human_display_id)
      end
    end

    it 'handles invalid parent workable type gracefully' do
      tt_service_response = {
        time_entries: [
          {
            id: '170',
            user_id: @agent.id,
            timer_running: true,
            time_spent: 3600,
            executed_at: '2025-10-03T05:39:03.000Z',
            workable_id: task_for_ticket.display_id,
            workspace_id: workspace.display_id,
            parent_workable_id: 999,
            parent_workable_type: 'InvalidClass',
            billable: true
          }
        ]
      }.to_json
      allow_any_instance_of(::TimeTracking::ProxyService).to receive(:perform).and_return(tt_service_response)
      get :running_timer, params: { id: @agent.id }, format: :json
      expect(response).to be_successful
      entry = parsed_response['time_entry']
      expect(entry['parent_workable']).to be_nil
    end

    it 'handles non-existent parent workable gracefully' do
      tt_service_response = {
        time_entries: [
          {
            id: '170',
            user_id: @agent.id,
            timer_running: true,
            time_spent: 3600,
            executed_at: '2025-10-03T05:39:03.000Z',
            workable_id: task_for_ticket.display_id,
            workspace_id: workspace.display_id,
            parent_workable_id: 999999,
            parent_workable_type: ticket.class.name,
            billable: true
          }
        ]
      }.to_json
      allow_any_instance_of(::TimeTracking::ProxyService).to receive(:perform).and_return(tt_service_response)
      get :running_timer, params: { id: @agent.id }, format: :json
      expect(response).to be_successful
      entry = parsed_response['time_entry']
      expect(entry['parent_workable']).to be_nil
    end

    it 'blocks access when current_user is not an agent' do
      requester = add_new_user(@account)
      allow(controller).to receive(:current_user).and_return(requester)
      expect(::TimeTracking::ProxyService).not_to receive(:new)
      get :running_timer, params: { id: requester.id }, format: :json
      expect(response).to(have_http_status(403), http_status_hint(response, 403))
      expect(parsed_response['code']).to eq('access_denied')
    end

    it 'calls TimeTracking::ProxyService with correct parameters' do
      tt_service_response = { time_entries: [] }.to_json
      proxy_service_instance = instance_double(::TimeTracking::ProxyService)
      expected_path = "/api/_/time-tracking/channel/time-entries?filter=active_timer&user_id=#{@agent.id}"
      expect(::TimeTracking::ProxyService).to receive(:new)
        .with({}, expected_path, 'get')
        .and_return(proxy_service_instance)
      expect(proxy_service_instance).to receive(:perform).and_return(tt_service_response)
      get :running_timer, params: { id: @agent.id }, format: :json
      expect(response).to be_successful
    end

    it 'returns 403 when agent tries to fetch another agents running timer' do
      another_agent = add_test_agent(@account)
      get :running_timer, params: { id: another_agent.id }, format: :json
      expect(response).to(have_http_status(403), http_status_hint(response, 403))
      expect(parsed_response['code']).to eq('access_denied')
      expect(parsed_response['message']).to eq('You are not authorized to perform this action.')
    end

    it 'allows agent to fetch their own running timer' do
      allow_any_instance_of(::TimeTracking::ProxyService).to receive(:perform).and_return({ time_entries: [] }.to_json)
      get :running_timer, params: { id: @agent.id }, format: :json
      expect(response).to be_successful
    end
  end
end
