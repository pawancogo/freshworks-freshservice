# frozen_string_literal: true
require_relative '../../spec_helper'
require Rails.root.join('components/cmdb/spec/helpers/cmdb/cmdb_test_helper.rb')
require Rails.root.join('components/cmdb/spec/helpers/cmdb/product_helper.rb')
require Rails.root.join('spec/support/roles_helper.rb')
require Rails.root.join('spec/support/users_helper.rb')

describe Asset::RelationshipMapsController, type: :controller, v2_controller: true do
  routes { Asset::Engine.routes }

  include Asset::RelationshipsTestHelper
  include Cmdb::CmdbTestHelper
  include RolesHelper
  include UsersHelper
  include Cmdb::ProductHelper

  setup :activate_authlogic

  context 'cmdb relationship map' do
    before_all do
      @account.make_current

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
      @account.ci_relationships.destroy_all
    end

    before do
      allow_any_instance_of(Cmdb::ApplicationForm).to receive(:push_all_non_lookup_fields).and_return(true)
      allow_any_instance_of(Cmdb::ApplicationForm).to receive(:push_updated_fields).and_return(true)
      @account.reload
    end

    it 'should return nodes for cmdb_application' do
      app1 = create_cmdb_application(name: Faker::Lorem.characters(number: 30), workspace_id: @ws1.display_id)
      app2 = create_cmdb_application(name: Faker::Lorem.characters(number: 30), workspace_id: @ws1.display_id)
      app3 = create_cmdb_application(name: Faker::Lorem.characters(number: 30), workspace_id: @ws2.display_id)

      ws_info = {
        workspace_info: [
          {workspace_id: @ws1.display_id, observer_of: [], member_of: [],
            roles: [{role_id: @view_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['assigned_items']}]},
          {workspace_id: @ws1.display_id, observer_of: [], member_of: [],
            roles: [{role_id: @manage_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['assigned_items']}]}
        ]
      }
      user = add_test_esm_agent(@account, ws_info)
      log_in(user)
      @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(user.single_access_token, 'X')

      get :fetch_nodes, controller_params({module_name: 'applications', id: app1.id, option: 'applications', page: 1, per_page: 5, version: 'private'})
      assert_response(200)
      response.status.should be_eql(200)
      response.body.should =~ Regexp.new(Regexp.escape(app2.name), Regexp::IGNORECASE)
      response.body.should_not =~ Regexp.new(Regexp.escape(app3.name), Regexp::IGNORECASE)
    end

    it 'should return node_relationships' do
      app1 = create_cmdb_application(name: Faker::Lorem.characters(number: 30), workspace_id: @ws1.display_id)
      app2 = create_cmdb_application(name: Faker::Lorem.characters(number: 30), workspace_id: @ws1.display_id)
      app3 = create_cmdb_application(name: Faker::Lorem.characters(number: 30), workspace_id: @ws2.display_id)

      ci_type = @account.ci_types.first
      asset1 = @account.config_items.create(
        name:Faker::Name.name,
        ci_type_id: ci_type.id,
        roots_ref_id: ci_type.ref_id
      )
      relation0 = create_relationship(app1, asset1, @account.relationship_types.order('id')[0])
      relation1 = create_relationship(asset1, app2, @account.relationship_types.order('id')[1])
      relation2 = create_relationship(app2, app3, @account.relationship_types.order('id')[2])

      ws_info = {
        workspace_info: [
          {workspace_id: @ws1.display_id, observer_of: [], member_of: [],
            roles: [{role_id: @view_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk']}]},
          {workspace_id: @ws1.display_id, observer_of: [], member_of: [],
            roles: [{role_id: @manage_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk']}]}
        ]
      }
      user = add_test_esm_agent(@account, ws_info)
      log_in(user)
      @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(user.single_access_token, 'X')

      get :node_relationships, controller_params({module_name: 'applications', id: app1.id, level: 4, version: 'private'})

      response.status.should be_eql(200)
      app3node = JSON[response.body].dig('relationships', 'nodes').detect { |n| n['id'] == app3.id }
      app3node.key?('forbidden').should be_truthy
      app3node['forbidden'].should be_truthy
    end
  end
end
