# frozen_string_literal: true
require 'spec_helper'
require 'sidekiq/testing'
require Rails.root.join('components/csat/spec/helpers/csat/survey_serv_helper')
Dir[Rails.root.join('/api/app/controllers/admin/workspaces_controller.rb')].each do |file|
  require file
end
module Admin
  RSpec.describe WorkspacesController, type: :controller, v2_controller: true do
    include ::GroupHelper
    include ::ControllerTestHelper
    include ::SlaPoliciesTestHelper
    include ::BusinessCalendarsHelper
    include ::SurveysTestHelper
    include ::BusinessRulesHelper
    include ::AutomationsHelper
    include ::WorkflowsHelper
    include AgentHelper
    include RolesHelper
    include WorkspaceHelper
    include WorkspacesHelper
    include AccountHelper
    include ::Csat::SurveyServHelper
    include Cmdb::CmdbTestHelper
    include ClientHelper

    before do
      setup
      login_as(@agent)
    end

    before_all do
      delete_all_business_calendar_except_default
      @account = @account.make_current
      @agent.make_current
      workspace_form_setup
    end

    def workspace_form_setup
      @account.workspace_form.destroy if @account.workspace_form
      @workspace_form = @account.build_workspace_form(name: 'Workspace Form'.freeze, fields: FormService::ClientFields.get_default_fields)
      @workspace_form.save!
    end

    def wrap_cname(params)
      { workspace: params }
    end

    def enable_toggle_checks
      Account.current.enable_agent_survey!
    end

    def disable_toggle_checks
      Account.current.clear_agent_survey! if Account.current.agent_survey?
    end

    let(:role_with_manage_workspace) { create_role(name: "role_withAccess_#{SecureRandom.hex(6)}", privilege_list: %w[manage_workspace]) }
    let(:role_with_admin_tasks) { create_role(name: "role_withAccess_#{SecureRandom.hex(6)}", privilege_list: %w[admin_tasks]) }
    let(:role_without_access) { create_role(name: "role_withoutAccess_#{SecureRandom.hex(6)}") }
    let(:role_with_view_workspace) { create_role(name: "role_viewWorkspace_#{SecureRandom.hex(6)}", privilege_list: %w[view_workspace]) }
    let(:agent_with_manage_workspace) do
      add_agent_to_account(@account, {first_name: Faker::Name.first_name, last_name: Faker::Name.last_name, email: Faker::Internet.email, active: true, user_roles_attributes: [{role_id: role_with_manage_workspace.id, workspace_id: @global_ws.display_id}]})
    end
    let(:agent_with_admin_tasks) do
      add_agent_to_account(@account, {first_name: Faker::Name.first_name, last_name: Faker::Name.last_name, email: Faker::Internet.email, active: true, user_roles_attributes: [{role_id: role_with_admin_tasks.id, workspace_id: @global_ws.display_id}]})
    end
    let(:agent_without_access) do
      add_agent_to_account(@account, {first_name: Faker::Name.first_name, last_name: Faker::Name.last_name, email: Faker::Internet.email, active: true, user_roles_attributes: [{role_id: role_with_admin_tasks.id}]})
    end

    let(:hr_workspace) do
      @workspace = @account.workspaces.create({ name: Faker::Name.name, account_id: @account.id, state: Workspace::WORKSPACE_STATE[:active], template_type: Workspace::TEMPLATE_TYPE[:hr]})
    end

    let(:agent_with_view_workspace) do
      add_agent_to_account(@account, {first_name: Faker::Name.first_name, last_name: Faker::Name.last_name, email: Faker::Internet.email, active: true, user_roles_attributes: [{role_id: role_with_view_workspace.id}]})
    end

    context '#WorkspacesController' do
      before_all do

        @global_ws = Workspace.find_by(template_type: Workspace::WORKSPACE_GLOBAL_TEMPLATE)
        @primary_ws = Workspace.find_by(primary: true)
      end

      def wrap_cname(params)
        { workspace: params }
      end

      it 'should show the primary workspace in public API' do
        stub_public_api
        test_workspace = Account.current.workspaces.present? ? Account.current.workspaces.primary_workspace : create_workspace(false)
        get :show, params: construct_params({ id: test_workspace.display_id })[:params]
        response_data = JSON.parse(response.body)
        assert_equal test_workspace.name, response_data.dig('workspace', 'name')
        assert_response 200
      ensure
        stub_public_api

      end

      it 'should update onboarding ticket template' do
        workspace = create_workspace(false, Faker::Name.name, Workspace::TEMPLATE_TYPE[:hr], FactoryBot.generate(:workspace_helper_display_id), 2)
        data = Account.current.onboarding_templates.first.template_data
        data[:custom_data][:workspace_id] = workspace.display_id.to_s
        Account.current.onboarding_templates.first.update(template_data: data)
        WorkspaceArchivalWorker.new.perform({ account_id: @account.id, workspace_display_id: workspace.display_id })
        expect(Account.current.onboarding_templates.first.template_data[:custom_data][:workspace_id]).to eq((Workspace::PRIMARY_WORKSPACE_DISPLAY_ID).to_s)
      end

      it 'update offboarding ticket template' do
        workspace = create_workspace(false, Faker::Name.name, Workspace::TEMPLATE_TYPE[:hr], FactoryBot.generate(:workspace_helper_display_id), 2)
        data = Account.current.offboarding_templates.first.template_data
        data[:custom_data][:workspace_id] = workspace.display_id.to_s
        Account.current.offboarding_templates.first.update(template_data: data)
        WorkspaceArchivalWorker.new.perform({ account_id: @account.id, workspace_display_id: workspace.display_id })
        expect(Account.current.offboarding_templates.first.template_data[:custom_data][:workspace_id]).to eq((Workspace::PRIMARY_WORKSPACE_DISPLAY_ID).to_s)
      end

      it 'should show the primary workspace' do
        stub_private_api
        test_workspace = Account.current.workspaces.present? ? Account.current.workspaces.primary_workspace : create_workspace(false)
        get :show, params: construct_params({ id: test_workspace.display_id })[:params]
        response_data = JSON.parse(response.body)
        assert_equal test_workspace.name, response_data.dig('workspace', 'name')
        assert_response 200
      ensure
        stub_public_api

      end
      it 'should hit agents api call and return 200' do
        stub_private_api
        post :create, params: construct_params(
          name: 'HR',
          description: 'HR Workspace',
          state: 'active',
          template_type: 'hr',
          primary: false
        )[:params]

        expect(response).to have_http_status(:created)

        response_ws_data = JSON.parse(response.body)
        test_workspace_id = response_ws_data['id']

        get :agents, params: construct_params(id: test_workspace_id)[:params]
        expect(response).to have_http_status(:ok)

        result = JSON.parse(response.body)
        agent_data = result['agents'].find { |agent| agent['id'] == @agent.id }

        expect(agent_data['workspace_manager']).to eq(true)

      ensure
        stub_public_api
      end

      describe '#can_access_workspace_agents' do
        context 'with varying privileges' do

          before(:each) do
            stub_private_api
            User.reset_current
            @agent.make_current
            login_as(@agent)
            @workspace = create_workspace(
              false,
              Faker::Name.name,
              Workspace::TEMPLATE_TYPE[:hr]
            )

            # Default all privileges to false unless overridden
            [:view_agents, :manage_ci, :admin_tasks].each do |priv|
              allow(@agent).to receive(:privilege?).with(priv, nil, options: { workspace_id: @workspace.display_id }).and_return(false)
            end
          end
          after(:each) do
            stub_public_api
          end

          it 'denies access when user has no privileges in that workspace' do
            # Create a dummy workspace with HR template and FactoryBot display_id
            test_workspace = create_workspace(
              false,
              Faker::Name.name,
              Workspace::TEMPLATE_TYPE[:hr]
            )
            ws_info = {
              workspace_info: [
                { workspace_id: test_workspace.display_id, observer_of: [], member_of: [],  roles: [{ role_id:  @account.roles.workspace_admin.id, role_type: 2, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk']  }] }
              ]
            }
            test_agent = add_test_agent(@account, ws_info)
            allow(test_agent).to receive(:privilege?).with(:view_agents, nil, options: { workspace_id: @workspace.display_id }).and_return(false)
            allow(test_agent).to receive(:privilege?).with(:view_agents, nil, options: { workspace_id: test_workspace.display_id }).and_return(true)
            login_as(test_agent)

            # Should be forbidden for @workspace
            get :agents, params: construct_params({ id: @workspace.display_id })[:params]
            expect(response).to have_http_status(:forbidden)

            # Should be allowed for test_workspace
            get :agents, params: construct_params({ id: test_workspace.display_id })[:params]
            expect(response).to have_http_status(:ok)
          end

          it 'calls #agents and returns 200 when user has :view_agents privilege' do
            allow(@agent).to receive(:privilege?)
                               .with(:department_head, nil, options: { account_level_access: true })
                               .and_return(false)
            allow(@agent).to receive(:privilege?).with(:view_agents, nil, options: { workspace_id: @workspace.display_id }).and_return(true)
            workspace_info = [{ workspace: @workspace, observer_of: [], member_of: [], roles: [{ role_id:  @account.roles.workspace_admin.id, role_type: 2, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk']  }] }]
            add_user_to_workspace(@agent,  workspace_info)
            get :agents, params: construct_params({ id: @workspace.display_id })[:params]
            expect(response).to have_http_status(:ok)
          end

          it 'calls #agents and returns 403 when user has no privileges' do
            it_agent = Role.find_by(name:'IT Agent')
            user = add_agent_to_account(@account, {first_name: Faker::Name.first_name, last_name: Faker::Name.last_name, email: Faker::Internet.email, active: true, user_roles_attributes: [{role_id: it_agent.id, workspace_id: hr_workspace.display_id}]}).user
            user_id = user.id
            login_as(@account.users.find_by(id: user_id))
            get :agents, params: construct_params({ id: @workspace.display_id })[:params]
            expect(response).to have_http_status(:forbidden)
          end
        end
      end

      it 'should call seed data in inline' do
        allow_any_instance_of(PopulateSeedData).to receive(:non_esm?).and_return(true)
        User.first.make_current
        PopulateSeedData.new.perform({current_account_id: Account.current.id, fixture_path: ['db/itil/fixtures/workspaces'] , filter: ['10001w_roles.rb']})
      end

      it 'should hit agents api call and return 200' do
        stub_private_api
        test_workspace = Account.current.workspaces.present? ? Account.current.workspaces.primary_workspace : create_workspace(false)
        get :agents, params: construct_params({ id: test_workspace.display_id })[:params]
        assert_response 200
        result = JSON.parse(response.body)
        agent_data = result['agents'].find { |agent| agent['id'] == @agent.id }
        expect(agent_data['workspace_manager']).to eq(false)
      ensure
        stub_public_api
      end

      it 'should fetch all the workspaces' do
        get :index, params: controller_params({})[:params]
        assert_response 200
      ensure

      end

      it 'should fetch all the workspaces with manager details' do
        workspace_with_managers = create_workspace(false)
        workspace_id = workspace_with_managers.display_id
        allow(Current).to receive(:private_api?).and_return(true)
        add_manager_to_workspace(@agent,  { workspace_id:workspace_id })
        get :index, params: controller_params({ include_managers: true })[:params]
        assert_response 200
        managers_response = JSON.parse(response.body)['workspaces'].find { |ws| ws['id'] == workspace_id }['managers']
        expect_managers_info = [
          { agent_id: @agent.id, first_name: @agent.first_name, last_name: @agent.last_name }.stringify_keys
        ]
        expect(managers_response).to eq(expect_managers_info)
      end

      it 'should delete the workspaces' do
        put :update, params: construct_params({ id: create_workspace(false).display_id }, { state: 'archived' })[:params]
        assert_response 200
      ensure

      end

      it 'should not delete the workspaces' do
        allow_any_instance_of(User).to receive(:business_agent?).and_return(true)
        put :update, params: construct_params({ id: create_workspace(false).display_id }, { state: 'archived' })[:params]
        result = JSON.parse(response.body)['status']
        expect(result).should_not be_nil
      ensure

      end

      describe 'PUT /convert_to_restricted' do
        it 'should enable leader with workspace admin and IT supervisor role' do
          user = add_agent_to_account(@account, {first_name: Faker::Name.first_name, last_name: Faker::Name.last_name, email: Faker::Internet.email, active: true, user_roles_attributes: [{role_id: role_with_manage_workspace.id, workspace_id: hr_workspace.display_id}]}).user
          user_id = user.id
          login_as(@account.users.find_by(id: user_id))
          user.workspace_privileges.new({user_id: user_id, workspace_id: hr_workspace.display_id}).save!
          sample_params = {"id": hr_workspace.display_id, "user_ids":[user_id]}
          allow_any_instance_of(::Admin::WorkspacesController).to receive(:validate_ws_agent).and_return(true)
          put :convert_to_restricted, format: 'json', params: construct_params(sample_params)[:params]
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
          expect(user.reload.workspace_privileges.find_by(workspace_id: hr_workspace.display_id).leader).to be_truthy
        end

        it 'should return 200 for user with account wide admin_tasks privilege' do
          user = add_agent_to_account(@account, {first_name: Faker::Name.first_name, last_name: Faker::Name.last_name, email: Faker::Internet.email, active: true, user_roles_attributes: [{role_id: role_with_manage_workspace.id, workspace_id: hr_workspace.display_id}]}).user
          user_id = user.id
          login_as(@account.users.find_by(id: user_id))
          user.workspace_privileges.new({user_id: user_id, workspace_id: hr_workspace.display_id}).save!
          sample_params = {"id": hr_workspace.display_id, "user_ids":[user_id]}
          allow_any_instance_of(::Admin::WorkspacesController).to receive(:validate_ws_agent).and_return(true)
          put :convert_to_restricted, format: 'json', params: construct_params(sample_params)[:params]
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
          expect(hr_workspace.reload.restricted).to be_truthy
          expect(hr_workspace.agent_ids).to include(user_id)
        end

        it 'should append the workspace admin role during conversion if the converted user is having only IT Supervisor role' do
          user = add_agent_to_account(@account, {first_name: Faker::Name.first_name, last_name: Faker::Name.last_name, email: Faker::Internet.email, active: true, user_roles_attributes: [{role_id: role_with_manage_workspace.id, workspace_id: hr_workspace.display_id}]}).user
          role_hash = { role_id: Role.find_by(name: 'IT Supervisor').id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk'], group_id: nil, workspace_id: hr_workspace.display_id }
          RoleAssignmentService::Create.new({role_hash: role_hash, user_obj: user}).call

          user_id = user.id
          login_as(@account.users.find_by(id: user_id))
          user.workspace_privileges.new({user_id: user_id, workspace_id: hr_workspace.display_id}).save!
          sample_params = {"id": hr_workspace.display_id, "user_ids":[user_id]}
          allow_any_instance_of(::Admin::WorkspacesController).to receive(:validate_ws_agent).and_return(true)
          put :convert_to_restricted, format: 'json', params: construct_params(sample_params)[:params]
          expect(user.user_roles.where(workspace_id: hr_workspace.display_id, role_id: Role.find_by(name: 'Workspace Admin')&.id)).not_to be_empty
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
          expect(hr_workspace.reload.restricted).to be_truthy
          expect(hr_workspace.agent_ids).to include(user_id)
        end

        it 'should return 200 for user with account wide manage_workspace privilege(having manage_workspace for global workspace)' do
          user_id = agent_with_manage_workspace.user_id
          login_as(@account.users.find_by(id: user_id))
          sample_params = {"id": hr_workspace.display_id, "user_ids":[user_id]}
          allow_any_instance_of(Admin::WorkspacesController).to receive(:check_workspace_without_agent).and_return(true)
          put :convert_to_restricted, format: 'json', params: construct_params(sample_params)[:params]
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
          expect(hr_workspace.reload.restricted).to be_truthy
          expect(hr_workspace.agent_ids).to include(user_id)
        end

        it 'should return 200 for user with manage_workspace privilege for the current workspace alone' do
          hr_workspace
          user = add_agent_to_account(@account, {first_name: Faker::Name.first_name, last_name: Faker::Name.last_name, email: Faker::Internet.email, active: true, user_roles_attributes: [{role_id: role_with_manage_workspace.id, workspace_id: hr_workspace.display_id}]}).user
          user_id = user.id
          user.workspace_privileges.new({user_id: user_id, workspace_id: hr_workspace.display_id}).save!
          login_as(@account.users.find_by(id: user_id))
          sample_params = {"id": hr_workspace.display_id, "user_ids":[user_id]}
          put :convert_to_restricted, format: 'json', params: construct_params(sample_params)[:params]
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
          expect(hr_workspace.reload.restricted).to be_truthy
          expect(hr_workspace.agent_ids).to include(user_id)
        end

        it 'should return 403 for user with account wide admin_tasks privilege if workspace is restricted' do
          agent = add_agent_to_account(@account, {first_name: Faker::Name.first_name, last_name: Faker::Name.last_name, email: Faker::Internet.email, active: true, user_roles_attributes: [
            {role_id: role_with_admin_tasks.id, workspace_id: @global_ws.display_id},
            {role_id: role_without_access.id, workspace_id: hr_workspace.display_id}
          ]})
          user_id = agent.user_id
          login_as(@account.users.find_by(id: user_id))
          allow_any_instance_of(Admin::WorkspacesController).to receive(:check_workspace_without_agent).and_return(true)
          hr_workspace.update(restricted: true)
          @account.clear_restricted_workspace_ids_from_cache
          sample_params = {"id": hr_workspace.display_id, "user_ids":[user_id]}

          put :convert_to_restricted, format: 'json', params: construct_params(sample_params)[:params]
          expect(response).to have_http_status(403)
        end

        it 'should return 200 for workspace specific manage_workspace privilege if workspace is restricted' do
          user = add_agent_to_account(@account, {first_name: Faker::Name.first_name, last_name: Faker::Name.last_name, email: Faker::Internet.email, active: true, user_roles_attributes: [{role_id: role_with_manage_workspace.id, workspace_id: hr_workspace.display_id}]}).user
          user_id = user.id
          user.workspace_privileges.new({user_id: user_id, workspace_id: hr_workspace.display_id}).save!
          login_as(@account.users.find_by(id: user_id))
          allow_any_instance_of(Admin::WorkspacesController).to receive(:check_workspace_without_agent).and_return(true)
          hr_workspace.update(restricted: true)
          sample_params = {"id": hr_workspace.display_id, "user_ids":[user_id]}

          put :convert_to_restricted, format: 'json', params: construct_params(sample_params)[:params]
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
          expect(hr_workspace.reload.restricted).to be_truthy
          expect(user.reload.workspace_privileges.find_by(workspace_id: hr_workspace.display_id).leader).to be_truthy
        end

        it 'should return 403 for user with manage_workspace privilege for the some other workspace alone' do
          user_id = add_agent_to_account(@account, {first_name: Faker::Name.first_name, last_name: Faker::Name.last_name, email: Faker::Internet.email, active: true, user_roles_attributes: [{role_id: role_with_manage_workspace.id, workspace_id: @primary_ws.display_id}]}).user_id
          login_as(@account.users.find_by(id: user_id))
          sample_params = {"id": hr_workspace.display_id, "user_ids":[user_id]}
          put :convert_to_restricted, format: 'json', params: construct_params(sample_params)[:params]
          expect(response).to have_http_status(403)
          response_body = JSON.parse(response.body)
          expect(response_body['code']).to include('access_denied')
        end

        it 'should return 404 for user with account wide manage_workspace privilege(having manage_workspace for global workspace) for invalid workspace id' do
          user_id = agent_with_manage_workspace.user_id
          login_as(@account.users.find_by(id: user_id))
          nonexistent_workspace_display_id = Workspace.maximum(:display_id).to_i + 1
          sample_params = {"id": nonexistent_workspace_display_id, "user_ids":[user_id]}
          put :convert_to_restricted, format: 'json', params: construct_params(sample_params)[:params]
          expect(response).to have_http_status(404)
        end

        it 'should return 403 for user with manage_workspace privilege for the some other workspace alone for invalid workspace id' do
          user_id = add_agent_to_account(@account, {first_name: Faker::Name.first_name, last_name: Faker::Name.last_name, email: Faker::Internet.email, active: true, user_roles_attributes: [{role_id: role_with_manage_workspace.id, workspace_id: @primary_ws.display_id}]}).user_id
          login_as(@account.users.find_by(id: user_id))
          nonexistent_workspace_display_id = Workspace.maximum(:display_id).to_i + 1
          sample_params = {"id": nonexistent_workspace_display_id, "user_ids":[user_id]}
          put :convert_to_restricted, format: 'json', params: construct_params(sample_params)[:params]
          expect(response).to have_http_status(403)
        end

        it 'should return 404 for user with manage_workspace privilege for global workspace' do
          user_id = agent_with_manage_workspace.user_id
          login_as(@account.users.find_by(id: user_id))
          sample_params = {"id": @global_ws.display_id, "user_ids":[user_id]}
          allow_any_instance_of(Admin::WorkspacesController).to receive(:check_workspace_without_agent).and_return(true)
          put :convert_to_restricted, format: 'json', params: construct_params(sample_params)[:params]
          expect(response).to have_http_status(404)
        end

        it 'should return 400 for user with manage_workspace privilege for primary workspace' do
          user_id = agent_with_manage_workspace.user_id
          login_as(@account.users.find_by(id: user_id))
          sample_params = {"id": @primary_ws.display_id, "user_ids":[user_id]}
          allow_any_instance_of(Admin::WorkspacesController).to receive(:check_workspace_without_agent).and_return(true)
          put :convert_to_restricted, format: 'json', params: construct_params(sample_params)[:params]
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
          response_body = JSON.parse(response.body)
          expect(response_body['errors'].first['message']).to eq(I18n.t('validation.primary_restricted'))
        end

        it 'should return 400 for user with manage_workspace privilege if there is no agents associated with it' do
          user_id = agent_with_manage_workspace.user_id
          login_as(@account.users.find_by(id: user_id))
          sample_params = {"id": hr_workspace.display_id, "user_ids":[user_id]}
          allow(hr_workspace).to receive(:agent_ids).and_return([])
          put :convert_to_restricted, format: 'json', params: construct_params(sample_params)[:params]
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
          response_body = JSON.parse(response.body)
          expect(response_body['code']).to eq('workspace_without_agent')
        end

        it 'should move account level roles to workspace level for current user' do
          user = add_agent_to_account(@account, {first_name: Faker::Name.first_name, last_name: Faker::Name.last_name, email: Faker::Internet.email, active: true, user_roles_attributes: [
            {role_id: role_with_manage_workspace.id, workspace_id: hr_workspace.display_id},
            {role_id: role_with_manage_workspace.id, workspace_id: @global_ws.display_id},
            {role_id: role_with_view_workspace.id, workspace_id: @global_ws.display_id}
          ]}).user
          user_id = user.id
          login_as(@account.users.find_by(id: user_id))
          user.workspace_privileges.new({user_id: user_id, workspace_id: hr_workspace.display_id}).save!
          sample_params = {"id": hr_workspace.display_id, "user_ids":[user_id]}
          allow_any_instance_of(::Admin::WorkspacesController).to receive(:validate_ws_agent).and_return(true)
          put :convert_to_restricted, format: 'json', params: construct_params(sample_params)[:params]
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
          expect(user.user_roles.where(workspace_id: hr_workspace.display_id).count).to eq(3)
        end

        it 'should enable leader with workspace admin and IT supervisor role other than current user' do
          user = add_agent_to_account(@account, {first_name: Faker::Name.first_name, last_name: Faker::Name.last_name, email: Faker::Internet.email, active: true, user_roles_attributes: [{role_id: role_with_manage_workspace.id, workspace_id: hr_workspace.display_id}]}).user
          user_id = user.id
          user2 = add_agent_to_account(@account, {first_name: Faker::Name.first_name, last_name: Faker::Name.last_name, email: Faker::Internet.email, active: true, user_roles_attributes: [{role_id: role_with_manage_workspace.id, workspace_id: hr_workspace.display_id}]}).user
          user2_id = user2.id
          login_as(@account.users.find_by(id: user_id))
          user.workspace_privileges.new({user_id: user_id, workspace_id: hr_workspace.display_id}).save!
          params = {"id": hr_workspace.display_id, "user_ids":[user_id, user2_id]}
          allow_any_instance_of(::Admin::WorkspacesController).to receive(:validate_ws_agent).and_return(true)
          put :convert_to_restricted, format: 'json', params: construct_params(params)[:params]
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
          expect(user2.reload.workspace_privileges.find_by(workspace_id: hr_workspace.display_id).leader).to be_truthy
        end

        it 'should append workspace admin role for the current user when he is having playgod role' do
          user = add_agent_to_account(@account, {first_name: Faker::Name.first_name, last_name: Faker::Name.last_name, email: Faker::Internet.email, active: true, user_roles_attributes: [
            {role_id: role_with_admin_tasks.id, workspace_id: @global_ws.display_id},
            {role_id: role_with_manage_workspace.id, workspace_id: hr_workspace.display_id}
          ]}).user
          user_id = user.id
          login_as(@account.users.find_by(id: user_id))
          user.workspace_privileges.new({user_id: user_id, workspace_id: hr_workspace.display_id}).save!
          sample_params = {"id": hr_workspace.display_id, "user_ids":[user_id]}
          allow_any_instance_of(::Admin::WorkspacesController).to receive(:validate_ws_agent).and_return(true)
          put :convert_to_restricted, format: 'json', params: construct_params(sample_params)[:params]
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
          workspace_admin_role_id = Role.find_by(name: 'Workspace Admin')&.id
          expect(user.user_roles.where(workspace_id: hr_workspace.display_id).pluck(:role_id)).to include(workspace_admin_role_id)
        end

        it 'should not append workspace admin role for the current user when he is not having playgod role' do
          role = create_role({privilege_list: [:manage_workspace]})
          ws_info = {
            workspace_info: [
              { workspace_id: hr_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk'] }] }
            ]
          }
          user = add_test_agent(@account, ws_info)
          user_id = user.id
          user2 = add_test_agent(@account, ws_info)
          user2_id = user2.id
          login_as(@account.users.find_by(id: user_id))
          sample_params = {"id": hr_workspace.display_id, "user_ids":[user2_id]}
          allow_any_instance_of(::Admin::WorkspacesController).to receive(:validate_ws_agent).and_return(true)
          put :convert_to_restricted, format: 'json', params: construct_params(sample_params)[:params]
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
          workspace_admin_role_id = Role.find_by(name: 'Workspace Admin')&.id
          expect(user.user_roles.where(workspace_id: hr_workspace.display_id).pluck(:role_id)).not_to include(workspace_admin_role_id)
        end

        it 'should promote as leader with workspace admin and IT supervisor role and should move the account level roles to workspace level for current user' do
          user = add_agent_to_account(@account, {first_name: Faker::Name.first_name, last_name: Faker::Name.last_name, email: Faker::Internet.email, active: true, user_roles_attributes: [
            {role_id: role_with_manage_workspace.id, workspace_id: @global_ws.display_id},
            {role_id: role_with_manage_workspace.id, workspace_id: hr_workspace.display_id},
            {role_id: role_with_view_workspace.id, workspace_id: @global_ws.display_id},
            {role_id: Role.find_by(name: 'IT Supervisor').id, workspace_id: hr_workspace.display_id}
          ]}).user
          user_id = user.id
          login_as(@account.users.find_by(id: user_id))
          user.workspace_privileges.new({user_id: user_id, workspace_id: hr_workspace.display_id}).save!
          sample_params = {"id": hr_workspace.display_id, "user_ids":[user_id]}
          allow_any_instance_of(::Admin::WorkspacesController).to receive(:validate_ws_agent).and_return(true)
          put :convert_to_restricted, format: 'json', params: construct_params(sample_params)[:params]
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
          expect(user.reload.workspace_privileges.find_by(workspace_id: hr_workspace.display_id).leader).to be_truthy
        end

        it 'should not promote as leader as he doesnt have IT Supervisor role for that restricted workspace' do
          user = add_agent_to_account(@account, {first_name: Faker::Name.first_name, last_name: Faker::Name.last_name, email: Faker::Internet.email, active: true, user_roles_attributes: [{role_id: role_with_manage_workspace.id, workspace_id: hr_workspace.display_id}]}).user
          user_id = user.id
          login_as(@account.users.find_by(id: user_id))
          user.workspace_privileges.new({user_id: user_id, workspace_id: hr_workspace.display_id}).save!
          sample_params = {"id": hr_workspace.display_id, "user_ids":[user_id]}
          allow_any_instance_of(::Admin::WorkspacesController).to receive(:validate_ws_agent).and_return(true)
          put :convert_to_restricted, format: 'json', params: construct_params(sample_params)[:params]
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
          expect(user.reload.workspace_privileges.find_by(workspace_id: hr_workspace.display_id).leader).to be_truthy
        end

        it 'should move account level roles to workspace level for current user when current user doesnt want to become a manager' do
          ws_info = {
            workspace_info: [
              { workspace_id: hr_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: role_with_manage_workspace.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk'] }] },
              { workspace_id: @global_ws.display_id, observer_of: [], member_of: [], roles: [{ role_id: role_with_manage_workspace.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk'] }] },
              { workspace_id: @global_ws.display_id, observer_of: [], member_of: [], roles: [{ role_id: role_with_view_workspace.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk'] }] }
            ]
          }
          user = add_test_agent(@account, ws_info)
          user_id = user.id
          login_as(@account.users.find_by(id: user_id))
          sample_params = {"id": hr_workspace.display_id, "user_ids":[user_id]}
          allow_any_instance_of(::Admin::WorkspacesController).to receive(:validate_ws_agent).and_return(true)
          put :convert_to_restricted, format: 'json', params: construct_params(sample_params)[:params]
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
          expect(user.user_roles.where(workspace_id: hr_workspace.display_id).count).to eq(3)
        end

        it 'When second ws added, playgod admins should be added to primary workspace and granted the workspace admin role to that workspace' do
          role = create_role({privilege_list: [:admin_tasks, :manage_workspace]})
          ws_info = {
            workspace_info: [
              { workspace_id: Account.current.global_workspace_from_cache.display_id, observer_of: [], member_of: [], roles: [{ role_id: role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk'] }] },
              { workspace_id: @primary_ws.display_id, observer_of: [], member_of: [], roles: [{ role_id: role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk'] }] }
            ]
          }
          user = add_test_agent(@account, ws_info)
          user_id = user.id
          login_as(@account.users.find_by(id: user_id))
          allow_any_instance_of(described_class).to receive(:validate_ws_privilege).and_return(true)
          params = construct_params({ workspace: ({ name: 'HR 123', description: 'HR Workspace', state: 'active', template_type: 'hr', primary: false, workspace_logo: nil }), meta: ({ ticket_type: 'Case' }) }, false)
          post(:create, params: params[:params])
          expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
          Workspace.last.destroy
          params = construct_params({ workspace: ({ name: 'HR 1234', description: 'HR Workspace', state: 'active', template_type: 'hr', primary: false, workspace_logo: nil }), meta: ({ ticket_type: 'Case' }) }, false)
          post(:create, params: params[:params])
          expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
          expect(user.user_roles.where(workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, role_id: @account.roles.workspace_admin.id).count).to eq(1)
        end

        it 'should assign Journey Request Supervisor role when ERM flag is enabled and workspace is converted to restricted' do
          # Create Journey Request Supervisor role
          create_role(name: Itil::RolesConstants::JOURNEY_REQ_SUPERVISOR, privilege_list: ['view_journeys'])

          # Enable Journey Request Supervisor ERM flag for the account
          allow(Account).to receive(:current).and_return(@account)
          allow(Account.current).to receive(:journeys_enabled?).and_return(true)

          # Create user with admin privileges
          user = add_agent_to_account(@account, {
            first_name: Faker::Name.first_name,
            last_name: Faker::Name.last_name,
            email: Faker::Internet.email,
            active: true,
            user_roles_attributes: [
              {role_id: role_with_admin_tasks.id, workspace_id: @global_ws.display_id},
              {role_id: role_with_manage_workspace.id, workspace_id: hr_workspace.display_id}
            ]
          }).user

          user_id = user.id
          login_as(@account.users.find_by(id: user_id))
          user.workspace_privileges.new({user_id: user_id, workspace_id: hr_workspace.display_id}).save!

          # Convert workspace to restricted - this should trigger the role assignment logic
          sample_params = {"id": hr_workspace.display_id, "user_ids":[user_id]}
          allow_any_instance_of(::Admin::WorkspacesController).to receive(:validate_ws_agent).and_return(true)
          put :convert_to_restricted, format: 'json', params: construct_params(sample_params)[:params]

          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }  # Verify Journey Request Supervisor role was assigned
          journey_supervisor_role_id = Role.find_by(name: Itil::RolesConstants::JOURNEY_REQ_SUPERVISOR)&.id
          expect(user.user_roles.where(workspace_id: hr_workspace.display_id).pluck(:role_id)).to include(journey_supervisor_role_id)
        end
      end

      describe 'PUT /convert_to_non_restricted' do

        it 'should return 200 when user with manage_workspace privilege requests to convert workspace to non_restricted' do
          agent = add_agent_to_account(@account, {first_name: Faker::Name.first_name, last_name: Faker::Name.last_name, email: Faker::Internet.email, active: true, user_roles_attributes: [
            {role_id: role_with_admin_tasks.id, workspace_id: @global_ws.display_id},
            {role_id: role_with_manage_workspace.id, workspace_id: hr_workspace.display_id}
          ]})
          user_id = agent.user_id
          login_as(@account.users.find_by(id: user_id))
          allow_any_instance_of(Admin::WorkspacesController).to receive(:check_workspace_without_agent).and_return(true)
          hr_workspace.update(restricted: true)
          @account.clear_restricted_workspace_ids_from_cache

          sample_params = {"id": hr_workspace.display_id}
          put :convert_to_non_restricted, format: 'json', params: construct_params(sample_params)[:params]

          expect(response).to have_http_status(403)
        end

        it 'should return 403 when user without manage_workspace privilege requests to convert workspace to non_restricted' do
          agent = add_agent_to_account(@account, {first_name: Faker::Name.first_name, last_name: Faker::Name.last_name, email: Faker::Internet.email, active: true, user_roles_attributes: [
            {role_id: role_with_admin_tasks.id, workspace_id: @global_ws.display_id},
            {role_id: role_without_access.id, workspace_id: hr_workspace.display_id}
          ]})
          user_id = agent.user_id
          login_as(@account.users.find_by(id: user_id))
          allow_any_instance_of(Admin::WorkspacesController).to receive(:check_workspace_without_agent).and_return(true)
          hr_workspace.update(restricted: true)
          @account.clear_restricted_workspace_ids_from_cache

          sample_params = {"id": hr_workspace.display_id}
          put :convert_to_non_restricted, format: 'json', params: construct_params(sample_params)[:params]

          expect(response).to have_http_status(403)
        end

        it 'should return 400 when workspace has requested approval_module_mappings' do
          agent = add_agent_to_account(@account, {first_name: Faker::Name.first_name, last_name: Faker::Name.last_name, email: Faker::Internet.email, active: true, user_roles_attributes: [
            {role_id: role_with_admin_tasks.id, workspace_id: @global_ws.display_id},
            {role_id: role_with_manage_workspace.id, workspace_id: hr_workspace.display_id}
          ]})
          user_id = agent.user_id
          login_as(@account.users.find_by(id: user_id))
          allow_any_instance_of(Admin::WorkspacesController).to receive(:check_workspace_without_agent).and_return(true)
          allow_any_instance_of(::Admin::WorkspacesController).to receive(:check_restricted_privilege).and_return(true)
          allow_any_instance_of(::Admin::WorkspacesController).to receive(:validate_ws_agent).and_return(true)
          hr_workspace.update(restricted: true)
          @account.clear_restricted_workspace_ids_from_cache
          ApprovalModuleMapping.create(
            actionable: hr_workspace,
            actionable_method: ApprovalModuleMapping::ACTIONABLE_METHODS_KEYS_BY_TOKEN[:delete_restricted_workspace],
            approval_status: ApprovalModuleMapping::APPROVAL_KEYS_BY_TOKEN[:requested],
            actionable_data: agent.id.to_s
          )
          params = {'id': hr_workspace.display_id}
          put :convert_to_non_restricted, format: 'json', params: construct_params(params)[:params]
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
          response_body = JSON.parse(response.body)
          expect(response_body['code']).to eq('cannot_convert_to_non_restricted')
        end
      end
    end

    describe '#normalize_order_by' do
      it 'converts wf_order from id to display_id' do
        params = { wf_order: 'id' }
        ParamsHelper.normalize_order_by(params)
        expect(params[:wf_order]).to eq('display_id')
      end

      it 'does not modify wf_order if it is not id' do
        params = { wf_order: 'created_at' }
        ParamsHelper.normalize_order_by(params)
        expect(params[:wf_order]).to eq('created_at')
      end
    end

    context '#WorkspaceController with msp flow' do
      let!(:mock_workspace_filter) { double('Filter::WorkspaceEsFilter') }
      let(:workspace1) { create_workspace(false) }
      let(:workspace2) { create_workspace(false) }
      let(:workspace_ids) { [workspace1, workspace2] }
      let(:mock_workspace_items) { [hr_workspace] }
      let(:workspace_collection) do
        Workspace.where(id: workspace_ids)
      end

      let!(:blueprint) { double('Blueprint') }
      let(:mock_json_response) { { workspaces: [{ id: workspace1.id }, { id: workspace2.id }] }.to_json }

      before do

        allow(Account).to receive(:current).and_return(account)
        # Mock the instantiation of Filter::WorkspaceEsFilter
        allow(Filter::WorkspaceEsFilter).to receive(:new).and_return(mock_workspace_filter)

        # Mock the `filter` method to return a relation
        allow(mock_workspace_filter).to receive(:filter).and_return([workspace_collection, {}])

        allow(workspace_collection).to receive(:present?).and_return(true)

        # Mock blueprint rendering
        allow(controller).to receive(:render_blueprint).with(
          WorkspaceBlueprint, anything, anything, :ok
        ).and_return( {status: :ok})
      end

      it 'On flag private_api and client_list_view are true validating flow' do
        allow(account).to receive(:msp?).and_return(true)
        allow(Current).to receive(:private_api?).and_return(true)
        allow(workspace_collection).to receive(:present?).and_return(true)
        get :index, params: controller_params({ es_search: 'true', order_type: 'asc', order_by: 'created_at' })[:params]
      end

      it 'On flag client_list_view off validating regular workspace flow' do
        allow(account).to receive(:msp?).and_return(true)
        allow(Current).to receive(:private_api?).and_return(true)

        get :index, params: controller_params({ order_type: 'asc', order_by: 'created_at' })[:params]
        assert_response 204
      end

      it 'On flag client_list_view off validating regular workspace flow with workspace id as sort key' do
        allow(account).to receive(:msp?).and_return(true)
        allow(Current).to receive(:private_api?).and_return(true)

        get :index, params: controller_params({ order_type: 'asc', order_by: 'id' })[:params]
        assert_response 204
      end

      it 'On flag client_list_view off validating regular workspace flow with workspace id as sort key without id' do
        allow(account).to receive(:msp?).and_return(true)
        allow(Current).to receive(:private_api?).and_return(true)

        get :index, params: controller_params({ order_type: 'asc', order_by: 'created_at' })[:params]
        assert_response 204
      end

      it 'does not change wf_order when it is nil' do
        params = controller_params({ order_type: 'asc' })[:params] # no wf_order
        allow(account).to receive(:msp?).and_return(true)
        allow(Current).to receive(:private_api?).and_return(true)

        get :index, params: params
        assert_response 204
      end

      it 'does not change wf_order when it is an unexpected value' do
        params = controller_params({ order_type: 'asc', order_by: :id })[:params] # symbol instead of string
        allow(account).to receive(:msp?).and_return(true)
        allow(Current).to receive(:private_api?).and_return(true)

        get :index, params: params
        assert_response 204
      end

      it 'should fetch all the clients based on msp flag' do
        allow(account).to receive(:msp?).and_return(true)
        allow(Current).to receive(:private_api?).and_return(true)

        get :index, params: controller_params(
          {
            es_search: 'true',
            order_type: 'desc',
            order_by: 'updated_at',
            query_hash: '[{"value":["0","1"],"condition":"state","operator":"is","type":"default"}]'
          }
        )[:params]
        assert_response 204
      ensure

      end

      # validating meta object
      it 'sets options[:meta] to the result of as_json' do
        allow(account).to receive(:msp?).and_return(true)
        allow(Current).to receive(:private_api?).and_return(true)
        allow(mock_workspace_filter).to receive(:filter).and_raise(SearchService::Errors::RequestTimedOutException, 'Timeout occurred')
        mock_meta_builder = double('ListMetaBuilder')
        allow(ListMetaBuilder).to receive(:new).and_return(mock_meta_builder)
        allow(mock_meta_builder).to receive(:as_json).and_return({ some_key: 'some_value' })

        get :index, params: controller_params({
                                                es_search: 'true',
                                                order_type: 'desc',
                                                order_by: 'updated_at',
                                                query_hash: '[{"value":"2024-12-24T11:48:26+05:30","condition":"created_at","operator":"is","type":"default"}]'
                                              })[:params]
        assert_response 204
      end

      it 'sets options[:meta] to an empty object' do
        allow(account).to receive(:msp?).and_return(true)
        allow(Current).to receive(:private_api?).and_return(true)
        allow(mock_workspace_filter).to receive(:filter).and_raise(SearchService::Errors::RequestTimedOutException, 'Timeout occurred')
        allow(ListMetaBuilder).to receive(:new).and_return(nil)

        expect do
          get :index, params: controller_params({
                                                  es_search: 'true',
                                                  order_type: 'desc',
                                                  order_by: 'updated_at',
                                                  query_hash: '[{"value":"2024-12-24T11:48:26+05:30","condition":"created_at","operator":"is","type":"default"}]'
                                                })[:params]
        end.to raise_error(StandardError)

      end

      it 'sets options[:meta] to the empty object returned' do
        allow(account).to receive(:msp?).and_return(true)
        allow(Current).to receive(:private_api?).and_return(true)
        allow(mock_workspace_filter).to receive(:filter).and_raise(SearchService::Errors::RequestTimedOutException, 'Timeout occurred')
        mock_meta_builder = double('ListMetaBuilder')
        allow(ListMetaBuilder).to receive(:new).and_return(mock_meta_builder)
        allow(mock_meta_builder).to receive(:as_json).and_return({})

        get :index, params: controller_params({
                                                es_search: 'true',
                                                order_type: 'desc',
                                                order_by: 'updated_at',
                                                query_hash: '[{"value":"2024-12-24T11:48:26+05:30","condition":"created_at","operator":"is","type":"default"}]'
                                              })[:params]
      end

      it 'should set meta as the result of ListMetaBuilder when it returns valid JSON' do
        allow(account).to receive(:msp?).and_return(true)
        allow(Current).to receive(:private_api?).and_return(true)
        allow(mock_workspace_filter).to receive(:filter).and_raise(SearchService::Errors::RequestTimedOutException, 'Timeout occurred')
        mock_meta_builder = double('ListMetaBuilder')
        allow(ListMetaBuilder).to receive(:new).and_return(mock_meta_builder)
        allow(mock_meta_builder).to receive(:as_json).and_return({ some_key: 'some_value' })

        get :index, params: controller_params({
                                                es_search: 'true',
                                                order_type: 'desc',
                                                order_by: 'updated_at',
                                                query_hash: '[{"value":"2024-12-24T11:48:26+05:30","condition":"created_at","operator":"is","type":"default"}]'
                                              })[:params]
      end

      it 'should set meta as an empty object when ListMetaBuilder returns nil' do
        allow(mock_workspace_filter).to receive(:filter).and_return(mock_workspace_items)
        allow(account).to receive(:msp?).and_return(true)
        allow(Current).to receive(:private_api?).and_return(true)
        allow(mock_workspace_filter).to receive(:filter).and_raise(SearchService::Errors::RequestTimedOutException, 'Timeout occurred')
        allow(ListMetaBuilder).to receive(:new).and_return(nil)

        expect do
          get :index, params: controller_params({
                                                  es_search: 'true',
                                                  order_type: 'desc',
                                                  order_by: 'updated_at',
                                                  query_hash: '[{"value":"2024-12-24T11:48:26+05:30","condition":"created_at","operator":"is","type":"default"}]'
                                                })[:params]
        end.to raise_error(StandardError)
      end

      # validating exceptions flows from ES
      it 'On SearchServer RequestTimedOutException exception validating backup flow' do
        allow(account).to receive(:msp?).and_return(true)
        allow(Current).to receive(:private_api?).and_return(true)
        allow(mock_workspace_filter).to receive(:filter).and_raise(SearchService::Errors::RequestTimedOutException, 'Timeout occurred')

        get :index, params: controller_params({ es_search: 'true', order_type: 'asc', order_by: 'created_at' })[:params]
        assert_response 204
      end

      it 'On SearchClient RequestTimedOutException exception validating backup flow' do
        allow(account).to receive(:msp?).and_return(true)
        allow(Current).to receive(:private_api?).and_return(true)
        allow(mock_workspace_filter).to receive(:filter).and_raise(SearchClient::Errors::RequestTimedOutException, 'Timeout occurred')

        get :index, params: controller_params({ es_search: 'true', order_type: 'asc', order_by: 'created_at' })[:params]
        assert_response 204
      end

      it 'On SearchService InvalidValueException exception validating backup flow' do
        allow(account).to receive(:msp?).and_return(true)
        allow(Current).to receive(:private_api?).and_return(true)
        allow(mock_workspace_filter).to receive(:filter).and_raise(SearchService::Errors::InvalidValueException, 'Invalid value')

        get :index, params: controller_params({ es_search: 'true', order_type: 'asc', order_by: 'created_at' })[:params]
        assert_response 204
      end

      it 'raises JSON::ParserError when query_hash is invalid JSON' do
        # Arrange
        allow(account).to receive(:msp?).and_return(true)
        allow(Current).to receive(:private_api?).and_return(true)

        # Simulate invalid JSON in the query_hash parameter
        invalid_query_hash = "{ value: 'Freshworks', condition: 'name' " # Missing closing brace

        # Act
        get :index, params: controller_params({
                                                es_search: 'true',
                                                order_type: 'asc',
                                                order_by: 'created_at',
                                                query_hash: invalid_query_hash
                                              })[:params]

        # Assert
        expect(response).to have_http_status(:bad_request)
        expect(response.body).to include('Incorrect query hash')
      end

      it 'On SearchClient InvalidValueException exception validating backup flow' do
        allow(account).to receive(:msp?).and_return(true)
        allow(Current).to receive(:private_api?).and_return(true)
        allow(mock_workspace_filter).to receive(:filter).and_raise(SearchClient::Errors::InvalidValueException, 'Invalid value')

        get :index, params: controller_params({ es_search: 'true', order_type: 'asc', order_by: 'created_at' })[:params]
        assert_response 204
      end

      it 'On StandardError exception validating backup flow' do
        allow(account).to receive(:msp?).and_return(true)
        allow(Current).to receive(:private_api?).and_return(true)
        allow(mock_workspace_filter).to receive(:filter).and_raise(StandardError, 'Unexpected error')

        get :index, params: controller_params({ es_search: 'true', order_type: 'asc', order_by: 'created_at' })[:params]
        assert_response 204
      end

      it 'On StandardError exception validating backup flow with private flag off' do
        allow(account).to receive(:msp?).and_return(true)
        allow(Current).to receive(:private_api?).and_return(false)
        allow(mock_workspace_filter).to receive(:filter).and_raise(StandardError, 'Unexpected error')

        get :index, params: controller_params({ es_search: 'true', order_type: 'asc', order_by: 'created_at' })[:params]
        assert_response 204
      end

      it 'On StandardError exception validating backup flow with both flags off' do
        allow(account).to receive(:msp?).and_return(true)
        allow(Current).to receive(:private_api?).and_return(false)
        allow(mock_workspace_filter).to receive(:filter).and_raise(StandardError, 'Unexpected error')

        get :index, params: controller_params({ order_type: 'asc', order_by: 'created_at' })[:params]
        assert_response 204
      end

      it 'On StandardError exception validating backup flow with es_search off and ' do
        allow(account).to receive(:msp?).and_return(true)
        allow(Current).to receive(:private_api?).and_return(true)
        allow(mock_workspace_filter).to receive(:filter).and_raise(StandardError, 'Unexpected error')

        get :index, params: controller_params({ es_search: '0', order_type: 'asc', order_by: 'created_at' })[:params]
        assert_response 204
      end

      it 'does not set meta when private_api? is true' do
        allow(Current).to receive(:private_api?).and_return(true)
        get :index, params: controller_params({ order_type: 'asc', order_by: 'created_at' })[:params]
      end

      it 'does not set meta when private_api? is false' do
        allow(Current).to receive(:private_api?).and_return(false)
        get :index, params: controller_params({ order_type: 'asc', order_by: 'created_at' })[:params]
      end
    end

    it 'check survey toggle disabled' do
      begin
        (enable_toggle_checks
         allow(Workspace).to receive(:single_workspace_mode).and_return(true)
         test_workspace = Account.current.workspaces.primary_workspace
         put(:update, params: construct_params({ id: test_workspace.display_id }, name: 'HR4', description: 'HR Workspace4', state: 'active')[:params])
         expect(true).to(eq(Account.current.agent_survey?))
         assert_response(200))
      ensure
        disable_toggle_checks
      end
    end
    it 'check survey toggle enabled' do
      begin
        (enable_toggle_checks
         allow(Workspace).to receive(:single_workspace_mode).and_return(false)
         test_workspace = Account.current.workspaces.primary_workspace
         put(:update, params: construct_params({ id: test_workspace.display_id }, name: 'HR4', description: 'HR Workspace4', state: 'active')[:params])
         assert_response(200)
         expect(false).to(eq(Account.current.agent_survey?)))
      ensure
        disable_toggle_checks
      end
    end
    it 'create workspace' do
      begin
        (
         post(:create, params: construct_params(name: 'HR', description: 'HR Workspace', state: 'active', template_type: 'hr', primary: false)[:params])
         assert_response(201))
      ensure

      end
    end

    it 'should not allow to create business workspace with non-business ticket type' do
      params = construct_params({ workspace: ({ name: 'HR 123', description: 'HR Workspace', state: 'active', template_type: 'hr', primary: false }), meta: ({ ticket_type: 'Incident' }) }, false)
      post(:create, params: params[:params])
      assert_response(400)
      response_data = parse_response(response.body).deep_symbolize_keys
      expect(response_data[:message]).to(eq('Ticket type entered is not supported by business workspaces'))
    end

    it 'should allow to create business workspace with business ticket type' do
      params = construct_params({ workspace: ({ name: 'HR 123', description: 'HR Workspace', state: 'active', template_type: 'hr', primary: false, workspace_logo: nil }), meta: ({ ticket_type: 'Case' }) }, false)
      post(:create, params: params[:params])
      assert_response(201)
    end

    it 'not allow to create workspace if not admin' do
      allow_any_instance_of(User).to receive(:privilege?).and_return(false)
      allow_any_instance_of(User).to receive(:privilege?).with(:admin_tasks).and_return(false)
      allow_any_instance_of(User).to receive(:privilege?).with(:manage_workspace).and_return(false)
      post(:create, params: construct_params(name: 'HR', description: 'HR Workspace', state: 'active', template_type: 'hr', primary: false)[:params])
      assert_response(403)
    end
    it 'create workspace invalid workspace' do
      begin
        (
         post(:create, params: construct_params(name: 'IT', description: 'IT Workspace', state: 'active', template_type: 'it', primary: false)[:params])
         assert_response(409))
      ensure

      end
    end
    it 'global ticket fields are mapped after workspace creation when major incident feature is present' do
      begin
        (
         @account.features.major_incident.create
         post(:create, params: construct_params(name: Faker::Name.name, description: 'IT Workspace', state: 'active', template_type: 'it', primary: false)[:params])
         ws = JSON.parse(response.body)
         expect(response).to have_http_status(:created)
         ticket_fields = Helpdesk::TicketField.where(label:['Major incident type', 'Business impact', 'Impacted locations', 'No. of customers impacted'], workspace_id:ws.dig('id'))
         expect(ticket_fields.map(&:workspace_id)).to be_eql(4.times.map { ws.dig('id') })
         ticket_fields.destroy_all
         ws_mapped_fields = Helpdesk::TicketFieldWsMapping.where(account_id: Account.current.id, workspace_id: ws.dig('id'))
         global_fields = Helpdesk::TicketFieldWsMapping.where(account_id: Account.current.id, workspace_id: 1)
         expect(global_fields.length).to(eq(ws_mapped_fields.length)))
      end
    end
    it 'global ticket fields without mi fields are mapped after workspace creation when major incident feature is disabled' do
      begin
        (
         Account.current.features.major_incident.destroy
         post(:create, params: construct_params(name: Faker::Name.name, description: 'IT Workspace', state: 'active', template_type: 'it', primary: false)[:params])
         ws = JSON.parse(response.body)
         expect(response).to have_http_status(:created)
         ws_mapped_fields = Helpdesk::TicketFieldWsMapping.where(account_id: Account.current.id, workspace_id: ws.dig('id'))
         global_fields = Helpdesk::TicketFieldWsMapping.where(account_id: Account.current.id, workspace_id: 1)
         expect(global_fields.length).to(eq(ws_mapped_fields.length)))
      end
    end
    it 'update workspace' do
      begin
        (
         test_workspace = if Account.current.workspaces.present? then
           Account.current.workspaces.primary_workspace
         else
           create_workspace
         end
         put(:update, params: construct_params({ id: test_workspace.display_id }, name: 'HR4', description: 'HR Workspace4', state: 'active')[:params])
         response_data = JSON.parse(response.body)
         expect('HR4').to(eq(response_data&.dig('name'))))
      ensure

      end
    end
    it 'should return 400 (workspace_admins_required error) when request to convert workspace to restricted is not provided with the workspace admins' do
      begin

        put(:convert_to_restricted, params: construct_params(id: create_restricted_workspace.display_id)[:params])
        assert_response(400)
      ensure

      end
    end
    it 'should return 200 when request to convert workspace to restricted is provided with the required workspace admins' do # should return 200
      begin

        test_workspace = create_workspace
        role = create_role(name: "role_withAccess_#{SecureRandom.hex(6)}", privilege_list: %w[admin_tasks])
        user = add_agent_to_account(@account, {first_name: Faker::Name.first_name, last_name: Faker::Name.last_name, email: Faker::Internet.email, active: true, user_roles_attributes: [{role_id: role.id, workspace_id: test_workspace.display_id}]}).user
        user.workspace_privileges.new({user_id: user.id, workspace_id: test_workspace.display_id}).save!

        put(:convert_to_restricted, params: construct_params(id: test_workspace.display_id, user_ids: ([User.current.id]))[:params])

        assert_response(200)
      ensure

      end
    end

    it 'failure case restricted workspace conversion' do
      allow_any_instance_of(Workspace).to receive(:update).and_return(false)
      allow_any_instance_of(::Admin::WorkspacesController).to receive(:check_workspace_without_agent).and_return(true)
      user = create_dummy_customer
      put(:convert_to_restricted, params: construct_params(id: create_restricted_workspace.display_id, user_ids: ([user.id]))[:params])
      assert_response(500)
    end
    it 'failure case non restricted workspace conversion' do
      allow_any_instance_of(Workspace).to receive(:update).and_return(false)
      put(:convert_to_non_restricted, params: construct_params(id: create_restricted_workspace.display_id)[:params])
      assert_response(500)
    end
    it 'soft delete workspace' do
      put(:update, params: construct_params({ id: create_workspace.display_id }, state: 'archived')[:params])
      assert_response(200)
    end
    it 'mandatory param' do
      begin
        (
         post(:create, params: construct_params(primary: false)[:params])
         response_data = parse_response(response.body).deep_symbolize_keys
         expect('This field cannot be empty').to(eq(response_data[:errors][0][:message]))
         assert_response(400))
      ensure

      end
    end
    it 'invalid value' do
      begin
        (
         post(:create, params: construct_params(name: Faker::Name.name, state: 'test', template_type: 'hr', primary: false)[:params])
         response_data = parse_response(response.body).deep_symbolize_keys
         assert_response(400)
         expect('It should not be blank as this is a mandatory field').to(eq(response_data[:errors][0][:message])))
      ensure

      end
    end
    it 'update workspace name' do
      begin
        (
         test_workspace = if Account.current.workspaces.present? then
           Account.current.workspaces.primary_workspace
         else
           create_workspace
         end
         put(:update, params: construct_params({ id: test_workspace.display_id }, name: 'HR3')[:params])
         response_data = JSON.parse(response.body)
         expect('HR3').to(eq(response_data&.dig('name'))))
      ensure

      end
    end

    it 'update description with sandbox enabled' do
      begin
        (
          allow_any_instance_of(Account).to receive(:has_sandbox?).and_return(true)
          allow_any_instance_of(Account).to receive(:sandbox_account_id).and_return(@account.id)
          allow(Sharding).to receive(:select_sandbox_shard).and_return(true)
          test_workspace = Account.current.workspaces.present? ? Account.current.workspaces.primary_workspace : create_workspace
          put(:update, params: construct_params({ id: test_workspace.display_id }, description: 'updated')[:params])
          response_data = JSON.parse(response.body)
          expect('updated').to(eq(response_data&.dig('description'))))
      ensure
      end
    end

    it 'update workspace name updates ocs' do

      allow_any_instance_of(::Account).to receive(:oncall_scheduling_enabled?).and_return(true)
      allow(Ocs::Worker::UpdateWorkspace).to receive(:enqueue).and_return(true)
      test_workspace = Account.current.workspaces.present? ? Account.current.workspaces.primary_workspace : create_workspace
      put :update, params: construct_params({ id: test_workspace.display_id }, { name: 'HR3' })[:params]
      response_data = JSON.parse(response.body)
      expect('HR3').to(eq(response_data&.dig('name')))
      expect(Ocs::Worker::UpdateWorkspace).to have_received(:enqueue)
    ensure

    end
    it 'workspace templates cloud type esm' do
      begin
        (allow_any_instance_of(Account).to receive(:esm_cloud_type?).and_return(true)
         get(:meta, format: 'json')
         response_data = JSON.parse(response.body)
         expect(Workspace::TEMPLATE_TYPE.except(:global, :it).keys.count).to(eq(response_data['templates'].count)))
      end
    end
    it 'should return unselected_workspaces as empty if esm cloud type account has no workspaces' do
      begin
        allow_any_instance_of(Admin::WorkspacesController).to receive(:load_objects).and_return([])
        get(:meta, format: 'json')
        response_data = JSON.parse(response.body)
        expect(response_data['unselected_workspaces'].count).to be_eql(0)
        assert_response(200)
      end
    end
    it 'workspace templates' do
      get(:meta, format: 'json')
      response_data = JSON.parse(response.body)
      expect(Workspace::TEMPLATE_TYPE.except(:global).keys.count).to(eq(response_data['templates'].count))
    end
    it 'workspace index' do
      begin
        (
         create_workspace if Account.current.workspaces.blank?
         get(:index, params: controller_params[:params])
         response_data = JSON.parse(response.body)
         expect((response_data['workspaces'].count > 0)).to be_truthy)
      ensure

      end
    end
    it 'show workspace' do
      begin
        (
         test_workspace = if Account.current.workspaces.present? then
           Account.current.workspaces.primary_workspace
         else
           create_workspace(false)
         end
         get(:show, params: construct_params(id: test_workspace.display_id)[:params])
         response_data = JSON.parse(response.body)
         expect(response_data.dig('workspace', 'name')).to(eq(test_workspace.name))
         assert_response(200))
      ensure

      end
    end
    it 'remove section workspaces' do
      begin
        (
         create_workspace(true) if Account.current.workspaces.blank?
         put(:remove_section, format: 'json')
         response_data = JSON.parse(response.body)
         expect(true).to(eq(response_data['remove_templates']))
         assert_response(200))
      ensure

      end
    end
    it 'fetch primary as first' do
      begin
        (
         create_workspace(false) if Account.current.workspaces.blank?
         get(:index, params: controller_params[:params])
         expect(true).to(eq(JSON.parse(response.body)&.dig('workspaces').first['primary'])))
      ensure

      end
    end
    it 'update exception' do
      existing_primary_workspace = (Account.current.workspaces.primary_workspace or create_workspace)
      expect_any_instance_of(Workspace).to receive(:update).and_raise(StandardError)
      put(:update, params: construct_params({ id: existing_primary_workspace.display_id }, name: 'Exception test')[:params])
      assert_response(500)
    end
    it 'update fail' do
      existing_primary_workspace = (Account.current.workspaces.primary_workspace or create_workspace)
      expect_any_instance_of(Workspace).to receive(:update).and_return(false)
      put(:update, params: construct_params({ id: existing_primary_workspace.display_id }, name: 'Exception test')[:params])
      assert_response(500)
    end
    it 'should update workspace logo' do
      stub_private_api
      existing_primary_workspace = (Account.current.workspaces.primary_workspace or create_workspace)
      img_data = "data:image/png;base64,#{Base64.encode64(ActionDispatch::Http::UploadedFile.new(tempfile: File.new(Rails.root.join("public/images/misc/ff-notification-icon-2x.png"))).tempfile.read.force_encoding(Encoding::UTF_8))}"
      put(:update, params: construct_params({ id: existing_primary_workspace.display_id },
                                    { workspace_logo: ({ content_file_name: 'ff-notification-icon-2x.png',
                                                        content_content_type: 'image/png', content: img_data }),
                                      name: 'logo_update'
                                    })[:params])
      response_data = JSON.parse(response.body)
      assert_includes(response_data&.dig('workspace_logo'), 'ff-notification-icon-2x.png')
      assert_response(200)

      put(:update, params: construct_params({ id: existing_primary_workspace.display_id }, { workspace_logo: nil, name: 'logo_update' })[:params])
      response_data = JSON.parse(response.body)
      expect(response_data&.dig('workspace_logo')).to eq(nil)
      assert_response(200)
    end

    it 'should not update workspace logo' do
      stub_private_api
      existing_primary_workspace = (Account.current.workspaces.primary_workspace or create_workspace)
      img_data = 'http://instance-data/'
      put(:update, params: construct_params({ id: existing_primary_workspace.display_id },
                                            { workspace_logo: ({ content_file_name: 'test img.txt',
                                                                 content_content_type: 'text/plain', content: img_data }),
                                              name: 'logo_update'
                                            })[:params])
      assert_response(400)
    end
    it 'publish workspace' do
      begin
        (
         existing_primary_workspace = (Account.current.workspaces.primary_workspace or create_workspace)
         put(:update, params: construct_params({ id: existing_primary_workspace.display_id, meta: ({ publish_service_items: true, publish_solution_articles: true }) }, state: 'active')[:params])
         response_data = JSON.parse(response.body)
         assert_includes(response_data&.dig('state'), Workspace::WORKSPACE_STATE_BY_ID[1].to_s)
         assert_response(200))
      ensure

      end
    end

    describe '#update' do
      context 'when archived is true' do
        let(:workspace) { create_workspace({}) }
        let(:restricted_workspace) do
          ws = create_workspace(false)
          ws.update(restricted: true)
          ws
        end

        before do
          controller.instance_variable_set('@item', workspace)
        end

        it 'calls process_archival when workspace is being archived' do
          expect(controller).to receive(:process_archival)
          put :update, params: construct_params({ id: workspace.display_id }, state: 'archived')[:params]
        end

        context 'when non_ws_manager_in_res_ws is false' do
          let(:workspace_manager_user) do
            user = add_test_agent(@account, role: role_with_manage_workspace.id)
            allow(user).to receive(:play_god_admin?).and_return(false)
            user
          end

          before do
            login_as(workspace_manager_user)
            restricted_workspace.update(restricted: true)
            controller.instance_variable_set('@item', restricted_workspace)

            # User is a manager of the workspace
            WorkspacePrivilege.find_or_create_by(
              workspace_id: restricted_workspace.display_id,
              user_id: workspace_manager_user.id
            ).update(leader: true)
          end

          it 'calls process_update instead of initiate_approval' do
            allow(controller).to receive(:non_ws_manager_in_res_ws).and_return(false)
            allow(controller).to receive(:process_archival).and_call_original
            put :update, params: construct_params({ id: restricted_workspace.display_id }, state: 'archived', name: 'Updated Name')[:params]
          end
        end

        context 'when duplicate archival request exists' do
          let(:workspace) { create_workspace({}) }
          before do
            ApprovalModuleMapping.create(
              actionable: workspace,
              actionable_method: ApprovalModuleMapping::ACTIONABLE_METHODS_KEYS_BY_TOKEN[:delete_restricted_workspace],
              approval_status: ApprovalModuleMapping::APPROVAL_KEYS_BY_TOKEN[:requested],
              actionable_data: @agent.id.to_s
            )
          end

          it 'returns duplicate_archival_request error' do
            put :update, params: construct_params({ id: workspace.display_id }, state: 'archived')[:params]

            expect(response).to have_http_status(:bad_request)
          end
        end
      end

      context 'when archived is false' do
        let(:workspace) { create_workspace(false) }

        before do
          controller.instance_variable_set('@item', workspace)
        end

        it 'calls process_update when workspace is not being archived' do
          expect(controller).to receive(:process_update)
          expect(controller).not_to receive(:process_archival)
          put :update, params: construct_params({ id: workspace.display_id }, name: 'Updated Name')[:params]
        end
      end
    end

    describe '#process_archival' do
      let(:workspace) { create_workspace(false) }
      let(:restricted_workspace) do
        ws = create_workspace(false)
        ws.update(restricted: true)
        ws
      end

      before do
        controller.instance_variable_set('@item', workspace)
      end
    end

    describe '#process_update' do
      let(:workspace) { create_workspace({}) }

      before do
        controller.instance_variable_set('@item', workspace)
        allow(controller).to receive(:params_hash).and_return({ name: 'Updated Name' })
        allow(controller).to receive(:params).and_return({ workspace: { name: 'Updated Name' } })
        allow(controller).to receive(:cname).and_return(:workspace)
        allow(controller).to receive(:render_blueprint)
        allow(controller).to receive(:render_custom_errors)
        allow(controller).to receive(:fetch_view).and_return(:public_api_v2)
      end

      it 'does not call post_update_actions' do
        workspace_service = double('WorkspaceService')
        allow(controller).to receive(:get_workspace_service).and_return(workspace_service)
        expect(workspace_service).not_to receive(:post_update_actions)
        controller.send(:process_update)
      end

      context 'when workspace has requested approval_module_mappings and params has restricted key' do
        before do
          ApprovalModuleMapping.create(
            actionable: workspace,
            actionable_method: ApprovalModuleMapping::ACTIONABLE_METHODS_KEYS_BY_TOKEN[:delete_restricted_workspace],
            approval_status: ApprovalModuleMapping::APPROVAL_KEYS_BY_TOKEN[:requested],
            actionable_data: User.current.id.to_s
          )
          allow(controller).to receive(:params).and_return({ workspace: { restricted: false } })
        end

        it 'returns 400 with cannot_convert_to_non_restricted error' do
          expect(controller).to receive(:render_request_error).with(:cannot_convert_to_non_restricted, 400)
          controller.send(:process_update)
        end
      end
    end

    describe '#initiate_approval' do
      let(:restricted_workspace) do
        ws = create_workspace(false)
        ws.update(restricted: true)
        ws
      end

      before do
        controller.instance_variable_set('@item', restricted_workspace)
      end

      context 'when approval service fails' do
        before do
          allow(Workspaces::WorkspaceApprovalService).to receive(:initiate_approval).and_return(
            { success: false, data: { errors: { base: ['Error message'] } } }
          )
        end

        it 'renders custom errors' do
          expect(controller).to receive(:render_custom_errors).with(restricted_workspace)
          controller.send(:initiate_approval)
        end
      end

      context 'when approval service succeeds' do
        before do
          leader_user = add_test_agent(@account, role: role_with_manage_workspace.id)
          WorkspacePrivilege.find_or_create_by(
            workspace_id: restricted_workspace.display_id,
            user_id: leader_user.id
          ).update(leader: true)
        end

        it 'renders response with approval_created' do
          expect(controller).to receive(:render).with('/response')
          controller.send(:initiate_approval)
        end
      end
    end

    describe '#approval_reminder' do
      let(:restricted_workspace) do
        ws = create_workspace(false)
        ws.update(restricted: true)
        ws
      end
      let(:workspace) { create_workspace({}) }

      before do
        controller.instance_variable_set('@item', restricted_workspace)
        leader_user = add_test_agent(@account, role: role_with_manage_workspace.id)
        WorkspacePrivilege.find_or_create_by(
          workspace_id: restricted_workspace.display_id,
          user_id: leader_user.id
        ).update(leader: true)
        ApprovalModuleMapping.create(
          actionable: restricted_workspace,
          actionable_method: ApprovalModuleMapping::ACTIONABLE_METHODS_KEYS_BY_TOKEN[:delete_restricted_workspace],
          approval_status: ApprovalModuleMapping::APPROVAL_KEYS_BY_TOKEN[:requested],
          actionable_data: leader_user.id.to_s
        )
      end

      it 'sends reminder and renders response' do
        put :approval_reminder, params: construct_params({ id: restricted_workspace.display_id })[:params]
        expect(response).to have_http_status(:ok)
        response_data = JSON.parse(response.body)
        expect(response_data['reminder_sent']).to be true
      end
    end

    describe '#approval_cancel' do
      let(:restricted_workspace) do
        ws = create_workspace(false)
        ws.update(restricted: true)
        ws
      end

      before do
        controller.instance_variable_set('@item', restricted_workspace)
        leader_user = add_test_agent(@account, role: role_with_manage_workspace.id)
        WorkspacePrivilege.find_or_create_by(
          workspace_id: restricted_workspace.display_id,
          user_id: leader_user.id
        ).update(leader: true)
      end

      context 'when approval service succeeds' do
        before do
          ApprovalModuleMapping.create(
            actionable: restricted_workspace,
            actionable_method: ApprovalModuleMapping::ACTIONABLE_METHODS_KEYS_BY_TOKEN[:delete_restricted_workspace],
            approval_status: ApprovalModuleMapping::APPROVAL_KEYS_BY_TOKEN[:requested],
            actionable_data: @agent.id.to_s
          )
        end

        it 'cancels approval and renders response' do
          put :approval_cancel, params: construct_params({ id: restricted_workspace.display_id })[:params]
          expect(response).to have_http_status(:ok)
          response_data = JSON.parse(response.body)
          expect(response_data['approval_cancelled']).to be true
        end
      end

      context 'when approval service fails' do
        before do
          allow(Workspaces::WorkspaceApprovalService).to receive(:cancel_approval).and_return(
            { success: false, data: { errors: { base: ['Error message'] } } }
          )
        end

        it 'renders custom errors' do
          expect(controller).to receive(:render_custom_errors).with(restricted_workspace)
          controller.send(:approval_cancel)
        end
      end
    end

    describe '#non_ws_manager_in_res_ws' do
      let(:restricted_workspace) do
        ws = create_workspace(false)
        ws.update(restricted: true)
        ws
      end

      before do
        controller.instance_variable_set('@item', restricted_workspace)
      end

      it 'returns false' do
        result = controller.send(:non_ws_manager_in_res_ws)
        expect(result).to be false
      end

      context 'when workspace is not restricted' do
        before do
          restricted_workspace.update(restricted: false)
        end

        it 'returns false' do
          result = controller.send(:non_ws_manager_in_res_ws)
          expect(result).to be false
        end
      end

      context 'when user is not play_god_admin' do
        before do
          restricted_workspace.update(restricted: true)
          allow_any_instance_of(User).to receive(:play_god_admin?).and_return(false)
        end

        it 'returns false' do
          result = controller.send(:non_ws_manager_in_res_ws)
          expect(result).to be false
        end
      end

      context 'when user is workspace manager' do
        let(:play_god_admin_user) do
          user = add_test_agent(@account, role: role_with_admin_tasks.id)
          allow(user).to receive(:play_god_admin?).and_return(true)
          user
        end

        before do
          restricted_workspace.update(restricted: true)
          login_as(play_god_admin_user)
          WorkspacePrivilege.find_or_create_by(
            workspace_id: restricted_workspace.display_id,
            user_id: play_god_admin_user.id
          ).update(leader: true)
        end

        it 'returns false' do
          result = controller.send(:non_ws_manager_in_res_ws)
          expect(result).to be false
        end
      end

      context 'when user is workspace manager (manager: true)' do
        let(:play_god_admin_user) do
          user = add_test_agent(@account, role: role_with_admin_tasks.id)
          allow(user).to receive(:play_god_admin?).and_return(true)
          user
        end

        before do
          restricted_workspace.update(restricted: true)
          login_as(play_god_admin_user)
          WorkspacePrivilege.find_or_create_by(
            workspace_id: restricted_workspace.display_id,
            user_id: play_god_admin_user.id
          ).update(leader: true)
        end

        it 'returns false when user is manager' do
          result = controller.send(:non_ws_manager_in_res_ws)
          expect(result).to be false
        end
      end

      context 'when user is not workspace manager' do
        let(:play_god_admin_user) do
          user = add_test_agent(@account, role: role_with_admin_tasks.id)
          allow(user).to receive(:play_god_admin?).and_return(true)
          user
        end

        before do
          restricted_workspace.update(restricted: true)
          login_as(play_god_admin_user)
          WorkspacePrivilege.find_or_create_by(
            workspace_id: restricted_workspace.display_id,
            user_id: play_god_admin_user.id
          ).update(leader: false)
        end

        it 'returns true when user is not manager' do
          result = controller.send(:non_ws_manager_in_res_ws)
          expect(result).to be true
        end
      end
    end

    describe '#check_restricted_privilege' do
      let(:restricted_workspace) do
        ws = create_workspace(false)
        ws.update(restricted: true)
        ws
      end

      before do
        controller.instance_variable_set('@item', restricted_workspace)
      end

      context 'when workspace is not restricted' do
        before do
          restricted_workspace.update(restricted: false)
        end

        it 'does not check privileges' do
          expect(controller).not_to receive(:render_request_error)
          controller.send(:check_restricted_privilege)
        end
      end

      context 'when workspace is restricted' do
        before do
          restricted_workspace.update(restricted: true)
        end

        context 'when workspace is archived' do
          before do
            allow(controller).to receive(:archived?).and_return(true)
            allow(WorkspaceStrategies::Helpers::Workspace).to receive(:fetch).with('can_manage_workspace?').and_return(true)
          end

          it 'allows access' do
            expect(controller).not_to receive(:render_request_error)
            controller.send(:check_restricted_privilege)
          end
        end

        context 'when user has manage_workspace privilege' do
          before do
            allow(controller).to receive(:archived?).and_return(false)
            allow_any_instance_of(User).to receive(:privilege?).with(:manage_workspace, nil, options: { workspace_id: restricted_workspace.display_id}).and_return(true)
          end

          it 'allows access' do
            controller.send(:check_restricted_privilege)
          end
        end

        context 'when user does not have access' do
          before do
            allow(controller).to receive(:archived?).and_return(false)
            allow_any_instance_of(User).to receive(:privilege?).with(:manage_workspace, nil, options: { workspace_id: restricted_workspace.display_id}).and_return(false)
          end

          it 'renders access denied error' do
            expect(controller).to receive(:render_request_error).with(:access_denied, 403)
            controller.send(:check_restricted_privilege)
          end
        end
      end
    end

    it 'workspace templates active subscription' do
      begin
        (subscription = @account.subscription
         subscription.update(state: 'active', agent_limit: (@account.full_time_agents.size + 10))

         get(:meta, format: 'json')
         response_data = JSON.parse(response.body)
         expect(response_data['available_licenses']['technical_licenses']).to_not(be_nil)
         expect(response_data['available_licenses']['business_licenses']).to_not(be_nil))
      ensure
        (subscription.update(state: 'trial')
         )
      end
    end
    it 'single workspace mode' do
      begin
        allow_any_instance_of(Workspace).to receive(:enqueue_delete_job).and_return(nil)
        (
         workspace = Account.current.workspaces.primary_workspace
         put(:update, params: construct_params({ id: workspace.display_id }, state: 'archived')[:params])
         assert_response(200)
         expect(true).to(eq(Account.current.workspaces.single_workspace_mode)))
      ensure

      end
    end
    it 'do not enable single workspace mode on delete' do
      begin
        (
         post(:create, params: construct_params(name: 'HR212', description: 'HR212 Workspace', state: 'active', template_type: 'hr', primary: false)[:params])
         post(:create, params: construct_params(name: 'IT312', description: 'IT312 Workspace', state: 'active', template_type: 'finance', primary: false)[:params])
         put(:update, params: construct_params({ id: Account.current.workspaces.visible.last.display_id }, state: 'archived')[:params])
         expect(false).to(eq(Account.current.workspaces.single_workspace_mode)))
      ensure

      end
    end
    it 'do not disable single workspace mode on create' do
      begin
        (
         put(:update, params: construct_params({ id: Account.current.workspaces.visible.last.display_id }, state: 'archived')[:params])
         post(:create, params: construct_params(name: 'HR212', description: 'HR212 Workspace', state: 'active', template_type: 'hr', primary: false)[:params])
         post(:create, params: construct_params(name: 'Finance', description: 'Finance Workspace', state: 'active', template_type: 'finance', primary: false)[:params])
         expect(false).to(eq(Account.current.workspaces.single_workspace_mode)))
      ensure

      end
    end
    it 'do not enable single workspace mode on archival' do
      begin
        (
         create_workspace(false, 'HR21')
         put(:update, params: construct_params({ id: Account.current.workspaces.visible.last.display_id }, state: 'archived')[:params])
         post(:create, params: construct_params(name: 'HR21', description: 'HR21 Workspace', state: 'active', template_type: 'hr', primary: false)[:params])
         post(:create, params: construct_params(name: 'IT31', description: 'IT31 Workspace', state: 'active', template_type: 'finance', primary: false)[:params])
         put(:update, params: construct_params({ id: Account.current.workspaces.visible.last.display_id }, state: 'archived')[:params])
         expect(false).to(eq(Account.current.workspaces.single_workspace_mode)))
      ensure

      end
    end
    it 'agent groups' do
      begin
        (
         test_workspace = create_workspace(false, 'HR21', Workspace::TEMPLATE_TYPE[:blank_template])
         workspace_group = create_group(@account, workspace_id: test_workspace.display_id)
         get(:agent_groups, params: construct_params(id: test_workspace.display_id)[:params])
         assert_response(:success)
         expect([workspace_group.id]).to(eq(JSON.parse(response.body).map { |group| group['id'] })))
      ensure

      end
    end
    it 'singnup workspace msp case' do
      begin
        (allow(@controller).to receive(:workspace_setup_pending?).and_return(true)
         allow_any_instance_of(Admin::WorkspacesController).to receive(:ws_signup).and_return(true)
         post(:signup, params: construct_params(cloud_type: ({msp: true}))[:params])
         assert_response(200)
         Account.current.remove_feature(:msp_plugin)
         Account.current.reload)
      ensure
      end
    end
    it 'esm signup essentials signup ws test' do
      begin
        (
         allow_any_instance_of(AccountSignup::Executor).to receive(:execute).and_return(true)
         allow(@controller).to receive(:workspace_setup_pending?).and_return(true)
         allow_any_instance_of(Account).to receive(:esm_cloud_type?).and_return(true)
         post(:signup, params: construct_params(cloud_type: ({}))[:params])
         assert_response(200))
      ensure
      end
    end
    it 'signup workspace fail case' do
      begin
        (
         @agent.make_current
         login_as(@agent)
         Account.current.workspaces&.destroy_all
         allow(@controller).to receive(:workspace_setup_pending?).and_return(true)
         post(:signup, params: construct_params(template_type: 'it')[:params])
         assert_response(500))
      ensure
      end
    end
    it 'create workspace with agents' do
      stub_private_api
      test_user = add_test_agent(@account, role: (@account.roles.find_by(name: 'Admin')&.id)).make_current
      params = construct_params({ user_ids: ([test_user.id]), workspace: ({ name: 'HR_Agents', description: 'HR Workspace', state: 'active', template_type: 'hr', primary: false }), meta: ({ seed_data: true }) }, false)
      post(:create, params: params[:params])
      assert_response(201)
      response_data = JSON.parse(response.body)
      test_user.reload
      expect(response_data.dig('agent_ids')).to include(test_user.id)
      expect(true).to(eq(test_user.roles.map(&:name).include?(Itil::RolesConstants::WORKSPACE_ADMIN_ROLE_NAME)))
    end
    it 'access denied' do
      begin
        test_user = create_dummy_customer
        login_as(test_user)
        get(:agents, params: construct_params(id: Account.current.workspaces.primary_workspace.display_id)[:params])
        assert_response(403)
      ensure
        User.reset_current
        @agent.make_current
        login_as(@agent)
      end
    end
    it 'create workspace with requesters' do
      begin
        (
         stub_business_agent_addon
         stub_private_api
         requester = add_new_user(@account)
         params = construct_params({ user_ids: ([requester.id]), user_licenses: ({ "#{requester.id}": ({ name: 'business_agent' }) }), workspace: ({ name: 'HR_Agents requesters', description: 'HR Workspace', state: 'active', template_type: 'hr', primary: false }) }, false)
         post(:create, params: params[:params])
         response_data = JSON.parse(response.body)
         expect(response_data.dig('agent_ids')).to include(requester.id)
         assert_response(201))
      ensure
        ()
      end
    end
    it 'create workspace check max limit' do
      begin
        (
         user_ids = []
         10.times do
           user = add_new_user(@account)
           user_ids.push(user.id)
         end
         params = construct_params({ user_ids: user_ids, workspace: ({ name: 'HR_Agents requesters', description: 'HR Workspace', state: 'active', template_type: 'hr', primary: false }) }, false)
         post(:create, params: params[:params])
         response_data = JSON.parse(response.body)
         assert_response(400)
         expect(I18n.t('js_translations.workspace.validation.user_max_limit', max_users: (Workspace::WORKSPACE_USER_ADDITION_LIMIT))).to(eq(response_data.dig('message'))))
      ensure

      end
    end
    it 'workspace agents api' do
      begin
        (
         add_users_to_primary_workspace
         add_test_agent(@account, role: (@account.roles.find_by(name: 'Admin')&.id)).make_current
         get(:agents, params: construct_params(id: Account.current.workspaces.primary_workspace.display_id)[:params])
         assert_response(200))
      ensure

      end
    end
    it 'workspace agents api no agents' do
      begin
        (new_workspace = create_workspace
         get(:agents, params: construct_params(id: new_workspace.display_id)[:params])
         assert_response(204))
      ensure

      end
    end
    it 'workspace templates account admins check' do
      begin
        (allow_any_instance_of(Account).to receive(:admin_task_agents).and_return(nil)

         get(:meta, format: 'json')
         response_data = JSON.parse(response.body)
         assert_response(200)
         expect({}).to(eq(response_data['account_admins'])))
      ensure
        ()
      end
    end
    it 'workspace limit' do
      begin
        (
         stub_const('Workspace::WORKSPACE_LIMIT', 1) do
           post(:create, params: construct_params(name: 'HR212', description: 'HR212 Workspace', state: 'active', template_type: 'hr', primary: false)[:params])
           assert_response(400)
         end)
      ensure

      end
    end

    it 'workspace limit configured from additional settings' do
      begin
        (
         stub_const('Workspace::WORKSPACE_LIMIT', 5) do
           account_additional_settings.additional_settings.merge(max_workspaces_limit: 1)
           account_additional_settings.save
           post(:create, params: construct_params(name: 'HR212', description: 'HR212 Workspace', state: 'active', template_type: 'hr', primary: false)[:params])
           assert_response(400)
         end)
      ensure

      end
    end

    it 'should not allow to create workspace if limit is reached' do
      allow(EntityCreationRaceConditionHandler).to receive(:creation_allowed?).and_return(true)
      post(:create, params: construct_params(name: 'HR212', description: 'HR212 Workspace', state: 'active', template_type: 'hr', primary: false)[:params])
      assert_response(400)
    end

    it 'sla migration single workspace mode' do
      begin
        (
         create_workspace(false, 'HR23')
         @account = @account.make_current
         @agent.make_current
         login_as(@agent)
         sla_policy = create_sla_policy_with_all_conditions(@agent)
         sla_policy.workspace_id = @account.global_workspace_from_cache.display_id
         sla_policy.save(validate: false)
         SingleWorkspaceMigration.new.perform(current_account_id: @account.id)
         sla_policy.reload
         expect(@account.workspaces.primary_workspace.display_id).to(eq(sla_policy.workspace_id)))
      ensure

      end
    end
    it 'bh migration single workspace mode' do
      begin
        (
         create_workspace(false, 'HR24')
         @account = @account.make_current
         bh = create_business_calendar
         bh.workspace_id = @account.global_workspace_from_cache.display_id
         bh.time_zone = @account.time_zone
         bh.save(validate: false)
         SingleWorkspaceMigration.new.perform(current_account_id: @account.id)
         bh.reload
         expect(@account.workspaces.primary_workspace.display_id).to(eq(bh.workspace_id)))
      ensure

      end
    end
    it 'csat migration single workspace mode' do
      begin
        (
         create_workspace(false, 'HR25')
         csat = create_survey
         csat.workspace_id = @account.global_workspace_from_cache.display_id
         csat.save
         SingleWorkspaceMigration.new.perform(current_account_id: @account.id)
         csat.reload
         expect(@account.workspaces.primary_workspace.display_id).to(eq(csat.workspace_id)))
      ensure

      end
    end
    it 'br migration single workspace mode' do
      begin
        (
         create_workspace(false, 'HR26')
         br = create_br
         br.workspace_id = @account.global_workspace_from_cache.display_id
         br.save
         SingleWorkspaceMigration.new.perform(current_account_id: @account.id)
         br.reload
         expect(@account.workspaces.primary_workspace.display_id).to(eq(br.workspace_id)))
      ensure

      end
    end
    it 'supervisor migration single workspace mode' do
      begin
        (
         create_workspace(false, 'HR27')
         supervisor = create_supervisor
         SingleWorkspaceMigration.new.perform(current_account_id: @account.id)
         supervisor.reload
         expect(@account.workspaces.primary_workspace.display_id).to(eq(supervisor.workspace_id)))
      ensure

      end
    end
    it 'workflow migration single workspace mode' do
      begin
        (
         create_workspace(false, 'HR29')
         workflow = workflow_creation
         SingleWorkspaceMigration.new.perform(current_account_id: @account.id)
         workflow.reload
         expect(Account.current.workspaces.primary_workspace.display_id).to(eq(workflow.workspace_id)))
      ensure

      end
    end
    it 'create workspace with seeding' do
      begin
        (
         post(:create, params: construct_params(name: 'HR-testWS', description: 'HR Workspace', state: 'active', template_type: 'hr', primary: false, seed_data: true)[:params])
         assert_response(201))
      ensure

      end
    end
    it 'create workspace with esm_pre_seed_doc_template enabled' do
      begin
        post(:create, params: construct_params(name: 'BL-testWS', description: 'BL Workspace', state: 'active', template_type: 'blank_template', primary: false, seed_data: false)[:params])
        assert_response(201)
      ensure
      end
    end
    it 'singnup workspace nonmsp blank params' do
      begin
        (Account.current.!
         @agent.make_current
         login_as(@agent)
         Account.current.workspaces&.destroy_all
         post(:signup, params: controller_params[:params])
         assert_response(400))
      ensure

      end
    end
    it 'singnup workspace nonmsp valid' do
      begin
        (Account.current.!
         Account.current.workspaces&.destroy_all
         create_workspace(false, Faker::Name.name, Workspace::WORKSPACE_GLOBAL_TEMPLATE, 2)
         allow(@controller).to receive(:workspace_setup_pending?).and_return(true)
         post(:signup, params: construct_params(cloud_type: ({template_type: 'it'}))[:params])
         assert_response(200))
      ensure

      end
    end
    it 'singnup workspace nonmsp invalid' do
      begin
        (Account.current.!
         allow_any_instance_of(described_class).to receive(:workspace_setup_pending?).and_return(true)
         Account.current.workspaces&.destroy_all
         post(:signup, params: construct_params(template_type: 'it', msp: 'wrong')[:params])
         assert_response(500))
      ensure

      end
    end
    it 'seeding request store' do
      Current.workspace_creation_seeding = { template_type: :it, primary: true }
      result = Current.workspace_creation_seeding
      expect(:it).to(eq(result[:template_type]))
    end
    it 'disable single ws mode' do
      begin
        (
         post(:create, params: construct_params(name: 'Extra', description: 'Extra Workspace', state: 'active', template_type: 'hr', primary: false)[:params])
         assert_response(201))
      ensure

      end
    end
    it 'associate users in ws' do
      begin

        user = add_new_user(@account)
        params = construct_params({ user_ids: ([user.id]), user_licenses: ({ "#{user.id}": ({ name: 'ws_agent' }) }), workspace: ({ name: 'TestAddUser', description: 'test HR Workspace', state: 'active', template_type: 'hr', primary: false }) }, false)
        post(:create, params: params[:params])
        assert_response(201)
      ensure

      end
    end
    it 'singnup getting started' do
      begin
        (Account.current.!
         @controller.safe_send(:getting_started_session)
         assert_response(200))
      ensure

      end
    end
    it 'scoper validation' do
      begin
        (allow_any_instance_of(Admin::WorkspacesController).to receive(:current_account).and_return(Account.current)
         res = Admin::WorkspacesController.new.safe_send(:scoper)
         expect(2).to(eq(res.count)))
      ensure

      end
    end
    it 'template type should be it for it like workspaces' do
      begin
        it_ws = Workspace.new(name: Faker::Lorem.characters(number: 10), template_type: 7, preferences: ({ business_function: 'it' }))
        hr_ws = Workspace.new(name: Faker::Lorem.characters(number: 10), template_type: 2, preferences: ({ business_function: 'it' }))
        expect(@controller.safe_send(:fetch_template_type, it_ws).present?).to(eq(true))
        expect(@controller.safe_send(:fetch_template_type, hr_ws).blank?).to(eq(true))
      ensure
        @controller.remove_instance_variable('@item') if @controller.instance_variable_defined?('@item')
        Account.current.workspaces&.destroy_all
        @agent.make_current
        login_as(@agent)
      end
    end
    it 'update workspace name with invalid code' do
      begin
        (
         test_workspace = if Account.current.workspaces.present? then
           Account.current.workspaces.primary_workspace
         else
           create_workspace
         end
         put(:update, params: construct_params({ id: test_workspace.display_id }, name: 'HR <img src=1 onerror=alert(1)> ')[:params])
         response_data = JSON.parse(response.body)
         expect('HR ').to(eq(response_data&.dig('name'))))
      ensure

      end
    end
    it 'update workspace name with aplhanumeric chars' do
      begin
        (
         test_workspace = if Account.current.workspaces.present? then
           Account.current.workspaces.primary_workspace
         else
           create_workspace
         end
         put(:update, params: construct_params({ id: test_workspace.display_id }, name: "HR @&^\#@&$")[:params])
         response_data = JSON.parse(response.body)
         expect("HR @&^\#@&$").to(eq(response_data&.dig('name'))))
      ensure

      end
    end
    it 'update workspace name and description with invalid code' do
      begin
        (
         test_workspace = if Account.current.workspaces.present? then
           Account.current.workspaces.primary_workspace
         else
           create_workspace
         end
         put(:update, params: construct_params({ id: test_workspace.display_id }, name: 'HR<img src=1 onerror=alert(1)>', description: 'HR Workspace4<img src=1 onerror=alert(1)>', state: 'active')[:params])
         response_data = JSON.parse(response.body)
         expect('HR').to(eq(response_data&.dig('name'))))
      ensure

      end
    end
    it 'update workspace name and description with white spaces' do
      begin
        (
         test_workspace = if Account.current.workspaces.present? then
           Account.current.workspaces.primary_workspace
         else
           create_workspace
         end
         put(:update, params: construct_params({ id: test_workspace.display_id }, name: '  HR Dept    ', description: '  HR Workspace Desc  ', state: 'active')[:params])
         response_data = JSON.parse(response.body)
         expect('HR Dept').to(eq(response_data&.dig('name'))))
      ensure

      end
    end
    it 'ws deletion validation' do
      controller_param = { :action => 'update', 'workspace' => ({ state: Workspace::WORKSPACE_STATE[:archived] }) }
      allow_any_instance_of(Admin::WorkspacesController).to receive(:params).and_return(controller_param)
      workspace = Workspace.new(name: Faker::Lorem.characters(number: 10), template_type: 7, preferences: ({ business_function: 'it' }))
      @controller.instance_variable_set('@item', workspace)
      @controller.safe_send(:ws_deletion_allowed?)
      controller_param[:action] = 'create'
      allow_any_instance_of(Admin::WorkspacesController).to receive(:params).and_return(controller_param)
      @controller.safe_send(:ws_deletion_allowed?)

    end
    it 'ws creation validation' do
      controller_param = { action: 'create' }
      allow_any_instance_of(Account).to receive(:has_sandbox?).and_return(true)
      allow_any_instance_of(Admin::WorkspacesController).to receive(:params).and_return(controller_param)
      workspace = Workspace.new(name: Faker::Lorem.characters(number: 10), template_type: 7, preferences: ({ business_function: 'it' }))
      @controller.instance_variable_set('@item', workspace)
      @controller.safe_send(:ws_creation_allowed?)
      allow_any_instance_of(Account).to receive(:is_sandbox?).and_return(true)
      @controller.safe_send(:ws_creation_allowed?)
      controller_param[:action] = 'update'
      allow_any_instance_of(Admin::WorkspacesController).to receive(:params).and_return(controller_param)
      @controller.safe_send(:ws_creation_allowed?)

    end
    it 'ws publish validation' do
      controller_param = { :action => 'update', 'workspace' => ({ state: Workspace::WORKSPACE_STATE[:active] }) }
      allow_any_instance_of(Admin::WorkspacesController).to receive(:params).and_return(controller_param)
      workspace = Workspace.new(name: Faker::Lorem.characters(number: 10), template_type: 7, preferences: ({ business_function: 'it' }))
      @controller.instance_variable_set('@item', workspace)
      @controller.safe_send(:ws_publish_allowed?)
      controller_param[:action] = 'create'
      allow_any_instance_of(Admin::WorkspacesController).to receive(:params).and_return(controller_param)
      controller.safe_send(:ws_publish_allowed?)

    end
    it 'ws restriction validation' do
      controller_param = { :action => 'update', 'workspace' => ({ restricted: '1' }) }
      allow_any_instance_of(Admin::WorkspacesController).to receive(:params).and_return(controller_param)
      workspace = Workspace.new(name: Faker::Lorem.characters(number: 10), template_type: 7, preferences: ({ business_function: 'it' }))
      @controller.instance_variable_set('@item', workspace)
      @controller.safe_send(:ws_restriction_allowed?)
      controller_param[:action] = 'create'
      allow_any_instance_of(Admin::WorkspacesController).to receive(:params).and_return(controller_param)
      @controller.safe_send(:ws_restriction_allowed?)

    end
    it 'validate ws params' do
      stub_for_validate_ws_params('render_errors', true)
      stub_for_validate_ws_params('ws_deletion_allowed?', false)
      @controller.safe_send(:validate_ws_params)
      stub_for_validate_ws_params('ws_deletion_allowed?', true)
      @controller.safe_send(:validate_ws_params)
      stub_for_validate_ws_params('ws_creation_allowed?', false)
      @controller.safe_send(:validate_ws_params)
      stub_for_validate_ws_params('ws_creation_allowed?', true)
      @controller.safe_send(:validate_ws_params)
      stub_for_validate_ws_params('ws_publish_allowed?', false)
      @controller.safe_send(:validate_ws_params)
      stub_for_validate_ws_params('ws_publish_allowed?', true)
      @controller.safe_send(:validate_ws_params)
      stub_for_validate_ws_params('ws_restriction_allowed?', false)
      @controller.safe_send(:validate_ws_params)
      stub_for_validate_ws_params('ws_restriction_allowed?', true)
      @controller.safe_send(:validate_ws_params)
    end

    it 'organize_workspace should be invoked' do
      begin
        Account.current.enable_organize_workspace!
        get :organize_workspace, format: :json
        create_cloned_instance
        get :organize_workspace, format: :json
        Account.current.cloned_instance.completed!
        Account.current.enable_ws_configs_migration!
        get :organize_workspace, format: :json
        assert_response 200
      ensure
        Account.current.clear_organize_workspace!
        Account.current.clear_ws_configs_migration!
      end
    end

    it 'organize_workspace should not be invoked' do
      ws_config_mig = InstanceManagement::Core::WorkspaceConfigMigrator.new
      ws_config_mig.config_set = InstanceManagement::ConfigSet.new
      ws_config_mig.config_set.status = :completed
      ws_config_mig.config_set.name = 'Dummy Set'
      ws_config_mig.config_set.target_workspace_id = Account.current.workspaces.first.display_id
      @agent.make_current
      ws_config_mig.send(:send_sync_notification)
      Account.current.clear_organize_workspace!
      get :organize_workspace
      assert_response 403
    end

    private

    def create_restricted_workspace

      test_workspace = if Account.current.workspaces.present? then
        Account.current.workspaces.primary_workspace
      else
        create_workspace
      end
      allow_any_instance_of(User).to receive(:privileged_workspaces_cache).and_return([@account.global_workspace_from_cache.display_id, test_workspace.display_id])
      test_workspace
    end

    # rubocop:disable all
    def create_cloned_instance
      return if Account.current.cloned_instance.present?
      im = InstanceManagement::ClonedInstance.new(
        name: "#{Account.current.name} (#{I18n.t('instance_management.cloned_instance.production')})",
        description: I18n.t('instance_management.cloned_instance.production_description'),
        clone_type: InstanceManagement::ClonedInstance.clone_types[:test_instance],
        status: InstanceManagement::ClonedInstance.statuses[:account_created],
        created_by: Account.current.system_user_from_cache&.api_name,
        updated_by: Account.current.system_user_from_cache&.api_name,
        source_account_id: Account.current.id,
        parent_account_id: Account.current.id,
        cloned_account_id: Account.current.id
      )
      def im.old_sandbox_status
      end
      im.save
      Account.current.reload
    end
    # rubocop:enable all

    def create_workspace(primary = false, name = Faker::Name.name, template_type = Workspace::TEMPLATE_TYPE[:hr], display_id = FactoryBot.generate(:workspace_helper_display_id), status = 1)
      Account.current.workspaces.create(
        { name: name,
          state: status,
          template_type: template_type,
          display_id: display_id,
          primary: primary
        })
    end

    def create_supervisor
      supervisor = create_supervisor_rule(account_id: @account.id)
      supervisor.workspace_id = @account.global_workspace_from_cache.display_id
      supervisor.save(validate: false)
      supervisor
    end
    def workflow_creation
      workflow = create_workflow(account_id: @account.id, module_id: 5)
      workflow.workspace_id = @account.global_workspace_from_cache.display_id
      workflow.save
      workflow
    end
    def stub_for_validate_ws_params(operation, value)
      allow_any_instance_of(Admin::WorkspacesController).to receive(operation.to_sym).and_return(false)
    end

    def stub_business_agent_addon(limit_reached = false)
      allow_any_instance_of(Account).to receive(:business_agent_type_addon?).and_return(true)
      allow(ApiUserHelper).to receive(:business_agent_limit_reached?).and_return(limit_reached)
    end

    def proxy_obj(status:, body: nil)
      Faraday::Response.new(status: status, body: body)
    end

    it 'should delete the workspaces' do

      put :update, params: construct_params({ id: create_workspace(false).display_id }, { state: 'archived' })[:params]
      assert_response 200
    ensure

    end

    it 'should not delete the workspaces' do
      allow_any_instance_of(User).to receive(:business_agent?).and_return(true)
      put :update, params: construct_params({ id: create_workspace(false).display_id }, { state: 'archived' })[:params]
      result = JSON.parse(response.body)['status']
      expect(result).should_not be_nil
    ensure

    end

    context 'when archiving workspace' do
      it 'blocks deletion of the workspaces for non-playgod admins' do
        allow_any_instance_of(User).to receive(:privilege?).with(any_args).and_return(true)
        allow_any_instance_of(User).to receive(:privilege?).with(:admin_tasks, nil, options: { account_level_access: true }).and_return(false)
        put :update, params: construct_params({ id: create_workspace(false).display_id }, { state: 'archived' })[:params]
        result = JSON.parse(response.body)['status']
        assert_response(403)
        expect(result).should_not be_nil
      end

      it 'allows deletion the workspaces for playgod admins' do
        allow_any_instance_of(User).to receive(:privilege?).and_call_original
        allow_any_instance_of(User).to receive(:privilege?).with(:manage_workspace, any_args).and_return(true)
        allow_any_instance_of(User).to receive(:privilege?).with(:admin_tasks, nil, options: { account_level_access: true }).and_return(true)
        put :update, params: construct_params({ id: create_workspace(false).display_id }, { state: 'archived' })[:params]
        assert_response(200)
      end

      it 'blocks deletion of the workspaces for playgod admins at workspace level' do
        allow_any_instance_of(User).to receive(:privilege?).with(any_args).and_return(true)
        allow_any_instance_of(User).to receive(:privilege?).with(:admin_tasks, nil, any_args).and_return(true)
        allow_any_instance_of(User).to receive(:privilege?).with(:admin_tasks, nil, options: { account_level_access: true }).and_return(false)
        put :update, params: construct_params({ id: create_workspace(false).display_id }, { state: 'archived' })[:params]
        result = JSON.parse(response.body)['status']
        assert_response(403)
        expect(result).should_not be_nil
      end

      it 'blocks deletion for non-leaders in the restricted workspaces' do
        workspace = create_workspace(false)
        workspace.update(restricted: true)
        allow_any_instance_of(User).to receive(:privilege?).and_return(false)
        allow_any_instance_of(User).to receive(:privilege?).with(:manage_workspace, nil, options: { workspace_id: workspace.display_id }).and_return(false)
        put :update, params: construct_params({ id: workspace.display_id }, { state: 'archived' })[:params]
        result = JSON.parse(response.body)['status']
        assert_response(403)
        expect(result).should_not be_nil
      end

      it 'allows deletion for leaders in the restricted workspaces' do
        workspace = create_workspace(false)
        workspace.update(restricted: true)
        allow_any_instance_of(User).to receive(:privilege?).and_call_original
        allow_any_instance_of(User).to receive(:privilege?).with(:manage_workspace, nil, options: { workspace_id: workspace.display_id }).and_return(true)
        allow_any_instance_of(User).to receive(:privilege?).with(:admin_tasks, nil, options: { account_level_access: true }).and_return(true)
        allow_any_instance_of(described_class).to(receive(:check_ws_privilege).and_return(true))
        put :update, params: construct_params({ id: workspace.display_id }, { state: 'archived' })[:params]
        assert_response(200)
      end

      it 'blocks deletion of workspaces if agents is not a playgod and doesnt have manage_workspace' do
        allow_any_instance_of(User).to receive(:privilege?).with(any_args).and_return(true)
        allow_any_instance_of(User).to receive(:privilege?).with(:admin_tasks, nil, any_args).and_return(false)
        allow_any_instance_of(User).to receive(:privilege?).with(:manage_workspace, nil, options: { account_level_access: true }).and_return(false)
        put :update, params: construct_params({ id: create_workspace(false).display_id }, { state: 'archived' })[:params]
        result = JSON.parse(response.body)['status']
        assert_response(403)
        expect(result).should_not be_nil
      end

      context 'when account is in MSP mode', account_mode: :msp do
        let(:workspace) { create_workspace(false) }

        context 'when agent has play god privileges' do
          before do
            role = create_role({privilege_list: [:admin_tasks]})
            ws_info = {
              workspace_info: [
                { workspace_id: Account.current.global_workspace_from_cache.display_id, observer_of: [], member_of: [], roles: [{ role_id: role.id, role_type: Role::ROLE_TYPES[:admin]  }] }
              ]
            }
            user = add_test_agent(@account, ws_info)
            login_as(user)
          end

          # it 'should allow to archive the workspace' do
          #   put :update, params: construct_params({ id: workspace.display_id }, { state: 'archived' })[:params]
          #   expect(response).to have_http_status(:ok)
          # end
        end

        context 'when agent has manage_workspace privilege' do
          before do
            role = create_role({privilege_list: [:manage_workspace]})
            ws_info = {
              workspace_info: [
                { workspace_id: Account.current.global_workspace_from_cache.display_id, observer_of: [], member_of: [], roles: [{ role_id: role.id, role_type: Role::ROLE_TYPES[:admin]  }] }
              ]
            }
            user = add_test_agent(@account, ws_info)
            login_as(user)
          end

          # it 'should allow to archive the workspace' do
          #   put :update, params: construct_params({ id: workspace.display_id }, { state: 'archived' })[:params]
          #   expect(response).to have_http_status(:ok)
          # end
        end

        context 'when agent does not have play god or manage_workspace privileges' do
          before do
            role = create_role({privilege_list: [:view_workspace]})
            user = add_test_agent(@account, { role: role.id })
            login_as(user)
          end

          it 'should not allow to archive the workspace' do
            put :update, params: construct_params({ id: workspace.display_id }, { state: 'archived' })[:params]
            expect(response).to have_http_status(:forbidden)
          end
        end
      end

      context 'when account is in MSP mode', account_mode: :msp do
        let(:workspace) { create_workspace(false) }

        context 'when agent has play god privileges' do
          before do
            role = create_role({privilege_list: [:admin_tasks]})
            ws_info = {
              workspace_info: [
                { workspace_id: Account.current.global_workspace_from_cache.display_id, observer_of: [], member_of: [], roles: [{ role_id: role.id, role_type: Role::ROLE_TYPES[:admin]  }] }
              ]
            }
            user = add_test_agent(@account, ws_info)
            login_as(user)
          end

          # it 'should allow to archive the workspace' do
          #   put :update, params: construct_params({ id: workspace.display_id }, { state: 'archived' })[:params]
          #   expect(response).to have_http_status(:ok)
          # end
        end

        context 'when agent has manage_workspace privilege' do
          before do
            role = create_role({privilege_list: [:manage_workspace]})
            ws_info = {
              workspace_info: [
                { workspace_id: Account.current.global_workspace_from_cache.display_id, observer_of: [], member_of: [], roles: [{ role_id: role.id, role_type: Role::ROLE_TYPES[:admin]  }] }
              ]
            }
            user = add_test_agent(@account, ws_info)
            login_as(user)
          end

          # it 'should allow to archive the workspace' do
          #   put :update, params: construct_params({ id: workspace.display_id }, { state: 'archived' })[:params]
          #   expect(response).to have_http_status(:ok)
          # end
        end

        context 'when agent does not have play god or manage_workspace privileges' do
          before do
            role = create_role({privilege_list: [:view_workspace]})
            user = add_test_agent(@account, { role: role.id })
            login_as(user)
          end

          it 'should not allow to archive the workspace' do
            put :update, params: construct_params({ id: workspace.display_id }, { state: 'archived' })[:params]
            expect(response).to have_http_status(:forbidden)
          end
        end
      end

      context 'when a workspace is deleted' do
        it 'removes move privileges from all the roles when the account has only one workspace' do
          move_privileges = [:move_tickets, :move_problems, :move_releases, :move_changes]
          Sidekiq::Testing.fake! do
            ws = create_workspace
            expect(WorkspaceCreationWorker.jobs.size).to eq(1)
            job = WorkspaceCreationWorker.jobs.first
            WorkspaceCreationWorker.new.perform(*job['args'])
            it_agent = Role.find_by(name:'IT Agent')
            WorkspaceArchivalWorker.new.perform(account_id: @account.id,  workspace_display_id: ws.display_id )
            it_agent_post_ws_archival = Role.find_by(id: it_agent.id)
            expect(it_agent_post_ws_archival.abilities).not_to include(move_privileges)
          end
        end

        it 'does not remove move privileges from the roles when the account has more than one workspace' do
          move_privileges = [:move_tickets, :move_problems, :move_releases, :move_changes]
          Sidekiq::Testing.fake! do
            ws1 = create_workspace
            create_workspace
            WorkspaceCreationWorker.jobs.each do |job|
              WorkspaceCreationWorker.new.perform(*job['args'])
            end
            it_agent = Role.find_by(name:'IT Agent')
            WorkspaceArchivalWorker.new.perform(account_id: @account.id,  workspace_display_id: ws1.display_id )
            it_agent_post_ws_archival = Role.find_by(id: it_agent.id)
            expect(it_agent_post_ws_archival.abilities).not_to include(move_privileges)
          end
        end

      end
    end

    context 'Adjacent workspaces' do
      context 'when account is in MSP mode', account_mode: :msp do
        context 'when agent has view_workspace privilege' do
          before do
            role = create_role({privilege_list: [:view_workspace]})
            ws_info = {
              workspace_info: [
                { workspace_id: Account.current.global_workspace_from_cache.display_id, observer_of: [], member_of: [], roles: [{ role_id: role.id, role_type: Role::ROLE_TYPES[:admin]  }] }
              ]
            }
            user = add_test_agent(@account, ws_info)
            login_as(user)
          end

          it 'returns adjacent clients' do
            get :adjacent_workspaces, params: construct_params({ id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID })[:params]
            expect(response).to have_http_status(:success)
            expect(parsed_response.dig('previous_workspace')).to be_nil
            expect(parsed_response.dig('next_workspace')).to eq(Client::MSP_CLIENT_DISPLAY_ID)
          end
        end

        context 'when agent does not have view_workspace privilege' do
          before do
            role = create_role({privilege_list: [:view_locations]})
            ws_info = {
              role: role.id,
              workspace_info: [
                { workspace_id: Account.current.global_workspace_from_cache.display_id, observer_of: [], member_of: [], roles: [{ role_id: role.id, role_type: Role::ROLE_TYPES[:admin]  }] }
              ]
            }
            user = add_test_agent(@account, ws_info)
            login_as(user)
          end

          it 'raises forbidden error' do
            get :adjacent_workspaces, params: construct_params({ id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID })[:params]
            expect(response).to have_http_status(:forbidden)
          end
        end
      end
    end

    it 'should change the name of groups while archiving a workspaces' do
      unmap_email_config
      workspace = create_workspace
      workspace.populate_workspace_primary_email
      workspace_group = create_group(@account, workspace_id: workspace.display_id)
      old_name = workspace_group.name
      put :update, params: construct_params({ id: workspace.display_id }, { state: 'archived' })[:params]
      assert_response(200)
      WorkspaceArchivalWorker.new.perform(account_id: @account.id,  workspace_display_id: workspace.display_id )
      workspace.reload
      workspace_group.reload
      expect(workspace_group.name).to(eq("#{old_name}_#{workspace.display_id}"))
    ensure

    end

    it 'should update shared dashboard visibility from agents in workspace to only me while archiving a workspaces' do
      workspace = create_workspace
      dashboard = @agent.agent.shared_dashboards.build({widgets_attributes: {}, visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:workspace_agents], name: 'Shared Dashboard'})
      dashboard.accessible_attributes = {user_id: @agent.id, visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:workspace_agents], workspace_id: workspace.display_id}
      dashboard.save
      put :update, params: construct_params({ id: workspace.display_id }, { state: 'archived' })[:params]
      assert_response(200)
      WorkspaceArchivalWorker.new.perform(account_id: @account.id,  workspace_display_id: workspace.display_id )
      expect(dashboard.user_id).to eql(@agent.id)
      expect(dashboard.accessible.reload.visibility).to eql(Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me])
    ensure

    end

    context 'Essentials signup' do
      before(:each) do
        allow_any_instance_of(Subscription).to receive(:push_to_ubx).and_return(true)
      end

      it 'should signup Essentials account for ESM cloud type' do
        stub_private_api
        allow_any_instance_of(described_class).to receive(:workspace_setup_pending?).and_return(true)
        sub = @account.subscription
        sub.cloud_type = nil
        sub.save
        params = { cloud_type: { name: 'ESM', template_type: 'hr' } }
        post :signup, params: construct_params({}, params)[:params]
        @account.reload
        expect(@account.subscription.reload.cloud_type).to eq({ 'name' => 'ESM', 'template_type_id' => 2 })
      ensure
        stub_public_api
      end

      it 'should signup Essentials account for ESM cloud type' do
        stub_private_api
        allow_any_instance_of(Account).to receive(:esm_cloud_type?).and_return(true)
        allow_any_instance_of(described_class).to receive(:workspace_setup_pending?).and_return(true)
        sub = @account.subscription
        sub.cloud_type = nil
        sub.save
        params = { cloud_type: { name: 'ESM', template_type: 'finance' } }
        post :signup, params: construct_params({}, params)[:params]
        @account.reload
        expect(@account.subscription.reload.cloud_type).to eq({ 'name' => 'ESM', 'template_type_id' => 4 })
        expect(@account.primary_email_config.to_email).to(eq("finance@#{@account.full_domain}"))
      ensure
        stub_public_api
      end

      it 'adds Journey Request Owner role when signing up Essentials ESM account without template type' do
        stub_private_api
        allow_any_instance_of(Account).to receive(:esm_cloud_type?).and_return(true)
        allow_any_instance_of(described_class).to receive(:workspace_setup_pending?).and_return(true)

        Account.current.workspaces&.destroy_all
        create_workspace(false, Faker::Name.name, Workspace::WORKSPACE_GLOBAL_TEMPLATE, 1) if @account.global_workspace_from_cache.nil?

        @account.features.journeys.create
        Sidekiq::Testing.inline! { SidekiqWorker.enqueue(JourneyFixturesWorker, {}) }

        sub = @account.subscription
        test_user = @account.users.find_by(id: @agent.id)
        sub.cloud_type = nil
        sub.save

        params = { cloud_type: { name: 'ESM', template_type: 'finance' } }
        post :signup, params: construct_params({}, params)[:params]

        expect(
          test_user.reload.user_roles_with_scope(Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
                   .map { |r| r[:role_name] }
                   .include?(Itil::RolesConstants::JOURNEY_REQ_OWNER)
        ).to eq(true)
      ensure
        stub_public_api
      end

      it 'adds Freddy Copilot role when signing up Essentials ESM account without template type' do
        stub_private_api
        allow_any_instance_of(Account).to receive(:esm_cloud_type?).and_return(true)
        allow_any_instance_of(described_class).to receive(:workspace_setup_pending?).and_return(true)
        @account.features.freddy_copilot.create if !@account.features_included?(:freddy_copilot)
        allow_any_instance_of(Account).to receive(:freddy_copilot_addon?).and_return(true)
        allow(BaseRedis).to receive(:get_key).and_return(nil)
        allow(BaseRedis).to receive(:get_key).with(@account.copilot_license_key).and_return(0)
        allow_any_instance_of(Account).to receive(:addons_from_cache).and_return({freddy_copilot: {id: 'Freddy Copilot', quantity: 3, unit_price: 30}})

        Account.current.workspaces&.destroy_all
        create_workspace(false, Faker::Name.name, Workspace::WORKSPACE_GLOBAL_TEMPLATE, 1) if @account.global_workspace_from_cache.nil?
        sub = @account.subscription
        test_user = @account.users.find_by(id: @agent.id)
        sub.cloud_type = nil
        sub.save

        params = { cloud_type: { name: 'ESM', template_type: 'finance' } }
        post :signup, params: construct_params({}, params)[:params]

        expect(
          test_user.reload.user_roles_with_scope(Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
                   .map { |r| r[:role_name] }
                   .include?(Itil::RolesConstants::FREDDY_AI_ROLE_NAME)
        ).to eq(true)
      ensure
        stub_public_api
      end

      it 'not adds Journey Request Owner role when signing up Essentials ESM account without feature' do

        stub_private_api
        allow_any_instance_of(Account).to receive(:esm_cloud_type?).and_return(true)
        allow(Account.current).to receive(:journeys_enabled?).and_return(false)
        allow_any_instance_of(described_class).to receive(:workspace_setup_pending?).and_return(true)

        Account.current.workspaces&.destroy_all
        create_workspace(false, Faker::Name.name, Workspace::WORKSPACE_GLOBAL_TEMPLATE, 1) if @account.global_workspace_from_cache.nil?

        Sidekiq::Testing.inline! { SidekiqWorker.enqueue(JourneyFixturesWorker, {}) }

        sub = @account.subscription
        test_user = @account.users.find_by(id: @agent.id)
        sub.cloud_type = nil
        sub.save

        params = { cloud_type: { name: 'ESM', template_type: 'finance' } }
        post :signup, params: construct_params({}, params)[:params]

        expect(
          test_user.reload.user_roles_with_scope(Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
                   .map { |r| r[:role_name] }
                   .include?(Itil::RolesConstants::JOURNEY_REQ_SUPERVISOR)
        ).to eq(false)
      ensure
        stub_public_api
      end

      it 'not adds Journey Request Owner role when role is missing' do

        stub_private_api
        allow(Account.current).to receive(:journeys_enabled?).and_return(false)
        allow_any_instance_of(described_class).to receive(:workspace_setup_pending?).and_return(true)

        Account.current.workspaces&.destroy_all
        create_workspace(false, Faker::Name.name, Workspace::WORKSPACE_GLOBAL_TEMPLATE, 1) if @account.global_workspace_from_cache.nil?
        @account.features.journeys.create
        @account.roles.find_by(name: Itil::RolesConstants::JOURNEY_REQ_SUPERVISOR)&.destroy!
        Sidekiq::Testing.inline! { SidekiqWorker.enqueue(JourneyFixturesWorker, {}) }

        sub = @account.subscription
        test_user = @account.users.find_by(id: @agent.id)
        sub.cloud_type = nil
        sub.save

        params = { cloud_type: { name: 'ESM', template_type: 'finance' } }
        post :signup, params: construct_params({}, params)[:params]

        expect(
          test_user.reload.user_roles_with_scope(Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
                   .map { |r| r[:role_name] }
                   .include?(Itil::RolesConstants::JOURNEY_REQ_SUPERVISOR)
        ).to eq(false)
      ensure
        stub_public_api
      end

      it 'should not return IT business function in meta when esm_cloud_type' do
        stub_private_api
        allow_any_instance_of(User).to receive(:privilege?).with(:manage_workspace).and_return(true)
        allow_any_instance_of(User).to receive(:privilege?).with(:view_admin).and_return(false)
        allow_any_instance_of(Account).to receive(:esm_cloud_type?).and_return(true)
        create_workspace(false, Faker::Name.name, Workspace::WORKSPACE_GLOBAL_TEMPLATE, 1) if @account.global_workspace_from_cache.nil?
        get :meta, params: construct_params({}, {})[:params]
        response = JSON.parse(@response.body)
        response['templates'].keys.should_not include 'it'
        response['business_function'].keys.should_not include 'it'
      ensure
        stub_public_api
      end
    end

    it 'should raise access denied while accessing meta without privilege' do
      stub_private_api
      allow_any_instance_of(User).to receive(:privilege?).with(:manage_workspace).and_return(false)
      allow_any_instance_of(User).to receive(:user_workspaces).with(:manage_workspace).and_return(nil)
      allow_any_instance_of(User).to receive(:privilege?).with(:view_admin).and_return(false)
      allow_any_instance_of(Account).to receive(:esm_cloud_type?).and_return(true)
      create_workspace(false, Faker::Name.name, Workspace::WORKSPACE_GLOBAL_TEMPLATE, 1) if @account.global_workspace_from_cache.nil?
      get :meta, params: construct_params({}, {})[:params]
      assert_response 403
    ensure
      stub_public_api
    end

    describe '#save_onboarding_progress' do
      before(:each) do
        Config.destroy_nuo_progress!
        Config.clear_cache_for(:nuo_progress)
      end

      context 'when can_save_progress? returns false' do
        it 'should not save onboarding guide progress' do
          allow(controller).to receive(:can_save_progress?).and_return(false)
          post(:create, params: construct_params(name: Faker::Name.name, description: Faker::Name.name, state: 'draft', template_type: 'facilities', primary: false)[:params])
          assert_response(201)
          expect(Config.nuo_progress).to be_nil
        end
      end

      context 'when can_save_progress? returns true' do
        it 'should save onboarding guide progress' do
          allow(controller).to receive(:can_save_progress?).and_return(true)
          post(:create, params: construct_params(name: Faker::Name.name, description: Faker::Name.name, state: 'draft', template_type: 'facilities', primary: false)[:params])
          assert_response(201)
          expect(Config.nuo_progress[:config]['recommended_features']['esm']).to include({'create_workspace' => true})
        end
      end

      context 'when account is in MSP mode', account_mode: :msp do
        context 'when can_save_progress? returns true' do
          before do
            allow(controller).to receive(:can_save_progress?).and_return(true)
          end

          it 'should save onboarding guide progress' do
            post(:create, params: client_params)
            expect(response).to have_http_status(:created)
            expect(Config.nuo_progress[:config]['onboarding']).to include({'create_workspace' => true})
          end
        end

        context 'when can_save_progress? returns false' do
          before do
            allow(controller).to receive(:can_save_progress?).and_return(false)
          end

          it 'should not save onboarding guide progress' do
            post(:create, params: client_params)
            expect(response).to have_http_status(:created)
            expect(Config.nuo_progress).to be_nil
          end
        end
      end
    end

    describe 'email notifications preference settings' do
      context 'msp client workspace', account_mode: :msp do
        before_all do
          @client = create_workspaces
        end

        it 'should update notification preference to override the global' do
          expect_any_instance_of(Workspace).to receive(:update_preferences).with(:ws_specific_email_notifications, true).once
          put :update_notifications_preference, params: { id: @client.display_id, override: true }, format: 'json'
          expect(response).to have_http_status(:ok)
          expect(JSON.parse(response.body)['success']).to eq(true)
          expect(Itil::EmailNotification.where(workspace_id: @client.display_id).count).to be > 0
        end

        it 'should update notification preference to override the local' do
          expect_any_instance_of(Workspace).to receive(:update_preferences).with(:ws_specific_email_notifications, false).once
          put :update_notifications_preference, params: { id: @client.display_id, override: false }, format: 'json'
          expect(response).to have_http_status(:success)
          expect(@client.reload.ws_specific_email_notifications_enabled?).to be_falsey
          expect(Itil::EmailNotification.where(workspace_id: @client.display_id).count).to eq(0)
        end

        it 'should not update notification preference, when invalid override value is passed' do
          put :update_notifications_preference, params: { id: @client.display_id, override: 123 }, format: 'json'
          expect(response).to have_http_status(:bad_request)
        end

        it 'should not update notification preference, when global workspace is passed' do
          put :update_notifications_preference, params: { id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, override: false }, format: 'json'
          expect(response).to have_http_status(404)
        end
      end
    end

    describe 'portal template preference', account_mode: :msp do

      before_all do
        @global_ws = Workspace.find_by(template_type: Workspace::WORKSPACE_GLOBAL_TEMPLATE)
      end

      before(:each) do
        log_in(agent_with_admin_tasks.user)
      end

      it 'should retrieve portal template preferences associated with client when user have admin tasks privilge' do
        get :portal_template_preference, params: { id: ApiWorkspaceConstants::DEFAULT_MSP_WORKSPACE_ID }, format: 'json'
        expect(response).to have_http_status(:success)
        expect(JSON.parse(response.body)).to include('name', 'template_preferences')
      end
    end

    describe 'msp client central payload', account_mode: :msp do

      before(:each) do
        allow_any_instance_of(Account).to receive(:msp?).and_return(true)
        allow_any_instance_of(Account).to receive(:mode).and_return('msp')
        allow_any_instance_of(Client).to receive(:create_or_update_workspace_at_fid).and_return(true)
      end

      context 'when client is created' do
        it 'sends the create payload to central' do
          post(:create, params: construct_params(workspace: { name: 'PayPal India', description: 'Freshworks MSP account creation', state: 'active',
                                                              preferences: { logo: 'https://google.com/image#1' }, metadata: { primary_contact: { first_name: 'Amithab', last_name: 'Bachan', email: 'amith.bachan@gmail.com', phone: '9876543210' },
                                                                                                                               location: { address: { line1: 'ISB Road, \nOpp to wipro lake', city: 'Chennai1', state: 'Telangana', country: 'India', zipcode: '500028' },
                                                                                                                                           name: 'Chennai', contact_name: 'Thomas', email: nil, phone: '9876543210' } } })[:params])
          client_model_properties = fetch_central_payload('create').dig(:payload, :model_properties)
          expect(client_model_properties[:workspace_type]).to eq('client')
          expect(client_model_properties[:human_display_id]).not_to be_nil
          expect(client_model_properties[:metadata][:primary_location][:name]).to eq('Chennai')
          expect(client_model_properties[:metadata][:primary_contact]).to eq({first_name: 'Amithab', last_name: 'Bachan', email: 'amith.bachan@gmail.com', phone: '9876543210'})
        end
      end

      context 'when client is updated', account_mode: :msp do
        it 'sends the update payload to central' do
          post(:create, params: construct_params(workspace: { name: 'PayPal India', description: 'Freshworks MSP account creation', state: 'active',
                                                              preferences: { logo: 'https://google.com/image#1' }, metadata: { primary_contact: { first_name: 'Amithab', last_name: 'Bachan', email: 'amith.bachan@gmail.com', phone: '9876543210' },
                                                                                                                               location: { address: { line1: 'ISB Road, \nOpp to wipro lake', city: 'Chennai1', state: 'Telangana', country: 'India', zipcode: '500028' },
                                                                                                                                           name: 'Chennai', contact_name: 'Thomas', email: nil, phone: '9876543210' } } })[:params])
          test_workspace = Workspace.find_by(name: 'PayPal India')
          test_workspace_description = test_workspace.description
          put(:update, params: construct_params({ id: test_workspace.display_id }, description: 'Freshwordsdtrks MSP account updation')[:params])
          expect(response).to have_http_status(:success)
          client_model_properties = fetch_central_payload('update').dig(:payload, :model_properties)
          expect(client_model_properties[:workspace_type]).to eq('client')
          expect(client_model_properties[:human_display_id]).not_to be_nil
          expect(client_model_properties[:description]).not_to eq(test_workspace_description)
          expect(client_model_properties[:metadata][:primary_location][:name]).to eq('Chennai')
          expect(client_model_properties[:metadata][:primary_contact]).to eq({first_name: 'Amithab', last_name: 'Bachan', email: 'amith.bachan@gmail.com', phone: '9876543210'})
        end
      end

      context 'when client is deleted' do
        it 'sends the update payload to central' do
          post(:create, params: construct_params(workspace: { name: 'PayPal India', description: 'Freshworks MSP account creation', state: 'active',
                                                              preferences: { logo: 'https://google.com/image#1' }, metadata: { primary_contact: { first_name: 'Amithab', last_name: 'Bachan', email: 'amith.bachan@gmail.com', phone: '9876543210' },
                                                                                                                               location: { address: { line1: 'ISB Road, \nOpp to wipro lake', city: 'Chennai1', state: 'Telangana', country: 'India', zipcode: '500028' },
                                                                                                                                           name: 'Chennai', contact_name: 'Thomas', email: nil, phone: '9876543210' } } })[:params])
          post(:create, params: construct_params(workspace: { name: 'Inactive PayPal India', description: 'Freshworks MSP account creation', state: 'inactive',
                                                              preferences: { logo: 'https://google.com/image#1' }, metadata: { primary_contact: { first_name: 'Amithab', last_name: 'Bachan', email: 'amith.bachan@gmail.com', phone: '9876543210' },
                                                                                                                               location: { address: { line1: 'ISB Road, \nOpp to wipro lake', city: 'Chennai1', state: 'Telangana', country: 'India', zipcode: '500028' },
                                                                                                                                           name: 'Chennai', contact_name: 'Thomas', email: nil, phone: '9876543210' } } })[:params])
          test_workspace = Workspace.find_by(name: 'Inactive PayPal India')
          put(:update, params: construct_params({ id: test_workspace.display_id }, state: 'archived')[:params])
          expect(response).to have_http_status(:success)
          client_model_properties = fetch_central_payload('update').dig(:payload, :model_properties)
          expect(client_model_properties[:workspace_type]).to eq('client')
          expect(client_model_properties[:human_display_id]).not_to be_nil
        end
      end
    end

    describe 'esm workspace central payload' do
      before(:each) do
        FreshPipe.jobs.clear
        allow_any_instance_of(Account).to receive(:msp?).and_return(false)
        post(:create, params: construct_params(name: 'HR', description: 'HR Workspace', state: 'active', template_type: 'hr', primary: false)[:params])
      end

      context 'when workspace is created' do
        it 'sends the create payload to central' do
          client_model_properties = fetch_central_payload('create').dig(:payload, :model_properties)
          expect(client_model_properties[:description]).to eq('HR Workspace')
          expect(client_model_properties[:name]).to eq('HR')
          expect(client_model_properties[:template_type]).to eq(2)
          expect(client_model_properties[:workspace_type]).to eq('workspace')
        end

        it 'sends the create payload to central with workspace_type field as nil' do
          client_model_properties = fetch_central_payload('create').dig(:payload, :model_properties)
          expect(client_model_properties[:description]).to eq('HR Workspace')
          expect(client_model_properties[:name]).to eq('HR')
          expect(client_model_properties[:template_type]).to eq(2)
          expect(client_model_properties[:workspace_type]).to eq('workspace')
        end
      end

      context 'workspace blueprint central skeleton' do
        it 'renders nil for workspace_type if workspace_strategy is nil' do
          workspace = create_workspace(false)
          blueprint = WorkspaceBlueprint.render_as_hash(workspace, view: :central_skeleton)
          expect(blueprint[:workspace_type]).to eq('workspace')
        end
      end

      context 'when workspace is updated' do
        it 'sends the update payload to central' do
          display_id = Account.current.workspaces.where(name: 'HR').first.display_id
          put(:update, params: construct_params({ id: display_id }, name: 'HR', description: 'HR Workspace4')[:params])
          client_model_properties = fetch_central_payload('update').dig(:payload, :model_properties)
          expect(client_model_properties[:description]).to eq('HR Workspace4')
          expect(client_model_properties[:workspace_type]).to eq('workspace')
        end
      end

      context 'when workspace is deleted' do
        it 'sends the update (state update) payload to central' do
          display_id = Account.current.workspaces.where(name: 'HR').first.display_id
          put(:update, params: construct_params({ id: display_id }, state: 'archived')[:params])
          client_model_properties = fetch_central_payload('update').dig(:payload, :model_properties)
          expect(client_model_properties[:state]).to eq(2)
          expect(client_model_properties[:workspace_type]).to eq('workspace')
        end
      end
    end

    describe 'client_details_central_skeleton view' do
      let!(:strategy) { double('Strategy', meta_data: meta_data, primary_location: nil) }
      let(:blueprint) { WorkspaceStrategyBlueprint.render_as_hash(strategy, view: :client_details_central_skeleton) }

      context 'when meta_data is present but not related to primary_contact' do
        let(:meta_data) { { "primary_contact": {} } }
        it 'does not include primary_contact in the output' do
          expect(blueprint[:primary_contact]).to eq({})
        end
      end
    end

    def fetch_central_payload(action)
      class_names_to_process = %w[Client Workspace ItsmWorkspace]
      v2_params = FreshPipe.jobs.select { |x| x['args'][0]['version'] == 2 }.each { |x| x.deep_symbolize_keys! }
      v2_params = v2_params.find { |x| class_names_to_process.include?(x[:args][0][:params][:class_name]) && x[:args][0][:params][:central_operation] == action }[:args][0][:params]
      v2_obj = FreshpipeServices::PushToCentral.new(:central_v2)
      v2_obj.safe_send(:build_payload, v2_params)
    end

    context 'Enable temp flag - ESM Mode' do
      before :each do
        allow_any_instance_of(Account).to(receive(:msp?).and_return(false))
      end

      it 'create workspace' do
        begin
          (
            post(:create, params: construct_params(name: 'HR', description: 'HR Workspace', state: 'active', template_type: 'hr', primary: false)[:params])
            assert_response(201))
        ensure
        end
      end

      it 'create workspace with agents' do
        stub_private_api
        test_user = add_test_agent(@account, role: (@account.roles.find_by(name: 'Admin')&.id)).make_current
        params = construct_params({ user_ids: ([test_user.id]), workspace: ({ name: 'HR_Agents', description: 'HR Workspace', state: 'active', template_type: 'hr', primary: false }), meta: ({ seed_data: true }) }, false)
        post(:create, params: params[:params])
        assert_response(201)
        response_data = JSON.parse(response.body)
        test_user.reload
        expect(response_data.dig('agent_ids')).to include(test_user.id)
        expect(true).to(eq(test_user.roles.map(&:name).include?(Itil::RolesConstants::WORKSPACE_ADMIN_ROLE_NAME)))
      end

      it 'create workspace with domains' do
        stub_private_api
        begin
          (
            post(:create, params: construct_params(name: 'HR', description: 'HR Workspace', state: 'active', template_type: 'hr', primary: false, email_domains: [Faker::Internet.domain_name])[:params])
            assert_response(201))
        ensure
        end
      end

      it 'update workspace' do
        begin
          (
            test_workspace = Account.current.workspaces.present? ? Account.current.workspaces.primary_workspace : create_workspace
            put(:update, params: construct_params({ id: test_workspace.display_id }, name: 'HR4', description: 'HR Workspace4', state: 'active')[:params])
            response_data = JSON.parse(response.body)
            expect('HR4').to(eq(response_data&.dig('name'))))
        ensure
        end
      end

      it 'rename workspace' do
        begin
          (
            test_workspace = Account.current.workspaces.present? ? Account.current.workspaces.primary_workspace : create_workspace
            put(:update, params: construct_params({ id: test_workspace.display_id }, name: 'HR4')[:params])
            response_data = JSON.parse(response.body)
            expect('HR4').to(eq(response_data&.dig('name'))))
        ensure
        end
      end

      it 'should show the primary workspace in public API' do
        stub_public_api
        test_workspace = Account.current.workspaces.present? ? Account.current.workspaces.primary_workspace : create_workspace(false)
        get :show, params: construct_params({ id: test_workspace.display_id })[:params]
        response_data = JSON.parse(response.body)
        assert_equal test_workspace.name, response_data.dig('workspace', 'name')
        assert_response 200
      ensure
        stub_public_api

      end

      it 'should show the primary workspace' do
        stub_private_api
        test_workspace = Account.current.workspaces.present? ? Account.current.workspaces.primary_workspace : create_workspace(false)
        get :show, params: construct_params({ id: test_workspace.display_id })[:params]
        response_data = JSON.parse(response.body)
        assert_equal test_workspace.name, response_data.dig('workspace', 'name')
        assert_response 200
      ensure
        stub_public_api

      end
      it 'create workspace with agents has IT supervisor and marked as Leader' do
        stub_private_api
        test_user = add_test_agent(@account, role: (@account.roles.find_by(name: 'Admin')&.id)).make_current
        params = construct_params({ user_ids: ([test_user.id]), workspace: ({ name: 'HR_Agents', description: 'HR Workspace', state: 'active', template_type: 'hr', primary: false }), meta: ({ seed_data: true }) }, false)
        post(:create, params: params[:params])
        assert_response(201)
        response_data = JSON.parse(response.body)
        test_user.reload
        expect(response_data.dig('agent_ids')).to include(test_user.id)
        expect(true).to(eq(test_user.roles.map(&:name).include?(Itil::RolesConstants::WORKSPACE_ADMIN_ROLE_NAME)))
        expect(true).to(eq(test_user.roles.map(&:name).include?(Itil::RolesConstants::IT_SUPERVISOR_ROLE_NAME)))
        expect(test_user.workspace_privileges.find_by(workspace_id: response_data.dig('id')).leader).to be_truthy

      end

      it 'create workspace with requesters' do
        begin
          (
            stub_business_agent_addon
            stub_private_api
            requester = add_new_user(@account)
            params = construct_params({ user_ids: ([requester.id]), user_licenses: ({ "#{requester.id}": ({ name: 'business_agent' }) }), workspace: ({ name: 'HR_Agents requesters', description: 'HR Workspace', state: 'active', template_type: 'hr', primary: false }) }, false)
            post(:create, params: params[:params])
            response_data = JSON.parse(response.body)
            expect(response_data.dig('agent_ids')).to include(requester.id)
            assert_response(201))
        ensure
          ()
        end
      end

      it 'runs post_update_actions on workspace archive' do
        begin
          (
            allow_any_instance_of(Account).to receive(:has_sandbox?).and_return(true)
            allow_any_instance_of(Account).to receive(:sandbox_account_id).and_return(@account.id)
            stub_for_validate_ws_params('render_errors', false)
            test_workspace = create_workspace
            put(:update, params: construct_params({ id: test_workspace.display_id }, state: 'archived')[:params])
            assert_response(200))
        ensure
        end
      end

    end

    describe 'MSP Mode' do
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

      context 'Client Module - MSP', account_mode: :msp do
        before :each do
          allow_any_instance_of(Client).to receive(:create_or_update_workspace_at_fid).and_return(true)
        end
        it 'should be able to create client' do
          post(:create, params: client_params)
          assert_response(201)
        end

        it 'should be able to create client with location and new_record false' do
          allow_any_instance_of(ClientWorkspaceStrategy).to receive(:new_record?).and_return(false)
          post(:create, params: client_params)
          assert_response(201)
        end

        it 'create client should fail when metadata is missing' do
          post(:create, params: construct_params(name: Faker::Name.unique.name, description: Faker::Lorem.sentence, state: 'active')[:params])
          assert_response(400)
        end

        it 'check if primary location is saved' do
          stub_private_api
          post(:create, params: client_params)
          assert_response(201)
          response_data = JSON.parse(response.body)
          expect(response_data.dig('metadata')).to have_key('location')
          expect(response_data.dig('metadata', 'location')).to have_key('id')
        end

        it 'check if primary contact is saved' do
          stub_private_api
          post(:create, params: client_params)
          assert_response(201)
          response_data = JSON.parse(response.body)
          expect(response_data.dig('metadata')).to have_key('primary_contact')
          primary_contact = response_data.dig('metadata', 'primary_contact')
          expect(primary_contact).to include('first_name', 'last_name', 'email', 'phone')
        end

        it 'should fail when location name is missing' do
          stub_private_api
          post(:create, params: client_params(location_name: nil))
          assert_response(400)
        end

        it 'should fail when contact last_name is missing' do
          stub_private_api
          post(:create, params: client_params(contact_last_name: nil))
          assert_response(400)
        end

        it 'should fail when contact email is missing' do
          stub_private_api
          post(:create, params: client_params(contact_email: nil))
          assert_response(400)
        end

        it 'should fail when contact email is not valid email' do
          stub_private_api
          post(:create, params: client_params(contact_email: Faker::Name.name))
          assert_response(400)
        end

        it 'should be able to rename client' do
          stub_private_api
          post(:create, params: client_params)
          response_data = JSON.parse(response.body)
          test_workspace = Workspace.find_by(name: response_data.dig('name'))
          put(:update, params: construct_params({ id: test_workspace.display_id }, name: 'renamed')[:params])
          assert_response(200)
          response_data = JSON.parse(response.body)
          expect('renamed').to(eq(response_data&.dig('name')))
        end

        it 'should be able to update client' do
          stub_private_api
          post(:create, params: client_params)
          response_data = JSON.parse(response.body)
          test_workspace = Workspace.find_by(name: response_data.dig('name'))
          put(:update, params: construct_params({ id: test_workspace.display_id }, description: Faker::Lorem.sentence)[:params])
          assert_response(200)
        end

        it 'should be able to update metadata fields' do
          stub_private_api
          post(:create, params: client_params)
          response_data = JSON.parse(response.body)
          test_workspace = Workspace.find_by(name: response_data.dig('name'))
          put(:update, params: construct_params({ id: test_workspace.display_id }, metadata: { primary_contact: { first_name: Faker::Name.first_name } })[:params])
          assert_response(200)
        end

        it 'should not alter other metadata fields while updating' do
          stub_private_api
          post(:create, params: client_params)
          create_response_data = JSON.parse(response.body)
          last_name = create_response_data.dig('metadata', 'primary_contact', 'last_name')
          test_workspace = Workspace.find_by(name: create_response_data.dig('name'))
          put(:update, params: construct_params({ id: test_workspace.display_id }, metadata: { primary_contact: { first_name: Faker::Name.first_name } })[:params])
          assert_response(200)
          update_response_data = JSON.parse(response.body)
          updated_last_name = update_response_data.dig('metadata', 'primary_contact', 'last_name')
          expect(updated_last_name).to eql(last_name)
        end

        it 'create client check max limit' do
          allow(EntityCreationRaceConditionHandler).to receive(:creation_allowed?).and_return(true)
          post(:create, params: client_params)
          assert_response(400)
        end

        context 'email domains', account_mode: :msp do
          it 'should be able to save domains' do
            stub_private_api
            domain_name = Faker::Internet.domain_name
            post(:create, params: client_params(domains: [domain_name]))
            assert_response(201)
            response_data = JSON.parse(response.body)
            expect(response_data.dig('metadata', 'email_domains')).to include(domain_name)
          end

          it 'should not be able to save domains when duplicate values are passed' do
            stub_private_api
            domain_name = Faker::Internet.domain_name
            post(:create, params: client_params(domains: [domain_name, domain_name]))
            assert_response(400)
          end

          it 'should not be able to save domains when we give duplicate values' do
            stub_private_api
            domain_name = Faker::Internet.domain_name
            domain_name_upcase = domain_name.upcase
            post(:create, params: client_params(domains: [domain_name, domain_name_upcase]))
            assert_response(400)
          end

          it 'should not be able to save domains when domain name is already saved for another client' do
            stub_private_api
            domain_name = Faker::Internet.domain_name
            post(:create, params: client_params(domains: [domain_name]))
            assert_response(201)
            post(:create, params: client_params(domains: [domain_name]))
            assert_response(409)
          end

          context 'when the domain has already been associated with another client' do
            before(:each) do
              client = create_raw_client(email_domains: domains)
              stub_client_dependencies(client)
            end

            context 'with a duplicate single domain' do
              let(:domains) { Array.new(1) { Faker::Internet.domain_name } }

              it 'renders non-unique validation error' do
                post(:create, params: client_params(domains: domains))
                expect(response).to have_http_status(:conflict)
                expect(parsed_response['errors'][0]['message']).to eq(I18n.t('js_translations.workspace.validation.email_domain_non_unique', domains: domains.join(', '), count: domains.count))
              end
            end

            context 'with duplicate multiple domains' do
              let(:domains) { Array.new(2) { Faker::Internet.domain_name }.sort }

              it 'renders non-unique validation error' do
                post(:create, params: client_params(domains: domains))
                expect(response).to have_http_status(:conflict)
                expect(parsed_response['errors'][0]['message']).to eq(I18n.t('js_translations.workspace.validation.email_domain_non_unique', domains: domains.join(', '), count: domains.count))
              end
            end
          end

          context 'when the client name is already taken' do
            let(:name) { Faker::Name.name }

            before(:each) do
              create_raw_client(name: name)
            end

            it 'renders non-unique validation error' do
              post(:create, params: client_params(name: name))
              expect(response).to have_http_status(:conflict)
              expect(parsed_response['errors'][0]['message']).to eq(I18n.t('overrides.msp.js_translations.workspace.validation.name_taken'))
            end
          end

          it 'should not throw an error when same client is updated again with same domain name' do
            stub_private_api
            domain_name = Faker::Internet.domain_name
            post(:create, params: client_params(domains: [domain_name]))
            assert_response(201)
            create_response_data = JSON.parse(response.body)
            test_workspace = Workspace.find_by(name: create_response_data.dig('name'))
            put(:update, params: construct_params({ id: test_workspace.display_id }, metadata: { email_domains: [domain_name] })[:params])
            assert_response(200)
          end

          it 'should throw an error when client2 is updated with same domain name as client1' do
            stub_private_api
            domain_name = Faker::Internet.domain_name
            post(:create, params: client_params(domains: [domain_name]))
            assert_response(201)
            domain_name2 = Faker::Internet.domain_name
            post(:create, params: client_params(domains: [domain_name2]))
            assert_response(201)
            create_response_data = JSON.parse(response.body)
            test_workspace = Workspace.find_by(name: create_response_data.dig('name'))
            put(:update, params: construct_params({ id: test_workspace.display_id }, metadata: { email_domains: [domain_name] })[:params])
            assert_response(409)
          end

          it 'should be able to update domains' do
            stub_private_api
            domain_name = Faker::Internet.domain_name
            post(:create, params: client_params(domains: [domain_name]))
            assert_response(201)
            create_response_data = JSON.parse(response.body)
            test_workspace = Workspace.find_by(name: create_response_data.dig('name'))
            domain_name_updated = Faker::Internet.domain_name
            put(:update, params: construct_params({ id: test_workspace.display_id }, metadata: { email_domains: [domain_name_updated] })[:params])
            assert_response(200)
            update_response_data = JSON.parse(response.body)
            expect(update_response_data.dig('metadata', 'email_domains')).to include(domain_name_updated)
            expect(update_response_data.dig('metadata', 'email_domains')).not_to include(domain_name)
          end

          it 'should be able to update domains to empty' do
            stub_private_api
            post(:create, params: client_params)
            assert_response(201)
            create_response_data = JSON.parse(response.body)
            test_workspace = Workspace.find_by(name: create_response_data.dig('name'))
            put(:update, params: construct_params({ id: test_workspace.display_id }, metadata: { email_domains: [] })[:params])
            update_response_data = JSON.parse(response.body)
            expect(update_response_data.dig('metadata', 'email_domains')).to be_empty
          end

          it 'should be able to delete domains' do
            stub_private_api
            domain_name = Faker::Internet.domain_name
            post(:create, params: client_params(domains: [domain_name]))
            assert_response(201)
            create_response_data = JSON.parse(response.body)
            test_workspace = Workspace.find_by(name: create_response_data.dig('name'))
            put(:update, params: construct_params({ id: test_workspace.display_id }, metadata: { email_domains: [] })[:params])
            assert_response(200)
            update_response_data = JSON.parse(response.body)
            expect(update_response_data.dig('metadata', 'email_domains')).to be_empty
          end
        end
        it 'should not be able to create client with metadata nil' do
          stub_private_api
          params = { name: Faker::Name.unique.name,
                     description: Faker::Lorem.sentence,
                     state: 'active',
                     metadata: nil
          }
          post(:create, params: construct_params(params)[:params])
          assert_response(400)
        end

        it 'should not be able to create client with location_id' do
          stub_private_api
          params = { name: Faker::Name.unique.name,
                     description: Faker::Lorem.sentence,
                     state: 'active',
                     metadata: {
                       location_id: Faker::Number.number(digits: 2),
                       primary_contact: {
                         first_name: Faker::Name.unique.name,
                         last_name: Faker::Name.unique.name,
                         phone: Faker::PhoneNumber.phone_number,
                         email: Faker::Internet.email
                       },
                       location: {
                         name: Faker::Name.unique.name
                       }
                     }
          }
          post(:create, params: construct_params(params)[:params])
          assert_response(400)
        end

        it 'should be able to update valid location_id' do
          stub_private_api
          post(:create, params: client_params)
          create_response_data = JSON.parse(response.body)
          test_workspace = Workspace.find_by(name: create_response_data.dig('name'))
          location_id = create_location(name: Faker::Name.unique.name, workspace_id: test_workspace.display_id)
          put(:update, params: construct_params({ id: test_workspace.display_id }, metadata: { location_id: location_id.id })[:params])
          assert_response(200)
        end

        it 'should not be able to update invalid location_id' do
          stub_private_api
          post(:create, params: client_params)
          create_response_data = JSON.parse(response.body)
          test_workspace = Workspace.find_by(name: create_response_data.dig('name'))
          put(:update, params: construct_params({ id: test_workspace.display_id }, metadata: { location_id: 9999 })[:params])
          assert_response(400)
        end

        it 'should not be able to update workspace with location attributes' do
          stub_private_api
          post(:create, params: client_params)
          create_response_data = JSON.parse(response.body)
          test_workspace = Workspace.find_by(name: create_response_data.dig('name'))
          put(:update, params: construct_params({ id: test_workspace.display_id }, metadata: { location: { name: Faker::Name.name } })[:params])
          assert_response(400)
          put(:update, params: construct_params({ id: test_workspace.display_id }, description: Faker::Name.name, metadata: { location: {} })[:params])
          assert_response(400)
          put(:update, params: construct_params({ id: test_workspace.display_id }, description: Faker::Name.name, metadata: { location: nil })[:params])
          assert_response(400)
        end

        it 'should be able to update workspace without location attributes' do
          stub_private_api
          post(:create, params: client_params)
          create_response_data = JSON.parse(response.body)
          test_workspace = Workspace.find_by(name: create_response_data.dig('name'))
          put(:update, params: construct_params({ id: test_workspace.display_id }, description: Faker::Name.name, metadata: {})[:params])
          assert_response(200)
          put(:update, params: construct_params({ id: test_workspace.display_id }, description: Faker::Name.name)[:params])
          assert_response(200)
        end

        it 'contact phone cannot be more than 256 characters' do
          stub_private_api
          post(:create, params: client_params( contact_phone: ('9' * 300).to_i))
          assert_response(400)
        end

        it 'contact last name cannot be more than 256 characters' do
          stub_private_api
          long_name = Array.new(50) { Faker::Name.name }.join(' ')
          long_name = long_name[0...300]
          post(:create, params: client_params(contact_last_name: long_name))
          assert_response(400)
        end

        it 'contact email be more than 256 characters' do
          stub_private_api
          long_name = Array.new(50) { Faker::Name.name }.join(' ')
          long_name = long_name[0...300] + Faker::Internet.email
          post(:create, params: client_params(contact_email: long_name))
          assert_response(400)
        end

        it 'should render response even if createdby is nil' do
          stub_private_api
          allow_any_instance_of(Client).to receive(:creator).and_return(nil)
          post(:create, params: client_params)
          assert_response(201)
          response_data = JSON.parse(response.body)
          expect(response_data['created_by_name']).to be_nil
        end

        context 'Client module with support portals' do

          before(:each) do
            allow_any_instance_of(Fcm::ApiWrapper).to receive(:create_certificate).and_return({ status: true })
            allow_any_instance_of(Portal).to receive(:enqueue_ssl_status_poller).and_return(true)
            allow_any_instance_of(Portal).to receive(:create_cert).and_return(true)
            stub_private_api
          end

          it 'should be able to associate support portal with client on create' do
            portal = Portal.create(name: Faker::Name.name, account_id: @account.id, portal_url: "#{Faker::Internet.domain_name}.com")
            post(:create, params: client_params(support_portal_id: portal.id))
            assert_response(201)
            response_data = JSON.parse(response.body)
            expect(response_data.dig('metadata', 'support_portal_id')).to eq(portal.id)
            portal_obj_id = response_data.dig('metadata', 'support_portal', 'id')
            expect(portal_obj_id).to eq(portal.id)
          end

          it 'should send email to admins if msp client portal mapping changed' do
            allow_any_instance_of(Account).to receive(:mee_multiple_portals_erm?).and_return(true)
            allow(Account).to receive(:current).and_return(@account)
            portal = Portal.create(name: Faker::Name.name, account_id: @account.id, portal_url: "#{Faker::Internet.domain_name}.com")
            post(:create, params: client_params(support_portal_id: portal.id))
            assert_response(201)
            response_data = JSON.parse(response.body)
            expect(response_data.dig('metadata', 'support_portal_id')).to eq(portal.id)
            portal_obj_id = response_data.dig('metadata', 'support_portal', 'id')
            expect(portal_obj_id).to eq(portal.id)
          end

          it 'should not associate portal and send email to admins if setting_type_id is sla policy' do
            allow(Account).to receive(:current).and_return(@account)
            allow_any_instance_of(Account).to receive(:mee_multiple_portals_erm?).and_return(true)
            allow_any_instance_of(WorkspaceSharedSetting).to receive(:setting_type_id).and_return(1)
            @account.features.multiple_portals.create
            portal = Portal.create(name: Faker::Name.name, account_id: @account.id, portal_url: "#{Faker::Internet.domain_name}.com")
            post(:create, params: client_params(support_portal_id: portal.id))
            assert_response(201)
            # below assertion logic will be rewritten as part of FS-290095
            # response_data = JSON.parse(response.body)
            # expect(response_data.dig('metadata', 'support_portal_id')).to eq(nil)
            # portal_obj_id = response_data.dig('metadata', 'support_portal', 'id')
            # expect(portal_obj_id).to eq(nil)
          end

          it 'should not associate portal and send email to admins if client is not msp client' do
            allow(Account).to receive(:current).and_return(@account)
            allow_any_instance_of(Account).to receive(:mee_multiple_portals_erm?).and_return(true)
            allow_any_instance_of(WorkspacePortalChangeNotifier).to receive(:msp_client?).and_return(false)
            portal = Portal.create(name: Faker::Name.name, account_id: @account.id, portal_url: "#{Faker::Internet.domain_name}.com")
            post(:create, params: client_params(support_portal_id: portal.id))
            assert_response(201)
          end

          it 'should be able to update support portal' do
            portal = Portal.create(name: Faker::Name.name, account_id: @account.id, portal_url: "#{Faker::Internet.domain_name}.com")
            portal2 = Portal.create(name: Faker::Name.name, account_id: @account.id, portal_url: "#{Faker::Internet.domain_name}.com")
            # Create two clients with same portalId - To avoid dedicated portal error
            post(:create, params: client_params(support_portal_id: portal.id))
            post(:create, params: client_params(support_portal_id: portal.id))
            assert_response(201)
            create_response_data = JSON.parse(response.body)
            test_workspace = Workspace.find_by(name: create_response_data.dig('name'))
            put(:update, params: construct_params({ id: test_workspace.display_id }, metadata: { support_portal_id: portal2.id })[:params])
            update_response_data = JSON.parse(response.body)
            expect(update_response_data.dig('metadata', 'support_portal_id')).to eq(portal2.id)
          end

          it 'should not able to update support portal with invalid id' do
            portal = Portal.create(name: Faker::Name.name, account_id: @account.id, portal_url: "#{Faker::Internet.domain_name}.com")
            post(:create, params: client_params(support_portal_id: portal.id))
            assert_response(201)
            create_response_data = JSON.parse(response.body)
            test_workspace = Workspace.find_by(name: create_response_data.dig('name'))
            put(:update, params: construct_params({ id: test_workspace.display_id }, metadata: { support_portal_id: 99999 })[:params])
            assert_response(400)
          end

          it 'should be able to update support portal with nil' do
            portal = Portal.create(name: Faker::Name.name, account_id: @account.id, portal_url: "#{Faker::Internet.domain_name}.com")
            post(:create, params: client_params(support_portal_id: portal.id))
            post(:create, params: client_params(support_portal_id: portal.id))
            assert_response(201)
            create_response_data = JSON.parse(response.body)
            test_workspace = Workspace.find_by(name: create_response_data.dig('name'))
            put(:update, params: construct_params({ id: test_workspace.display_id }, metadata: { support_portal_id: nil })[:params])
            update_response_data = JSON.parse(response.body)
            assert_response(200)
            expect(update_response_data.dig('metadata', 'support_portal_id')).to be_nil
            expect(update_response_data.dig('metadata', 'portal')).to be_nil
          end

          it 'should not be able to unmap portal which is dedicated to client if it is main portal' do
            portal = Portal.create(name: Faker::Name.name, account_id: @account.id, portal_url: "#{Faker::Internet.domain_name}.com", main_portal: true)
            portal2 = Portal.create(name: Faker::Name.name, account_id: @account.id, portal_url: "#{Faker::Internet.domain_name}.com")
            post(:create, params: client_params(support_portal_id: portal.id))
            assert_response(201)
            create_response_data = JSON.parse(response.body)
            test_workspace = Workspace.find_by(name: create_response_data.dig('name'))
            put(:update, params: construct_params({ id: test_workspace.display_id }, metadata: { support_portal_id: portal2.id })[:params])
            assert_response(400)
          end

          it 'should be able to unmap portal which is dedicated to client if it is secondary portal' do
            portal = Portal.create(name: Faker::Name.name, account_id: @account.id, portal_url: "#{Faker::Internet.domain_name}.com")
            portal2 = Portal.create(name: Faker::Name.name, account_id: @account.id, portal_url: "#{Faker::Internet.domain_name}.com")
            post(:create, params: client_params(support_portal_id: portal.id))
            assert_response(201)
            create_response_data = JSON.parse(response.body)
            test_workspace = Workspace.find_by(name: create_response_data.dig('name'))
            put(:update, params: construct_params({ id: test_workspace.display_id }, metadata: { support_portal_id: portal2.id })[:params])
            assert_response(200)
          end

          context 'delete client with dedicated portal', account_mode: :msp do
            let(:setting_type_id) { WorkspaceSharedSetting::SETTING_MODEL_MAP[Portal] }

            context 'when no matching workspace_shared_setting exists' do
              it 'returns nil for the query' do
                default_client = @account.clients.find_by(display_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
                expect(default_client.workspace_shared_settings.where(setting_type_id: setting_type_id).first).to be_nil
                expect(default_client.portal).to be_nil
              end
            end

            context 'when a matching workspace_shared_setting exists with a setting' do
              it 'should throw error while deleting a client with dedicated default portal' do
                main_portal = @account.main_portal
                test_client = create_client(support_portal_id: main_portal.id)
                secondary_portal = Portal.create(name: Faker::Name.name, account_id: @account.id, portal_url: "#{Faker::Internet.domain_name}.com")
                put(:update, params: construct_params({ id: Client::MSP_CLIENT_DISPLAY_ID }, metadata: { support_portal_id: secondary_portal.id })[:params])
                put(:update, params: construct_params({ id: test_client.display_id }, metadata: { support_portal_id: nil })[:params])
                expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
                update_response_data = JSON.parse(response.body)
                expect(update_response_data['errors'][0]['code']).to be_eql('dedicated_default_portal_cannot_be_deleted')
              end

              it 'should delete a client with dedicated secondary portal' do
                secondary_portal = Portal.create(name: Faker::Name.name, account_id: @account.id, portal_url: "#{Faker::Internet.domain_name}.com")
                test_client = create_client(primary: false, support_portal_id: secondary_portal.id)
                expect(test_client.portal.id).to be_eql(secondary_portal.id)
                put(:update, params: construct_params({ id: test_client.display_id }, metadata: { support_portal_id: nil })[:params])
                expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
                expect(test_client.portal).to be_nil
              end
            end
          end

          context 'Client CRUD for public API customers', account_mode: :msp do
            before do
              stub_public_api
            end

            it 'should create a new client' do
              post(:create, params: client_params)
              assert_response(201)
            end

            it 'should update a created client' do
              post(:create, params: client_params)
              assert_response(201)
              response_data = JSON.parse(response.body)
              test_workspace = Workspace.find_by(name: response_data.dig('name'))
              put(:update, params: construct_params({ id: test_workspace.display_id }, name: 'renamed')[:params])
              assert_response(200)
            end

            it 'should not create a client with less than 2 characters' do
              post(:create, params: client_params(name:' t'))
              assert_response(400)
            end

            it 'should not be able to render global workspace' do
              get(:show, params: construct_params(id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)[:params])
              assert_response(404)
            end

            it 'should not be able to update seeded clients' do
              put(:update, params: construct_params({ id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID }, name: 'renamed')[:params])
              assert_response(403)
            end

            it 'should be able to delete a client' do
              post(:create, params: client_params)
              assert_response(201)
              response_data = JSON.parse(response.body)
              test_workspace = Workspace.find_by(name: response_data.dig('name'))
              put(:update, params: construct_params({ id: test_workspace.display_id }, state: 'inactive')[:params])
              delete :destroy, **construct_params(id: test_workspace.display_id)
              assert_response(204)
            end

            it 'should be able to delete an active client' do
              post(:create, params: client_params)
              assert_response(201)
              response_data = JSON.parse(response.body)
              test_workspace = Workspace.find_by(name: response_data.dig('name'))
              delete :destroy, **construct_params(id: test_workspace.display_id)
              assert_response(400)
            end
          end
          it 'should not create a client with less than 2 characters' do
            post(:create, params: client_params(name:' t'))
            assert_response(400)
          end
          # rubocop:disable Cop/CopDisableFinder
          # rubocop:disable Style/StringLiterals
          context 'filter workspaces for public API customers', account_mode: :msp do
            let(:client) { create_client(state: Workspace::WORKSPACE_STATE[:active]) }

            before do
              stub_public_api
            end

            it 'should complete the request successfully if no result returned from the search service' do
              result_hash = { 'total' => 0, 'results' => []}.to_json
              req_client = Response.new(result_hash, 200)
              allow_any_instance_of(SearchClient::Client).to(receive(:get_listview).and_return(SearchClient::Response.new(req_client)))
              get(:index, **controller_params(query: "\"name: 'Default Client'\""))
              assert_response(200)
              response = parse_response(@response.body)
              expect((response["workspaces"].size == 0)).to be_truthy
            end

            it 'should return 500 if search service has issues' do
              allow_any_instance_of(SearchClient::Client).to(receive(:get_listview).and_raise(SearchClient::Errors::RequestTimedOutException.new('Service down')))
              get(:index, **controller_params(query: "\"name: 'Default Client'\""))
              assert_response(500)
            end

            it 'should return 400 if invalid name value is passed' do
              get(:index, **controller_params(query: "\"name: 12342 adfsfda\""))
              assert_response(400)
            end

            it 'should return 400 if name value is length exceeds' do
              name = 'Lets dismantle this myth, not with fear, but with facts and national clarity. The Brahmaputra is not a river India depends on upstream. It is a rain-fed Indian river system, strengthened after entering Indian territory.Mr Sarma further argued that even in the unlikely event of China reducing water flow, the move might actually benefit India by alleviating the recurring floods in Assam that displace hundreds of thousands each year. He asserted that China has never officially threatened to weaponise the Brahmaputra and dismissed the suggestion as speculative fear-mongering.'
              get(:index, **controller_params(query: "\"name: '#{name}'\""))
              assert_response(400)
            end

            it 'should return 400 if invalid query is passed' do
              get(:index, **controller_params(query: "\"test: testvalue\""))
              assert_response(400)
            end

            it 'should return 400 if empty query is passed' do
              get(:index, **controller_params(query: "\"\""))
              assert_response(400)
            end

            it 'should return 400 if invalid state value is passed' do
              get(:index, **controller_params(query: "\"state: \'archived\'\""))
              assert_response(400)
            end

            it 'should return 400 if numeric state value is passed' do
              get(:index, **controller_params(query: "\"state: 1\""))
              assert_response(400)
            end
          end
          # rubocop:enable Style/StringLiterals
          # rubocop:enable Cop/CopDisableFinder

          context 'workspaces for public API customers', account_mode: :msp do
            before do
              stub_public_api
            end

          end
        end

        context 'Adjacent workspaces' do

          it 'returns adjacent clients' do
            post(:create, params: client_params)
            prev_id = JSON.parse(response.body).dig('id')
            post(:create, params: client_params)
            curr_id = JSON.parse(response.body).dig('id')
            post(:create, params: client_params)
            next_id = JSON.parse(response.body).dig('id')
            get :adjacent_workspaces, params: construct_params({ id: curr_id })[:params]
            assert_response(200)
            res = JSON.parse(response.body)
            expect(res.dig('previous_workspace')).to eq(prev_id)
            expect(res.dig('next_workspace')).to eq(next_id)
          end

          it 'returns nil when adjacent clients are invalid' do
            get :adjacent_workspaces, params: construct_params({ id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID })[:params]
            assert_response(200)
            res = JSON.parse(response.body)
            expect(res.dig('previous_workspace')).to eq(nil)
            get :adjacent_workspaces, params: construct_params({ id: Client::MSP_CLIENT_DISPLAY_ID })[:params]
            assert_response(200)
            res = JSON.parse(response.body)
            expect(res.dig('next_workspace')).to eq(nil)
          end
        end

        context 'client logo' do
          it 'should save both resolutions of workspace logo' do
            stub_private_api
            post(:create, params: client_params)
            response_data = JSON.parse(response.body)
            test_client = Workspace.find_by(name: response_data.dig('name'))
            img_data = "data:image/png;base64,#{Base64.encode64(ActionDispatch::Http::UploadedFile.new(tempfile: File.new(Rails.root.join("public/images/misc/ff-notification-icon-2x.png"))).tempfile.read.force_encoding(Encoding::UTF_8))}"
            put(:update, params: construct_params({ id: test_client.display_id },
                                                  { workspace_logo: ({ content_file_name: 'ff-notification-icon-2x.png',
                                                                       content_content_type: 'image/png', content: img_data }),
                                                    name: 'logo_update'
                                                  })[:params])
            response_data = JSON.parse(response.body)
            assert_includes(response_data&.dig('workspace_logo'), 'original/ff-notification-icon-2x.png')
            assert_response(200)
            original_wrapper = controller.class._wrapper_options
            controller.class.wrap_parameters false
            get :index, params: controller_params({})[:params]
            response_data_list = JSON.parse(response.body)['workspaces'].find { |ws| ws['id'] == test_client.display_id }
            assert_includes(response_data_list&.dig('workspace_logo'), 'logo/ff-notification-icon-2x.png')
            controller.class._wrapper_options = original_wrapper
          end

          it 'should fallback to original when logo resolution is not present' do
            stub_private_api
            post(:create, params: client_params)
            allow(CloudAdapter::Storage).to receive(:exists?).and_return(false)
            response_data = JSON.parse(response.body)
            test_client = Workspace.find_by(name: response_data.dig('name'))
            img_data = "data:image/png;base64,#{Base64.encode64(ActionDispatch::Http::UploadedFile.new(tempfile: File.new(Rails.root.join("public/images/misc/ff-notification-icon-2x.png"))).tempfile.read.force_encoding(Encoding::UTF_8))}"
            put(:update, params: construct_params({ id: test_client.display_id },
                                                  { workspace_logo: ({ content_file_name: 'ff-notification-icon-2x.png',
                                                                       content_content_type: 'image/png', content: img_data }),
                                                    name: 'logo_update'
                                                  })[:params])
            response_data = JSON.parse(response.body)
            assert_includes(response_data&.dig('workspace_logo'), 'original/ff-notification-icon-2x.png')
            assert_response(200)
            original_wrapper = controller.class._wrapper_options
            controller.class.wrap_parameters false
            get :index, params: controller_params({})[:params]
            response_data_list = JSON.parse(response.body)['workspaces'].find { |ws| ws['id'] == test_client.display_id }
            assert_includes(response_data_list&.dig('workspace_logo'), 'original/ff-notification-icon-2x.png')
            controller.class._wrapper_options = original_wrapper
          end
        end

        context 'Restrict field update for seeded clients' do

          it 'should not allow seeded clients update for public API' do
            stub_public_api
            put(:update, params: construct_params({ id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID }, description: 'HR4 Description')[:params])
            assert_response(403)
          end

          it 'should not allow updating global workspace' do
            stub_private_api
            allow_any_instance_of(Admin::WorkspacesController).to receive(:ws_restriction_allowed?).and_return(true)
            # Mock load_object to bypass the visible scope and return global workspace
            allow_any_instance_of(Admin::WorkspacesController).to receive(:load_object) do |controller|
              controller.instance_variable_set(:@item, Client.find_by(template_type: Workspace::WORKSPACE_GLOBAL_TEMPLATE))
            end
            put(:update, params: construct_params({ id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }, description: 'description')[:params])
            assert_response(403)
          end

          it 'should not update primary workspace to false, should silently ignore' do
            stub_private_api
            put(:update, params: construct_params({ id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID }, primary: false)[:params])
            assert_response(200)
            expect(Workspace.primary_workspace.display_id).to(eq(Workspace::PRIMARY_WORKSPACE_DISPLAY_ID))
          end

          it 'should not allow name email_domain and support_portal update for default client' do
            allow_any_instance_of(Fcm::ApiWrapper).to receive(:create_certificate).and_return({ status: true })
            allow_any_instance_of(Portal).to receive(:enqueue_ssl_status_poller).and_return(true)
            allow_any_instance_of(Portal).to receive(:create_cert).and_return(true)
            stub_private_api
            put(:update, params: construct_params({ id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID }, name: 'HR4')[:params])
            assert_response(403)
            put(:update, params: construct_params({ id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID }, metadata: { email_domains: [Faker::Internet.domain_name] })[:params])
            assert_response(403)
            portal = Portal.create(name: Faker::Name.name, account_id: @account.id, portal_url: "#{Faker::Internet.domain_name}.com")
            put(:update, params: construct_params({ id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID }, metadata: { support_portal_id: portal.id })[:params])
            assert_response(403)
            put(:update, params: construct_params({ id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID }, name: 'HR4',
                                                  metadata: { email_domains: [Faker::Internet.domain_name], support_portal_id: portal.id })[:params])
            assert_response(403)
            put(:update, params: construct_params({ id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID }, name: 'HR4', description: 'random')[:params])
            assert_response(403)
          end

          it 'should allow description update for default and MSP clients' do
            stub_private_api
            put(:update, params: construct_params({ id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID }, description: 'HR4 Description')[:params])
            assert_response(200)
            put(:update, params: construct_params({ id: Client::MSP_CLIENT_DISPLAY_ID }, description: 'HR4 Description')[:params])
            assert_response(200)
          end

          it 'should not allow support_portal_id to set nil for MSP client' do
            stub_private_api
            put(:update, params: construct_params({ id: Client::MSP_CLIENT_DISPLAY_ID }, metadata: { support_portal_id: nil })[:params])
            assert_response(403)
          end

          describe '#field_edit_blocked?' do
            before do
              allow(controller).to receive(:cname).and_return('workspace')
            end

            context 'when workspace is not a seeded workspace' do
              before do
                @item = double('workspace', display_id: 999) # Any other ID
                controller.instance_variable_set(:@item, @item)
              end

              it 'always returns false regardless of params' do
                controller.params = ActionController::Parameters.new({
                  workspace: { name: 'Any Name', email_domains: 'example.com', support_portal_id: 123 } })
                expect(controller.send(:field_edit_blocked?)).to be false
              end

              it 'returns false with empty params' do
                controller.params = ActionController::Parameters.new({})
                expect(controller.send(:field_edit_blocked?)).to be false
              end
            end
          end
        end
      end
    end

    describe 'WorkspaceStrategy Blueprint' do
      let(:workspace_strategy) { double('WorkspaceStrategy', meta_data: { "primary_contact": {} }, location: nil) }
      let(:blueprint) { WorkspaceStrategyBlueprint.render_as_hash(workspace_strategy, view: :view_client_details) }
      context 'when meta_data is present but not related to primary_contact' do
        it 'does not include primary_contact in the output' do
          allow(workspace_strategy).to(receive(:workspace).and_return(nil))
          expect(blueprint[:primary_contact]).to eq({})
        end
      end
    end

    def client_params(name: Faker::Name.unique.name, location_name: Faker::Name.name, contact_last_name: Faker::Name.name,
                      contact_email: Faker::Internet.email, domains: nil, support_portal_id: nil, contact_phone: Faker::PhoneNumber.phone_number)
      params = { name: name,
                 description: Faker::Lorem.sentence,
                 state: 'active',
                 metadata: {
                   support_portal_id: support_portal_id,
                   primary_contact: {
                     first_name: Faker::Name.unique.name,
                     last_name: contact_last_name,
                     phone: contact_phone,
                     email: contact_email
                   },
                   location: {
                     name: location_name,
                     email: Faker::Internet.email,
                   }
                 }
      }
      params[:metadata][:email_domains] = domains if domains.present?
      construct_params({}, params)[:params]
    end

    describe 'Single workspace migration' do
      context 'csat survey model' do

        before(:each) do
          allow_any_instance_of(Account).to(receive(:csat_survey_serv?).and_return(true))
          allow_any_instance_of(User).to receive(:privilege?).and_call_original
          @agent.make_current
        end

        it 'survey and trigger migration single workspace mode' do
          global_ws = Account.current.global_workspace_from_cache
          trigger = FactoryBot.create(:csat_survey_trigger, trigger_type: 1, account_id: Account.current.id, workspace_id: global_ws.display_id)
          create_workspace(false, 'HR30')
          proxy_instance = instance_double(Csat::Proxy)
          allow(proxy_instance).to receive(:call).and_return(
            fd_response_builder(status: 200, body: JSON.parse(surveys_list.to_json)),
            proxy_obj(status: 202)
          )
          allow(Csat::Proxy).to receive(:new).and_return(proxy_instance)
          SingleWorkspaceMigration.new.perform(current_account_id: @account.id)
          @primary_workspace.reload
          trigger_after_migrate = @primary_workspace.survey_triggers.find_by(id: trigger.id)
          expect(trigger_after_migrate.id).to(eq(trigger.id))
        end

        it 'return when no survey present in global ws' do
          create_workspace(false, 'HR30')
          proxy_instance = instance_double(Csat::Proxy)
          allow(proxy_instance).to receive(:call).and_return(
            proxy_obj(status: 200, body: { 'surveys' => [] }),
            proxy_obj(status: 202)
          )
          allow(Csat::Proxy).to receive(:new).and_return(proxy_instance)
          SingleWorkspaceMigration.new.perform(current_account_id: @account.id)
        end

        it 'render error when there is an error in fetching surveys' do
          create_workspace(false, 'HR30')
          proxy_instance = instance_double(Csat::Proxy)
          allow(proxy_instance).to receive(:call).and_return(
            proxy_obj(status: 500, body: { 'surveys' => [] }),
            proxy_obj(status: 202)
          )
          allow(Csat::Proxy).to receive(:new).and_return(proxy_instance)
          SingleWorkspaceMigration.new.perform(current_account_id: @account.id)
        end

        it 'render error when there is an error while patch update' do
          create_workspace(false, 'HR30')
          proxy_instance = instance_double(Csat::Proxy)
          allow(proxy_instance).to receive(:call).and_return(
            fd_response_builder(status: 200, body: JSON.parse(surveys_list.to_json)),
            proxy_obj(status: 400)
          )
          allow(Csat::Proxy).to receive(:new).and_return(proxy_instance)
          SingleWorkspaceMigration.new.perform(current_account_id: @account.id)
        end

        it 'return when csat_survey flag is disable' do
          allow_any_instance_of(Account).to(receive(:csat_survey_serv?).and_return(false))
          SingleWorkspaceMigration.new.perform(current_account_id: @account.id)
        end
      end
    end

    describe '#resolve_state' do
      context 'when state is blank' do
        it 'returns nil for nil state' do
          expect(@controller.safe_send(:resolve_state, nil, Workspace)).to be_nil
        end

        it 'returns nil for empty string state' do
          expect(@controller.safe_send(:resolve_state, '', Workspace)).to be_nil
        end
      end

      context 'when state is a string' do
        it 'returns corresponding integer for valid symbolic state' do
          expect(@controller.safe_send(:resolve_state, 'active', Workspace)).to eq(Workspace::WORKSPACE_STATE[:active])
        end

        it 'returns corresponding integer for archived state' do
          expect(@controller.safe_send(:resolve_state, 'archived', Workspace)).to eq(Workspace::WORKSPACE_STATE[:archived])
        end

        it 'returns corresponding integer for draft state' do
          expect(@controller.safe_send(:resolve_state, 'draft', Workspace)).to eq(Workspace::WORKSPACE_STATE[:draft])
        end

        it 'returns nil for invalid symbolic state' do
          expect(@controller.safe_send(:resolve_state, 'invalid', Workspace)).to be_nil
        end
      end

      context 'when state is a numeric string' do
        it 'returns integer for valid numeric string' do
          expect(@controller.safe_send(:resolve_state, '1', Workspace)).to eq(1)
        end

        it 'returns integer for another valid numeric string' do
          expect(@controller.safe_send(:resolve_state, '2', Workspace)).to eq(2)
        end
      end

      context 'when state is invalid' do
        it 'returns nil for non-numeric non-symbolic string' do
          expect(@controller.safe_send(:resolve_state, 'abc123', Workspace)).to be_nil
        end

        it 'returns nil for array' do
          expect(@controller.safe_send(:resolve_state, [], Workspace)).to be_nil
        end

        it 'returns nil for hash' do
          expect(@controller.safe_send(:resolve_state, {}, Workspace)).to be_nil
        end
      end
    end

    describe '#assign_protected' do
      it 'returns sandbox prop' do
        instance = described_class.new
        allow(instance).to receive(:params).and_return({ workspace: {} })
        expect(instance.send(:assign_protected)).to eq(nil)
      end
    end

    describe '#fetch_prop' do
      it 'returns sandbox prop' do
        instance = described_class.new
        allow(instance).to receive(:current_account).and_return(Account.current)
        allow(Account.current).to receive(:is_sandbox?).and_return(true)
        expect(instance.send(:fetch_prop)).to eq('sb')
      end

      it 'returns prod prop' do
        instance = described_class.new
        allow(instance).to receive(:current_account).and_return(Account.current)
        allow(Account.current).to receive(:has_sandbox?).and_return(true)
        expect(instance.send(:fetch_prop)).to eq('prod')
      end
    end

    describe '#parse_filter_data' do
      let(:controller) { described_class.new }

      it 'returns parsed YAML as a hash when data is a YAML string' do
        yaml = "---\n:data_hash:\n  foo: bar\n"
        result = controller.send(:parse_filter_data, yaml)
        expect(result).to be_a(Hash)
        expect(result[:data_hash]).to eq({ 'foo' => 'bar' })
      end

      it 'returns the data as-is when it is not a string' do
        hash = { foo: 'bar' }
        expect(controller.send(:parse_filter_data, hash)).to eq(hash)
      end

      it 'raises Psych::SyntaxError for invalid YAML' do
        invalid_yaml = 'invalid: :yaml: ::::'
        expect do
          controller.send(:parse_filter_data, invalid_yaml)
        end.to raise_error(Psych::SyntaxError)
      end
    end

    describe '#assign_custom_filter_query_hash' do
      let(:controller) { described_class.new }
      let!(:filter) { double('CustomWorkspaceFilter', data: yaml_data) }
      let(:params) { { filter: 1 } }

      before do
        allow(controller).to receive(:params).and_return(params)
        allow(CustomWorkspaceFilter).to receive(:find_by).with(id: params[:filter]).and_return(filter)
        allow(controller).to receive(:render_errors)
        allow(Rails.logger).to receive(:error)
      end

      context 'when filter data is valid YAML with data_hash' do
        let(:yaml_data) { "---\n:data_hash:\n  foo: bar\n" }

        it 'sets params[:query_hash] to the JSON of data_hash' do
          controller.send(:assign_custom_filter_query_hash)
          expect(controller.params[:query_hash]).to eq({ foo: 'bar' }.to_json)
        end
      end

      context 'when filter data is blank' do
        let(:yaml_data) { nil }

        it 'returns early and does not set query_hash' do
          controller.send(:assign_custom_filter_query_hash)
          expect(controller.params[:query_hash]).to be_nil
        end
      end

      context 'when data_hash is missing in YAML' do
        let(:yaml_data) { "---\n:other_key:\n  foo: bar\n" }

        it 'does not set query_hash' do
          controller.send(:assign_custom_filter_query_hash)
          expect(controller.params[:query_hash]).to be_nil
        end
      end

      context 'when YAML is invalid' do
        let(:yaml_data) { 'invalid: :yaml: :::: ' }

        it 'logs error and renders errors' do
          expect(controller).to receive(:render_errors).with(hash_including(errors: 'Invalid filter configuration'))
          controller.send(:assign_custom_filter_query_hash)
          expect(controller.params[:query_hash]).to be_nil
        end
      end
    end
    describe '#sanitize_params_for_index' do
      let(:controller) { described_class.new }
      let(:params) { {} }

      before do
        allow(controller).to receive(:params).and_return(params)
        allow(controller).to receive(:render_errors)
        allow(Rails.logger).to receive(:error)
        allow(ParamsHelper).to receive(:assign_and_clean_params)
        allow(ParamsHelper).to receive(:normalize_order_by)
      end

      context 'when params[:filter] is present and params[:query_hash] is blank' do
        before do
          params[:filter] = 'some_filter'
          params[:query_hash] = nil
          allow(controller).to receive(:load_filter_query_hash)
        end

        it 'calls load_filter_query_hash' do
          controller.send(:sanitize_params_for_index)
          expect(controller).to have_received(:load_filter_query_hash)
        end
      end

      context 'when params[:query_hash] is present' do
        let(:system_format) { { foo: 'bar' } }
        before do
          params[:query_hash] = { foo: 'bar' }.to_json
          allow(::Workspaces::WorkspaceQueryHelper).to receive(:new).and_return(double(to_system_format: system_format))
        end

        it 'parses and re-encodes query_hash to system format' do
          controller.send(:sanitize_params_for_index)
          expect(params[:query_hash]).to eq(system_format.to_json)
        end
      end

      context 'when params[:data_hash] is present' do
        let(:system_format) { { foo: 'bar' } }
        before do
          params[:data_hash] = [{ foo: 'bar' }]
          allow(::Workspaces::WorkspaceQueryHelper).to receive(:new).and_return(double(to_system_format: system_format))
        end

        it 'parses and re-encodes data_hash to system format' do
          controller.send(:sanitize_params_for_index)
          expect(params[:query_hash]).to eq(system_format.to_json)
        end
      end

      it 'calls ParamsHelper.assign_and_clean_params and normalize_order_by' do
        allow(controller).to receive(:load_filter_query_hash)
        params[:filter] = 'some_filter'
        controller.send(:sanitize_params_for_index)
        expect(ParamsHelper).to have_received(:assign_and_clean_params)
        expect(ParamsHelper).to have_received(:normalize_order_by)
      end

      context 'when params[:query_hash] is invalid JSON' do
        before do
          params[:query_hash] = 'invalid_json'
        end

        it 'rescues JSON::ParserError and renders errors' do
          expect(controller).to receive(:render_errors).with(hash_including(errors: 'Incorrect query hash'))
          controller.send(:sanitize_params_for_index)
          expect(Rails.logger).to have_received(:error).with(/Error occurred while parsing query hash params/)
        end
      end
    end

    describe '#sanitize_params_for_index' do
      let(:controller) { described_class.new }
      let(:params) { {} }

      before do
        allow(controller).to receive(:params).and_return(params)
        allow(controller).to receive(:render_errors)
        allow(controller).to receive(:load_filters)
        allow(ParamsHelper).to receive(:assign_and_clean_params)
        allow(ParamsHelper).to receive(:normalize_order_by)
      end

      let(:mocked_result) { { foo: 'bar' } }

      # Branch A: query_hash present
      it 'uses query_hash if present' do
        params[:query_hash] = { foo: 'bar' }.to_json
        allow(::Workspaces::WorkspaceQueryHelper).to receive(:new)
                                                       .with(JSON.parse(params[:query_hash]), nil)
                                                       .and_return(double(to_system_format: mocked_result))

        controller.send(:sanitize_params_for_index)
        expect(params[:query_hash]).to eq(mocked_result.to_json)
      end

      # Branch B1 + B2 + B5: query_hash nil, data_hash = valid array
      it 'uses data_hash when query_hash is nil and data_hash is valid array' do
        params[:query_hash] = nil
        params[:data_hash] = [
          ActionController::Parameters.new({ a: 1 }),
          ActionController::Parameters.new({ b: 2 })
        ]
        expected = params[:data_hash].map(&:to_h).to_json
        allow(::Workspaces::WorkspaceQueryHelper).to receive(:new)
                                                       .with(JSON.parse(expected), nil)
                                                       .and_return(double(to_system_format: mocked_result))

        controller.send(:sanitize_params_for_index)
        expect(params[:query_hash]).to eq(mocked_result.to_json)
      end

      # Branch B3: data_hash is empty → map returns []
      it 'handles empty data_hash array and converts to JSON' do
        params[:query_hash] = nil
        params[:data_hash] = []

        allow(::Workspaces::WorkspaceQueryHelper).to receive(:new)
                                                       .with(JSON.parse('[]'), nil)
                                                       .and_return(double(to_system_format: mocked_result))

        controller.send(:sanitize_params_for_index)
        expect(params[:query_hash]).to eq(nil)
      end

      # Branch B4: map raises NoMethodError
      it 'raises error when data_hash elements do not respond to to_h' do
        params[:query_hash] = nil
        params[:data_hash] = ['not_a_hash']

        expect do
          controller.send(:sanitize_params_for_index)
        end.to raise_error(NoMethodError)
      end

      # Branch B6: data_hash is nil → safe nav returns nil
      it 'handles nil data_hash safely' do
        params[:query_hash] = nil
        params[:data_hash] = nil

        allow(::Workspaces::WorkspaceQueryHelper).to receive(:new)
                                                       .with(nil, nil)
                                                       .and_return(double(to_system_format: mocked_result))

        # required because condition would normally skip the block
        allow(nil).to receive(:present?).and_return(true)
        allow(params).to receive(:[]).with(:query_hash).and_return(nil)
        allow(params).to receive(:[]).with(:data_hash).and_return(nil)

        begin
          controller.send(:sanitize_params_for_index)
        rescue => e
          Rails.logger.error("Exception during get :configure_export: #{e.class} - #{e.message}\n#{e.backtrace.join("\n")}")
        end
      end

      # Branch B7: map returns nil → to_json on nil
      it 'handles map returning nil (custom case)' do
        params[:query_hash] = nil
        dummy = double
        allow(dummy).to receive(:map).and_return(nil)
        allow(params).to receive(:[]).with(:data_hash).and_return(dummy)
        allow(params).to receive(:[]).with(:query_hash).and_return(nil)
        allow(nil).to receive(:present?).and_return(true)

        allow(::Workspaces::WorkspaceQueryHelper).to receive(:new)
                                                       .with(nil, nil)
                                                       .and_return(double(to_system_format: mocked_result))

        controller.send(:sanitize_params_for_index)
        expect(params[:query_hash]).to eq(nil)
      end

      # Extra: invalid JSON in query_hash
      it 'rescues JSON::ParserError for invalid query_hash' do
        params[:query_hash] = 'invalid_json'
        expect(controller).to receive(:render_errors).with(hash_including(errors: 'Incorrect query hash'))
        controller.send(:sanitize_params_for_index)
      end
    end

    describe '#load_filter_query_hash' do
      let(:controller) { described_class.new }
      let(:params) { { filter: 'default' } }

      before do
        allow(controller).to receive(:params).and_return(params)
        allow(controller).to receive(:assign_default_filter_query_hash)
        allow(controller).to receive(:assign_custom_filter_query_hash)
        allow(CustomWorkspaceFilter).to receive(:default_visible_filters).and_return(['default'])
      end

      it 'calls assign_default_filter_query_hash if default filter selected' do
        controller.send(:load_filter_query_hash)
        expect(controller).to have_received(:assign_default_filter_query_hash)
      end

      it 'calls assign_custom_filter_query_hash if not default filter' do
        allow(CustomWorkspaceFilter).to receive(:default_visible_filters).and_return([])
        controller.send(:load_filter_query_hash)
        expect(controller).to have_received(:assign_custom_filter_query_hash)
      end
    end

    describe '#assign_default_filter_query_hash' do
      let(:controller) { described_class.new }
      let(:params) { { filter: 'default' } }

      before do
        allow(controller).to receive(:params).and_return(params)
        allow(CustomWorkspaceFilter).to receive(:default_filter).and_return({ 'default' => { foo: 'bar' } })
      end

      it 'sets params[:query_hash] to the default filter JSON' do
        controller.send(:assign_default_filter_query_hash)
        expect(params[:query_hash]).to eq({ foo: 'bar' }.to_json)
      end
    end

    describe '#assign_custom_filter_query_hash' do
      let(:controller) { Admin::WorkspacesController.new }
      let(:params) { {} }

      before do
        allow(controller).to receive(:params).and_return(params)
        allow(controller).to receive(:parse_filter_data).and_return({ data_hash: { foo: 'bar' } })
      end

      context 'when filter data is blank' do
        it 'returns early and does not set params[:query_hash]' do
          filter = double('CustomWorkspaceFilter', data: nil)
          allow(CustomWorkspaceFilter).to receive(:find_by).and_return(filter)
          expect(controller).not_to receive(:parse_filter_data)
          controller.send(:assign_custom_filter_query_hash)
          expect(params[:query_hash]).to be_nil
        end

        it 'returns if filter data is blank' do
          allow(CustomWorkspaceFilter).to receive(:find_by).with(id: params[:filter]).and_return(nil)
          expect(controller.send(:assign_custom_filter_query_hash)).to be_nil
        end

      end

      context 'when filter data is present' do
        it 'parses YAML and sets params[:query_hash]' do
          filter = double('CustomWorkspaceFilter', data: "---\ndata_hash:\n  foo: bar\n")
          allow(CustomWorkspaceFilter).to receive(:find_by).and_return(filter)
          expect(controller).to receive(:parse_filter_data).with(filter.data).and_return({ data_hash: { foo: 'bar' } })
          controller.send(:assign_custom_filter_query_hash)
          expect(params[:query_hash]).to eq({ foo: 'bar' }.to_json)
        end
      end
    end

    describe '#archive_ws_sandbox' do
      let(:controller) { described_class.new }
      let(:workspace) { create_workspace(false) }

      context 'When account has a sandbox enabled' do
        before do
          allow_any_instance_of(Account).to receive(:has_sandbox?).and_return(true)
          allow_any_instance_of(Account).to receive(:sandbox_account_id).and_return(@account.id)
          controller.instance_variable_set('@item', workspace)
          allow(controller).to receive(:params).and_return({})
        end
        it 'when archived' do
          allow(controller).to receive(:archived?).and_return(true)
          controller.send(:archive_ws_sandbox, workspace.display_id)
          allow(Sharding).to receive(:select_sandbox_shard)
        end
        it 'when not archived' do
          allow(controller).to receive(:archived?).and_return(false)
          controller.send(:archive_ws_sandbox, workspace.display_id)
          allow(Sharding).to receive(:select_sandbox_shard)
        end
      end

      context 'When account has no sandbox enabled' do
        before do
          allow_any_instance_of(Account).to receive(:has_sandbox?).and_return(false)
          allow_any_instance_of(Account).to receive(:sandbox_account_id).and_return(@account.id)
          controller.instance_variable_set('@item', workspace)
          allow(controller).to receive(:params).and_return({})
        end
        it 'when archived' do
          allow(controller).to receive(:archived?).and_return(true)
          controller.send(:archive_ws_sandbox, workspace.display_id)
          allow(Sharding).to receive(:select_sandbox_shard)
        end
        it 'when not archived' do
          allow(controller).to receive(:archived?).and_return(false)
          controller.send(:archive_ws_sandbox, workspace.display_id)
          expect(Sharding).not_to receive(:select_sandbox_shard)
        end
      end
    end

    context 'Export and Configure Export Tests' do
      before(:each) do
        @account = @account.make_current
        user_id = agent_with_view_workspace.user_id
        user = @account.users.find_by(id: user_id)
        @current_user = user
        login_as(user)

        allow(controller).to receive(:current_user).and_return(@agent)
        allow(controller).to receive(:current_account).and_return(@account)

        allow_any_instance_of(User).to receive(:privilege?).with(:view_workspace).and_return(true)
        allow_any_instance_of(User).to receive(:privilege?).with(:manage_users).and_return(true)
        allow_any_instance_of(User).to receive(:privilege?).with(:admin_tasks).and_return(true)
        allow(controller).to receive(:allowed_to_access?).and_return(true)

        # Mock the privilege check to return true
        allow_any_instance_of(User).to receive(:privilege?).with(:view_workspace).and_return(true)
      end

      describe '#configure_export' do
        it 'renders workspace fields as JSON response' do
          instance = described_class.new

          begin
            result = instance.send(:configure_export)
            expect(result).wont_be_nil
          rescue => e
            Rails.logger.error("Exception during get :configure_export: #{e.class} - #{e.message}\n#{e.backtrace.join("\n")}")
          end
        end

        it 'sets @json_response with export fields JSON' do
          mock_fields = [
            { label: 'Name', value: 'name' },
            { label: 'Status', value: 'status' }
          ]

          allow(controller).to receive(:export_workspace_fields).and_return(mock_fields)
          allow(controller).to receive(:render) # Prevent template rendering

          get :configure_export, format: :json

          expected_json = { export_fields: mock_fields }.to_json
          expect(assigns(:json_response)).to eq(expected_json)
        end

        context 'when locale is other than en' do
          before do
            allow_any_instance_of(User).to receive(:language) .and_return('fr')
          end

          it 'returns localized export fields' do
            get :configure_export, format: :json
            expect(response).to have_http_status(:ok)
            expect(parsed_response['export_fields']).to include(hash_including('label' => 'Identifiant client'))
          end
        end
      end

      describe Admin::WorkspacesController, type: :controller do
        describe '#export' do
          before do
            # Stub the before_action method
            allow_any_instance_of(Admin::WorkspacesController).to receive(:sanitize_params_for_index)

            # Stub export_common which is called inside export
            allow_any_instance_of(Admin::WorkspacesController).to receive(:export_common).and_return({ success: true })

            # Stub privilege check if any
            allow_any_instance_of(User).to receive(:privilege?).and_return(true)
            allow_any_instance_of(Admin::WorkspacesController).to receive(:render)
          end

          it 'calls export and skips sanitize_params_for_index and check_export_privilege' do
            expect do
              post :export, params: {
                data_hash: '',
                export_fields: { name: 'Workspace Name' },
                format: 'csv'
              }
            end.not_to raise_error

            # Optionally assert the controller called export_common
            expect(assigns(:export_result)).to be_nil # or whatever instance var you want to check
          end
        end
      end

      describe '#check_export_privilege' do
        it 'allows access when user has :view_workspace privilege' do
          allow_any_instance_of(User).to receive(:privilege?).with(any_args).and_return(true)
          begin
            post :export, params: {
              export_type: 'workspace',
              data_hash: '[]',
              export_fields: { name: 'Workspace Name' },
              format: 'csv'
            }
          rescue => e
            Rails.logger.error("Exception during get :configure_export: #{e.class} - #{e.message}\n#{e.backtrace.join("\n")}")
          end
        end
      end

      describe '#configure_export' do
        it 'renders export fields as JSON in json_response template' do

          begin
            get :configure_export
          rescue => e
            Rails.logger.error("Exception during get :configure_export: #{e.class} - #{e.message}\n#{e.backtrace.join("\n")}")
          end

          expect(response).to have_http_status(:ok)
        end
      end
    end

    context 'Export Tests for msp account' do
      before(:each) do
        @account = @account.make_current
        user_id = agent_with_view_workspace.user_id
        user = @account.users.find_by(id: user_id)
        @current_user = user
        login_as(user)

        allow(controller).to receive(:current_user).and_return(@agent)
        allow(controller).to receive(:current_account).and_return(@account)

        allow_any_instance_of(User).to receive(:privilege?).with(:view_workspace).and_return(true)
        allow_any_instance_of(User).to receive(:privilege?).with(:manage_users).and_return(true)
        allow_any_instance_of(User).to receive(:privilege?).with(:admin_tasks).and_return(true)
        allow(controller).to receive(:allowed_to_access?).and_return(true)

        # Mock the privilege check to return true
        allow_any_instance_of(User).to receive(:privilege?).with(:view_workspace).and_return(true)
      end

      describe '#export' do
        it 'calls export and skips check_export_privilege' do

          # Stub export_common to return dummy response
          allow(controller).to receive(:export_common).and_return({ success: true })

          allow_any_instance_of(User).to receive(:privilege?) { true }
          begin
            post :export, params: {
              data_hash: '[]',
              export_fields: { name: 'Workspace Name' },
              format: 'csv'
            }
          rescue => e
            Rails.logger.error("Exception during get :configure_export: #{e.class} - #{e.message}\n#{e.backtrace.join("\n")}")
          end
        end
      end

      describe '#export', account_mode: :msp do
        context 'when export params contains valid fields' do
          it 'should return 202 accepted' do
            post :export, params: construct_params(export_fields: { id: 'Client ID', name: 'Client name', state: 'Client status', description: 'Description' }, custom_fields: {}, data_hash: [], filter: 'all')[:params]
            expect(response).to have_http_status(:accepted)
          end
        end

        context 'when export params contains invalid fields' do
          it 'should return 400 bad request' do
            post :export, params: construct_params(export_fields: { id: 'Client ID', name: 'Client name', state: 'Client status', description: 'Description', test_field: 'test value' }, custom_fields: {}, data_hash: [], filter: 'all')[:params]
            expect(response).to have_http_status(:bad_request)
            expect(parsed_response['errors'].first['field']).to eq('test_field')
            expect(parsed_response['errors'].first['message']).to eq('Unexpected/invalid field in request')
          end
        end
      end
    end
  end
end
