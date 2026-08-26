# frozen_string_literal: true
require_relative '../../spec_helper'
require Rails.root.join('components/cmdb/spec/helpers/cmdb/cmdb_test_helper.rb')
require Rails.root.join('components/software/spec/helpers/software/application_installations_test_helper.rb')
require Rails.root.join('components/cmdb/spec/helpers/cmdb/product_helper.rb')
require Rails.root.join('spec/support/roles_helper.rb')
require Rails.root.join('spec/support/users_helper.rb')

describe Asset::RelationshipsController, type: :controller, v2_controller: true do
  routes { Asset::Engine.routes }

  include Software::ApplicationInstallationsTestHelper
  include Asset::RelationshipsTestHelper
  include Cmdb::CmdbTestHelper
  include RolesHelper
  include UsersHelper
  include Cmdb::ProductHelper

  setup :activate_authlogic

  context 'cmdb_ci_relationships' do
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
      @account.ci_relationships.destroy_all
      Cmdb::Application.unscoped.where(account_id: @account.id).destroy_all
      Cmdb::ConfigItem.unscoped.where(account_id: @account.id).destroy_all
    end

    before do
      allow_any_instance_of(Cmdb::ApplicationForm).to receive(:push_all_non_lookup_fields).and_return(true)
      allow_any_instance_of(Cmdb::ApplicationForm).to receive(:push_updated_fields).and_return(true)
      @account.reload
    end

    it 'bulk_destroy should not destroy relationships of non permissible software' do
      ci_type = @account.ci_types.first
      asset1 = @account.config_items.create(
        name:Faker::Name.name,
        ci_type_id: ci_type.id,
        roots_ref_id: ci_type.ref_id,
        workspace_id: @ws1.display_id
      )
      app1 = create_cmdb_application(name: Faker::Lorem.characters(number: 30), workspace_id: @ws1.display_id)
      relation1 = create_relationship(asset1, app1, @account.relationship_types.first)

      asset2 = @account.config_items.create(
        name:Faker::Name.name,
        ci_type_id: ci_type.id,
        roots_ref_id: ci_type.ref_id,
        workspace_id: @ws1.display_id
      )
      app2 = create_cmdb_application(name: Faker::Lorem.characters(number: 30), workspace_id: @ws2.display_id)
      relation2 = create_relationship(asset2, app2, @account.relationship_types.first)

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

      Sidekiq::Testing.inline! do
        delete :bulk_destroy, construct_params({ids: [relation1.id, relation2.id].join(',')})
      end

      response.status.should be_eql(207)
      access_denied_relation = JSON[response.body].detect { |rel| rel['id'] == relation2.id }
      access_denied_relation.should_not be_empty
      access_denied_relation['http_code'].should be_eql(403)
    end
  end
end
