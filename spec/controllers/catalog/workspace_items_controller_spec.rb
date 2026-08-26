# frozen_string_literal: true
require Rails.root.join('spec/spec_helper.rb')
require Rails.root.join('spec/support/roles_helper.rb')
require Rails.root.join('spec/support/itil/catalog_item_helper.rb')

describe Catalog::ItemsController, type: :controller do
  include Catalog::ItemHelper
  include RolesHelper

  setup :activate_authlogic

  context 'workspace changes' do
    before do
      allow_any_instance_of(User).to receive(:check_for_agent_role_validity).and_return(nil)
      Account.fetch_by_id(@account.id).make_current
      @account = Account.current


      @ws1 = @account.workspaces.create(
        name: 'Workspace1', account_id: @account.id, state: Workspace::WORKSPACE_STATE[:active],
        template_type: Workspace::TEMPLATE_TYPE[:it]
      )

      @ws2 = @account.workspaces.create(
        name: 'Workspace2', account_id: @account.id, state: Workspace::WORKSPACE_STATE[:active],
        template_type: Workspace::TEMPLATE_TYPE[:it]
      )

      scopes = Helpdesk::Roles::ALL_SCOPE_PERMISSION_MAP.each_with_object({}) do |(permission, scope_id), scps|
        scps[permission] = scope_id if Helpdesk::Roles::ACCOUNT_ADMINISTRATOR.include?(permission)
      end
      @catalog_role = create_role(privilege_list: %w(admin_tasks edit_service_catalog delete_service_catalog))
      @admin_role = create_role(privilege_list: Helpdesk::Roles::ACCOUNT_ADMINISTRATOR, modules_scope: scopes)
      allow_any_instance_of(Workspace::Path::WebPath).to receive(:matches?).and_return(true)
    end

    after(:all) do
      Account.fetch_by_id(@account.id).make_current
      @account = Account.current
      @ws1.try(:destroy)
      @ws2.try(:destroy)
      @admin_role.try(:destroy)
      Account.fetch_by_id(@account.id).make_current
      @account = Account.current
    end

    it 'should bulk update agent workspace visibility' do
      gws = @account.workspaces.find_by(template_type: Workspace::WORKSPACE_GLOBAL_TEMPLATE)
      sc = create_service_category(workspace_id: @ws1.display_id)
      si = create_service_item(sc.id, workspace_id: @ws1.display_id)
      si_ids = [si.id]
      ws_ids = [@ws2.display_id]

      ws_info = {
        workspace_info: [
          {workspace_id: @ws1.display_id, observer_of: [], member_of: [],
            roles: [{role_id: @admin_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk']}]},
          {workspace_id: gws.display_id, observer_of: [], member_of: [],
            roles: [{role_id: @catalog_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk']}]}
        ]
      }
      user = add_test_agent(@account, ws_info.merge(role: @admin_role.id))
      log_in(user)

      put(:bulk_update, params: {workspace_id: @ws1.display_id, ids: si_ids, user_type: 'agent', catalog_item: {
        agent_group_visibility: WorkspaceStrategies::Helpers::ServiceCatalog.fetch('agent_group_visibility_scope')[:workspace_level],
        agent_workspace_visibilities: {group_id: ws_ids}}})

      expect(response).to have_http_status(:no_content)
      expect(si.reload.agent_workspace_visibilities.pluck(:group_id)).to match_array(ws_ids)
    end

    it 'should redirect for global workspace' do
      gws = @account.workspaces.find_by(template_type: Workspace::WORKSPACE_GLOBAL_TEMPLATE)
      ws_info = {
        workspace_info: [
          {workspace_id: gws.display_id, observer_of: [], member_of: [],
            roles: [{role_id: @admin_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk']}]}
        ]
      }
      user = add_test_agent(@account, ws_info.merge(role: @admin_role.id))
      log_in(user)

      get(:index, params: {workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID}, format: 'html')
      response.should redirect_to support_login_path
    end

    it 'should redirect for invalid workspace' do
      gws = @account.workspaces.find_by(template_type: Workspace::WORKSPACE_GLOBAL_TEMPLATE)
      ws_info = {
        workspace_info: [
          {workspace_id: gws.display_id, observer_of: [], member_of: [],
            roles: [{role_id: @admin_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk']}]}
        ]
      }
      user = add_test_agent(@account, ws_info.merge(role: @admin_role.id))
      log_in(user)

      get(:index, params: {workspace_id: Faker::Number.number(digits: 6)}, format: 'html')
      response.should redirect_to support_login_path
    end
  end
end
