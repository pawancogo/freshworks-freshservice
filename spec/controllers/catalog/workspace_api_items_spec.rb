# frozen_string_literal: true
require 'spec_helper'
require Rails.root.join('spec/support/roles_helper.rb')
require Rails.root.join('spec/support/users_helper.rb')
require Rails.root.join('spec/support/group_helper.rb')
require Rails.root.join('spec/support/itil/catalog_item_helper.rb')
require Rails.root.join('spec/support/routes_helper.rb')

describe Catalog::ApiItemsController, type: :controller do
  include Catalog::ItemHelper
  include RolesHelper
  include UsersHelper
  include GroupHelper
  include RoutesHelper

  setup :activate_authlogic

  context 'api catalog items' do
    before do
      allow_any_instance_of(User).to receive(:check_for_agent_role_validity).and_return(nil)
      Account.fetch_by_id(@account.id).make_current
      @account = Account.current

      allow_any_instance_of(Workspace::Path::WebPath).to receive(:matches?).and_return(true)

      fake_routes do
        tr = proc do
          constraints Workspace::Path::WebPath.new do
            scope 'ws/:workspace_id', as: 'workspaces' do
              namespace :catalog, path: 'service_catalog' do
                resources :items, controller: 'api_items', only: [:index]
              end
            end
          end
        end
        public_routes_for(tr)
      end

      scopes = Helpdesk::Roles::ALL_SCOPE_PERMISSION_MAP.each_with_object({}) do |(permission, scope_id), scps|
        scps[permission] = scope_id if Helpdesk::Roles::ACCOUNT_ADMINISTRATOR.include?(permission)
      end
      @admin_role = create_role(privilege_list: Helpdesk::Roles::ACCOUNT_ADMINISTRATOR, modules_scope: scopes)
      gws = @account.workspaces.find_by(template_type: Workspace::WORKSPACE_GLOBAL_TEMPLATE)
      ws_info = {
        workspace_info: [
          {workspace_id: gws.display_id, observer_of: [], member_of: [],
            roles: [{role_id: @admin_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk']}]}
        ]
      }
      @admin_user = add_test_esm_agent(@account, ws_info)
    end

    after(:all) do
      Account.fetch_by_id(@account.id).make_current
      @account = Account.current
      @account.reload.make_current
      @admin_role.try(:destroy)
      @admin_user.try(:destroy)
    end

    before(:each) do
      log_in(@admin_user)
      @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(@admin_user.single_access_token, 'X')
    end

    it 'should not be listed for invalid workspace' do
      get :index, params: {workspace_id: Faker::Number.between(from: 100, to: 200), version: :v2}, format: :json
      response.status.should be_eql(403)
    end

    it 'should not be listed for global workspace' do
      get :index, params: {workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, version: :v2}, format: :json
      response.status.should be_eql(403)
    end

    it 'should be listed for valid workspace' do
      sc = create_service_category(workspace_id: Workspace.primary_workspace.display_id)
      create_service_item(sc.id, workspace_id: Workspace.primary_workspace.display_id)

      get :index, params: {category_id: sc.id, workspace_id: Workspace.primary_workspace.display_id, version: :v2}, format: :json

      response.status.should be_eql(200)
      JSON.parse(response.body)['service_items'].count.should be_eql(1)
    end
  end
end
