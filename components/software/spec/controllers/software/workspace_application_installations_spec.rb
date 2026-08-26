# frozen_string_literal: true
require_relative '../../spec_helper'
require Rails.root.join('components/cmdb/spec/helpers/cmdb/cmdb_test_helper.rb')
require Rails.root.join('components/cmdb/spec/helpers/cmdb/product_helper.rb')
require Rails.root.join('spec/support/roles_helper.rb')
require Rails.root.join('spec/support/users_helper.rb')

describe Software::ApplicationInstallationsController, type: :controller, v2_controller: true do
  routes { Software::Engine.routes }

  include Software::ApplicationInstallationsTestHelper
  include Cmdb::CmdbTestHelper
  include RolesHelper
  include UsersHelper
  include Cmdb::ProductHelper

  setup :activate_authlogic

  context 'cmdb_application_installations' do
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
        Cmdb::ConfigItem.unscoped.where(account_id: @account.id).destroy_all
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

    it 'cannot be created for non permissible application' do
      app = create_cmdb_application(workspace_id: @ws1.display_id)
      asset = create_config_item(ci_type_id: @account.ci_types.computer.id)

      ws_info = {
        workspace_info: [
          {workspace_id: @ws2.display_id, observer_of: [], member_of: [], roles:[{role_id: @manage_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk']}]}
        ]
      }
      user = add_test_esm_agent(@account, ws_info)
      log_in(user)
      @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(user.single_access_token, 'X')

      installation_params = {
        application_id: app.id,
        application_installation: {
          application_id: app.id,
          installation_machine_id: asset.display_id,
          installation_date: (Time.now - rand(100).days).utc.iso8601,
          installation_path: Faker::Lorem.characters(number: 15),
          version: Faker::Lorem.characters(number: 15)
        },
        version: 'v2'
      }
      post :create, params: installation_params, format: :json

      response.status.should be_eql(403)
    end

    it 'can be created for permissible application' do
      app = create_cmdb_application(workspace_id: @ws1.display_id)
      asset = create_config_item(ci_type_id: @account.ci_types.computer.id, workspace_id: @ws1.display_id)

      ws_info = {
        workspace_info: [
          {workspace_id: @ws1.display_id, observer_of: [], member_of: [], roles:[
            {role_id: @view_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk']},
            {role_id: @manage_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk']},
            {role_id: @delete_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk']}]}
        ]
      }
      user = add_test_esm_agent(@account, ws_info)
      log_in(user)
      @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(user.single_access_token, 'X')

      installation_params = {
        application_id: app.id,
        application_installation: {
          application_id: app.id,
          installation_machine_id: asset.display_id,
          installation_date: (Time.now - rand(100).days).utc.iso8601,
          installation_path: Faker::Lorem.characters(number: 15),
          version: Faker::Lorem.characters(number: 15)
        },
        version: 'v2'
      }
      post :create, params: installation_params, format: :json

      response.status.should be_eql(201)
    end

    it 'installation cannot be created without manage privilege' do
      app = create_cmdb_application(workspace_id: @ws1.display_id)
      asset = create_config_item(ci_type_id: @account.ci_types.computer.id)

      ws_info = {
        workspace_info: [
          {workspace_id: @ws1.display_id, observer_of: [], member_of: [], roles:[{role_id: @view_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk']}]}
        ]
      }
      user = add_test_esm_agent(@account, ws_info)
      log_in(user)
      @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(user.single_access_token, 'X')

      installation_params = {
        application_id: app.id,
        application_installation: {
          installation_machine_id: asset.display_id,
          installation_date: (Time.now - rand(100).days).utc.iso8601,
          installation_path: Faker::Lorem.characters(number: 15),
          version: Faker::Lorem.characters(number: 15)
        },
        version: 'v2'
      }
      post :create, params: installation_params, format: :json

      response.status.should be_eql(403)
    end
  end
end
