# frozen_string_literal: true
require 'spec_helper'
RSpec.describe Itil::ProblemTaskFieldsController, type: :controller, v2_controller: true do
  routes { Helpkit::Application.routes }
  include UsersHelper
  include RolesHelper
  include GroupHelper
  include WorkspaceHelper
  before(:each) do
    setup
  end
  describe '#index' do
    context '#ESM privilege verification' do
      before(:each) do
        @account = Account.current
        @account.reload
        @primary_ws = Workspace.primary_workspace

      end
      def workspace_info(role)
        {
          workspace_info: [
            { workspace_id: @primary_ws.display_id, observer_of: [], member_of: [], roles: [{ role_id: role.id }] }
          ]
        }
      end
      it 'should load problem task fields if user has view problem access' do
        test_role = create_role(privilege_list: %w[view_problems])
        user = add_test_esm_agent(@account, workspace_info(test_role))
        @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(user.single_access_token, 'X')
        get :index, params: controller_params(version: 'private')[:params]
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      end
      it 'should load problem task fields if user has edit problem access' do
        test_role = create_role(privilege_list: %w[edit_problems])
        user = add_test_esm_agent(@account, workspace_info(test_role))
        @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(user.single_access_token, 'X')
        get :index, params: controller_params(version: 'private')[:params]
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      end
      it 'should load problem task fields if user has helpdesk action access' do
        test_role = create_role(privilege_list: %w[helpdesk_actions])
        user = add_test_esm_agent(@account, workspace_info(test_role))
        @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(user.single_access_token, 'X')
        get :index, params: controller_params(version: 'private')[:params]
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      end
    end
  end
end
