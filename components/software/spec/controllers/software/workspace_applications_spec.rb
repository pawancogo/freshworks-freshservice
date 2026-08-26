# frozen_string_literal: true
require_relative '../../spec_helper'
require Rails.root.join('components/cmdb/spec/helpers/cmdb/cmdb_test_helper.rb')
require Rails.root.join('components/cmdb/spec/helpers/cmdb/vendor_helper.rb')
require Rails.root.join('components/cmdb/spec/helpers/cmdb/product_helper.rb')
require Rails.root.join('spec/support/roles_helper.rb')
require Rails.root.join('spec/support/users_helper.rb')

describe Software::ApplicationsController, type: :controller, v2_controller: true do
  routes { Software::Engine.routes }

  include Software::ApplicationInstallationsTestHelper
  include Cmdb::CmdbTestHelper
  include RolesHelper
  include UsersHelper
  include Cmdb::ProductHelper
  include Cmdb::VendorHelper

  setup :activate_authlogic

  def wrap_cname(params)
    { application: params }
  end

  context 'cmdb_applications' do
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

        @ws2 = @account.workspaces.create(
          name: 'Workspace2', account_id: @account.id, state: Workspace::WORKSPACE_STATE[:active],
          template_type: Workspace::TEMPLATE_TYPE[:it]
        )

        @view_role = create_role(privilege_list: ['view_ci'])
        @manage_role = create_role(privilege_list: ['manage_ci'])
        @delete_role = create_role(privilege_list: ['delete_ci'])
        Cmdb::Application.unscoped.where(account_id: @account.id).destroy_all
      end
    end

    after(:all) do
      RoleDeleteService.new({role_obj: @view_role}).call
      RoleDeleteService.new({role_obj: @manage_role}).call
      RoleDeleteService.new({role_obj: @delete_role}).call
      Software::WorkspaceMigrator.new(@account).down
    end

    before(:each) do
      @account.reload
    end

    it 'should be created with workspace' do
      vendor = create_itil_vendor
      ws_info = {
        workspace_info: [
          {workspace_id: @ws1.display_id, observer_of: [], member_of: [],
            roles:[{role_id: @manage_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk']}]}
        ]
      }
      user = add_test_esm_agent(@account, ws_info)
      log_in(user)
      @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(user.single_access_token, 'X')

      create_params = {
        application: {
          name: Faker::Lorem.words(number: 3).join(''), description: Faker::Lorem.words(number: 10).join(''), notes: Faker::Lorem.words(number: 10).join(''),
          status: 'managed', application_type: 'saas', publisher_id: vendor.id, managed_by_id: user.id,
          workspace_id: @ws1.display_id
        },
        version: 'v2'
      }

      post :create, params: create_params, format: :json

      expect(response).to be_successful
    end

    it 'should test move workspace - user has provision to the new workspace' do
      ws_info = {
        workspace_info: [
          { workspace_id: @ws1.display_id, observer_of: [], member_of: [],
            roles: [{ role_id: @manage_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk'] }] },
          { workspace_id: @ws2.display_id, observer_of: [], member_of: [],
            roles: [{ role_id: @manage_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk'] }] }
        ]
      }
      user = add_test_esm_agent(@account, ws_info)
      log_in(user)
      @request.env['HTTP_AUTHORIZATION'] =
        ActionController::HttpAuthentication::Basic.encode_credentials(user.single_access_token, 'X')

      app2 = create_cmdb_application(workspace_id: @ws1.display_id)
      params = { id: app2.id, workspace_id: @ws2.display_id }
      put :move_workspace, params: params, format: :json
      app2.reload
      app2.workspace_id.should be_eql(@ws2.display_id)
    end

    it 'should test move workspace - user does not have provision to the new workspace' do
      ws_info = {
        workspace_info: [
          { workspace_id: @ws1.display_id, observer_of: [], member_of: [],
            roles: [{ role_id: @manage_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk'] }] }
        ]
      }
      user = add_test_esm_agent(@account, ws_info)
      log_in(user)
      @request.env['HTTP_AUTHORIZATION'] =
        ActionController::HttpAuthentication::Basic.encode_credentials(user.single_access_token, 'X')

      app2 = create_cmdb_application(workspace_id: @ws1.display_id)
      params = { id: app2.id, workspace_id: @ws2.display_id }
      put :move_workspace, params: params, format: :json
      response.status.should be_eql(400)
    end

    it 'should not update without workspace privilege' do
      app = create_cmdb_application(workspace_id: @ws1.display_id)

      ws_info = {
        workspace_info: [
          {workspace_id: @ws2.display_id, observer_of: [], member_of: [],
            roles:[{role_id: @manage_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk']}]}
        ]
      }
      user = add_test_esm_agent(@account, ws_info)
      log_in(user)
      @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(user.single_access_token, 'X')

      params = {
        application: {
          id: app.id, description: Faker::Lorem.words(number: 10).join('')
        },
        id: app.id, version: 'v2'
      }
      put :update, params: params, format: :json

      response.status.should be_eql(403)
    end

    it 'should be shown only if permissible' do
      app1 = create_cmdb_application(workspace_id: Workspace.primary_workspace.display_id)
      app2 = create_cmdb_application(workspace_id: @ws1.display_id)
      app3 = create_cmdb_application(workspace_id: @ws2.display_id)

      ws_info = {
        workspace_info: [
          {workspace_id: @ws1.display_id, observer_of: [], member_of: [],
            roles: [{role_id: @view_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk']}]},
          {workspace_id: @ws2.display_id, observer_of: [], member_of: [],
            roles: [{role_id: @view_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['assigned_items']}]}
        ]
      }
      user = add_test_esm_agent(@account, ws_info)
      log_in(user)
      @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(user.single_access_token, 'X')
      get :index, controller_params

      response.status.should be_eql(200)
      JSON[response.body]['applications'].size.should be_eql(2)
    end

    it 'should be destoryed only if permissible on bulk_destroy' do
      app1 = create_cmdb_application(workspace_id: @ws1.display_id)
      app2 = create_cmdb_application(workspace_id: @ws2.display_id)

      ws_info = {
        workspace_info: [
            {workspace_id: @ws1.display_id, observer_of: [], member_of: [],
              roles: [{role_id: @delete_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk']}]}
          ]
        }
      user = add_test_esm_agent(@account, ws_info)
      log_in(user)
      @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(user.single_access_token, 'X')

      delete :bulk_destroy, construct_params({ids: [app1.id, app2.id].join(',')})

      response.status.should be_eql(207)
    end

    it 'installations should not be visible for non permissible software' do
      app = create_cmdb_application(workspace_id: @ws1.display_id)
      app_inst = create_installation(application: app)

      ws_info = {
        workspace_info: [
          {
            workspace_id: @ws2.display_id, observer_of: [], member_of: [],
            roles: [{role_id: @view_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk']}]
          }
        ]
      }
      user = add_test_esm_agent(@account, ws_info)
      log_in(user)
      @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(user.single_access_token, 'X')

      get :installations, construct_params({id: app.id})

      response.status.should be_eql(403)
    end

    it 'installations should be visible for permissible software' do
      app = create_cmdb_application(workspace_id: @ws1.display_id)
      app_inst = create_installation(application: app)

      ws_info = {
        workspace_info: [
          {
            workspace_id: @ws1.display_id, observer_of: [], member_of: [],
            roles: [{role_id: @view_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['assigned_items']}]
          }
        ]
      }
      user = add_test_esm_agent(@account, ws_info)
      log_in(user)
      @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(user.single_access_token, 'X')

      get :installations, construct_params({id: app.id})

      response.status.should be_eql(200)
    end

    context 'Api Filters' do
      before(:each) do
        create_cmdb_application(workspace_id: Workspace.primary_workspace.display_id)
        create_cmdb_application(workspace_id: @ws1.display_id)
        create_cmdb_application(workspace_id: @ws2.display_id)

        ws_info = {
          workspace_info: [
            { workspace_id: @ws1.display_id, observer_of: [], member_of: [],
              roles: [{ role_id: @view_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk'] }] },
            { workspace_id: @ws2.display_id, observer_of: [], member_of: [],
              roles: [{ role_id: @view_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['assigned_items'] }] }
          ]
        }
        user = add_test_esm_agent(@account, ws_info)
        log_in(user)
        @request.env['HTTP_AUTHORIZATION'] =
          ActionController::HttpAuthentication::Basic.encode_credentials(user.single_access_token, 'X')
      end
      it 'should filter the records based on workspace_id' do

        allow_any_instance_of(Software::ApplicationsController).to receive(:validate_filter_params).and_return(true)
        get :index, params: controller_params(workspace_id: @ws2.display_id)[:params]
        response.status.should be_eql(200)
      end

      it 'should return records from user accessible workspaces if workspace id is passed as 0 ' do

        allow_any_instance_of(Software::ApplicationsController).to receive(:validate_filter_params).and_return(true)
        allow_any_instance_of(User).to receive(:privilege?).and_return(true)
        get :index, params: controller_params(workspace_id: 0)[:params]
        response.status.should be_eql(200)
      end
    end

    describe '#save_onboarding_progress' do
      before(:each) do
        Config.destroy_nuo_progress!
        Config.clear_cache_for(:nuo_progress)
      end

      context 'when can_save_progress? returns false' do
        it 'should not save onboarding guide progress' do
          allow(controller).to receive(:can_save_progress?).and_return(false)
          vendor = create_itil_vendor
          ws_info = {
            workspace_info: [
              {workspace_id: @ws1.display_id, observer_of: [], member_of: [],
                roles:[{role_id: @manage_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk']}]}
            ]
          }
          user = add_test_esm_agent(@account, ws_info)
          log_in(user)
          @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(user.single_access_token, 'X')

          create_params = {
            application: {
              name: Faker::Lorem.words(number: 3).join(''), description: Faker::Lorem.words(number: 10).join(''), notes: Faker::Lorem.words(number: 10).join(''),
              status: 'managed', application_type: 'saas', publisher_id: vendor.id, managed_by_id: user.id,
              workspace_id: @ws1.display_id
            },
            version: 'v2'
          }

          post :create, params: create_params, format: :json

          response.should be_successful
          expect(Config.nuo_progress).to be_nil
        end
      end

      context 'when can_save_progress? returns true' do
        it 'should save onboarding guide progress' do
          allow(controller).to receive(:can_save_progress?).and_return(true)
          vendor = create_itil_vendor
          ws_info = {
            workspace_info: [
              {workspace_id: @ws1.display_id, observer_of: [], member_of: [],
                roles:[{role_id: @manage_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk']}]}
            ]
          }
          user = add_test_esm_agent(@account, ws_info)
          log_in(user)
          @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(user.single_access_token, 'X')

          create_params = {
            application: {
              name: Faker::Lorem.words(number: 3).join(''), description: Faker::Lorem.words(number: 10).join(''), notes: Faker::Lorem.words(number: 10).join(''),
              status: 'managed', application_type: 'saas', publisher_id: vendor.id, managed_by_id: user.id,
              workspace_id: @ws1.display_id
            },
            version: 'v2'
          }

          post :create, params: create_params, format: :json
          response.should be_successful
          expect(Config.nuo_progress[:config]['recommended_features']['asset_management']).to include({'create_software_asset' => true})
        end
      end
    end
  end
end
