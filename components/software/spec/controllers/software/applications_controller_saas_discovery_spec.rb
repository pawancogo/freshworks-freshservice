# frozen_string_literal: true

require_relative '../../spec_helper'
require Rails.root.join('spec/support/roles_helper.rb')
require Rails.root.join('spec/support/users_helper.rb')

module Software
  RSpec.describe ApplicationsController, type: :controller, v2_controller: true do
    routes { Software::Engine.routes }
    include(Software::ApplicationsTestHelper)
    include(Software::ApplicationUsersTestHelper)
    include(JsonPattern)
    include RolesHelper
    include UsersHelper

    before { setup }

    def setup
      super
      stub_private_api
      @account.features.cmdb.create unless @account.features_included?(:cmdb)
      @account.features.saas_app_management.create unless @account.features_included?(:saas_app_management)
    end

    describe 'saas_app_stats' do
      it 'should render access denied if cmdb feature is not present' do
        @account.features.cmdb.destroy
        @account.reload
        get :saas_app_stats, controller_params
        assert_response 403
        expect(parse_response(response.body)).to match_json_expression(request_error_pattern('require_feature', feature: 'Cmdb'))
      ensure
        @account.features.cmdb.create
      end

      context 'workspace_case' do
        before_all do
          RSpec::Mocks.with_temporary_scope do
            allow_any_instance_of(User).to receive(:check_for_agent_role_validity).and_return(nil)
            @account.make_current
            allow_any_instance_of(Cmdb::ApplicationForm).to receive(:push_all_non_lookup_fields).and_return(true)
            allow_any_instance_of(Cmdb::ApplicationForm).to receive(:push_updated_fields).and_return(true)

            create_cmdb_application_form
            Software::WorkspaceMigrator.new(@account).up

            @ws1 = @account.workspaces.create(
              name: 'Workspace1', account_id: @account.id, state: Workspace::WORKSPACE_STATE[:active],
              template_type: Workspace::TEMPLATE_TYPE[:it]
            )

            @view_role = create_role(privilege_list: ['view_ci'])
            @manage_role = create_role(privilege_list: ['manage_ci'])
            # Cmdb::Application.unscoped.where(account_id: @account.id).destroy_all
          end
        end

        after(:all) do
          RoleDeleteService.new({role_obj: @view_role}).call
          RoleDeleteService.new({role_obj: @manage_role}).call
          Software::WorkspaceMigrator.new(@account).down
        end

        before(:each) do
          @account.reload
        end

        it 'should not render without view_ci privilege' do
          ws_info = {
            workspace_info: [
              {workspace_id: @ws1.display_id, observer_of: [], member_of: [],
                roles:[{role_id: @manage_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk']}]}
            ]
          }
          user = add_test_esm_agent(@account, ws_info)
          log_in(user)
          @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(user.single_access_token, 'X')
          get :saas_app_stats, controller_params
          response.status.should be_eql(403)
        end

        it 'should render workspace specific count for user with view_ci privilege' do
          (1..3).each do |n|
            app = create_application({name: "#{n}_app", application_type: Cmdb::Application::APP_TYPES.key(:saas), workspace_id: @ws1.display_id})
            create_app_user({application: app})
          end
          ws_info = {
            workspace_info: [
              {workspace_id: @ws1.display_id, observer_of: [], member_of: [],
                roles:[{role_id: @view_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk']}]}
            ]
          }
          user = add_test_esm_agent(@account, ws_info)
          log_in(user)
          @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(user.single_access_token, 'X')
          saas_app_count = Account.current.cmdb_applications.where(workspace_id: User.current.user_workspace_ids(:view_ci), application_type: Cmdb::Application::APP_TYPES.key(:saas)).count
          saas_user_count = Account.current.cmdb_applications.joins(:application_users).where(workspace_id: User.current.user_workspace_ids(:view_ci), application_type: Cmdb::Application::APP_TYPES.key(:saas)).select('COUNT(DISTINCT cmdb_application_users.user_id) AS total_user_count')[0].total_user_count
          get :saas_app_stats, controller_params
          assert_response 200
          expect(parse_response(response.body)).to match_json_expression({total_apps: saas_app_count, total_users: saas_user_count})
        end
      end
    end
  end
end
