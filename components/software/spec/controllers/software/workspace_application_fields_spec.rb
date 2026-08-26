# frozen_string_literal: true
require_relative '../../spec_helper'
require Rails.root.join('components/cmdb/spec/helpers/cmdb/cmdb_test_helper.rb')
require Rails.root.join('spec/support/roles_helper.rb')

describe Software::ApplicationFieldsController, type: :controller, v2_controller: true do
  routes { Software::Engine.routes }

  include Cmdb::CmdbTestHelper
  include RolesHelper

  setup :activate_authlogic

  context 'application_fields' do
    before_all do
      Account.fetch_by_id(@account.id).make_current
      @account = Account.current

      create_cmdb_application_form
    end

    after(:all) do
      Account.fetch_by_id(@account.id).make_current
      @account = Account.current
    end
    it 'should be accessible with view_ci privilege' do
      view_role = create_role(privilege_list: ['view_ci'])
      ws_info = {
        workspace_info: [
          {workspace_id: Workspace.primary_workspace.display_id, observer_of: [], member_of: [],
            roles:[{role_id: view_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk']}]}
        ]
      }
      user = add_test_esm_agent(@account, ws_info)
      log_in(user)

      get :index, params: {version: 'v2', format: :json}

      expect(response).to be_successful
    end

    it 'should be accessible with manage_configuration_settings privilege' do
      config_role = create_role(privilege_list: ['manage_configuration_settings'])
      gws = @account.workspaces.find_by(template_type: Workspace::WORKSPACE_GLOBAL_TEMPLATE)
      ws_info = {
        workspace_info: [
          {workspace_id: gws.display_id, observer_of: [], member_of: [],
            roles:[{role_id: config_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk']}]}
        ]
      }
      user = add_test_esm_agent(@account, ws_info)
      log_in(user)

      get :index, params: {version: 'v2', format: :json}

      expect(response).to be_successful
    end
  end
end
