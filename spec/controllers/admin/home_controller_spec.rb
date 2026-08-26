# frozen_string_literal: true

require 'spec_helper'

describe Admin::HomeController do
  include ControllerTestHelper
  include ClientHelper

  setup :activate_authlogic

  before(:each) do
    login_admin
  end

  describe 'when account mode is msp', account_mode: :msp do
    context '#index' do
      before do
        @account.reload
        @account.technicians.first.make_current
      end

      it 'should render index page for MSP client' do
        get :index, params: { workspace_id: Client::MSP_CLIENT_DISPLAY_ID }
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      end

      it 'should not render default client' do
        get :index, params: { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID }
        expect(response).to have_http_status(404)
      end
    end

    context '#settings' do
      before do
        cookies[:current_workspace_id] = Workspace::PRIMARY_WORKSPACE_DISPLAY_ID
      end

      after do
        cookies.delete(:current_workspace_id)
      end

      it 'should render settings page when user doesnt have view_admin privilege' do
        role = @account.roles.find_by(name: 'IT Supervisor')
        ws_info = {
          role: role.id,
          workspace_info: [
            { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, observer_of: [], member_of: [], roles: [{ role_id: role.id, role_type: Role::ROLE_TYPES[:data], scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk']  }] }
          ]
        }
        user = add_test_agent(@account, ws_info)
        login_as(user)
        get :settings
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      end

      it 'should render settings page when user doesnt have manage_tickets privilege' do
        user_privilege_list = %w(manage_solutions publish_solution)
        role = create_role( { name: Faker::Name.name, privilege_list: user_privilege_list } )
        ws_info = {
          role: role.id,
          workspace_info: [
            { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, observer_of: [], member_of: [], roles: [{ role_id: role.id, role_type: Role::ROLE_TYPES[:data], scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk']  }] }
          ]
        }
        user = add_test_agent(@account, ws_info)
        login_as(user)
        get :settings
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      end

      context 'when msp_client_acl is enabled' do
        before do
          @account.enable_msp_client_acl!
        end

        after do
          @account.clear_msp_client_acl!
        end

        context 'when user has view_admin privilege' do
          let(:role) { create_role(privilege_list: %w[view_admin]) }
          let(:user_role_attributes) do
            [
              { role_id: role.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, assignment_scope: User::TOKEN_MAPPING_BY_KEY[:gl] }
            ]
          end
          let(:user) { add_agent(@account, { role: role.id, user_roles_attributes: user_role_attributes, workspace_info: [] }) }

          before do
            login_as(user)
          end

          it 'should render settings page' do
            get :settings
            expect(response).to have_http_status(:ok)
          end
        end

        context 'when user has manage_tickets privilege' do
          let(:role) { create_role(privilege_list: %w[manage_tickets]) }

          context 'when user has access to all clients' do
            let(:user_role_attributes) do
              [
                { role_id: role.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, assignment_scope: User::TOKEN_MAPPING_BY_KEY[:gl] }
              ]
            end
            let(:user) { add_agent(@account, { role: role.id, user_roles_attributes: user_role_attributes, workspace_info: [] }) }

            before do
              login_as(user)
            end

            it 'should render settings page' do
              get :settings
              expect(response).to have_http_status(:ok)
            end
          end

          context 'when user has access to default client' do
            let(:user_role_attributes) do
              [
                { role_id: role.id, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, assignment_scope: User::TOKEN_MAPPING_BY_KEY[:gl] }
              ]
            end
            let(:user) { add_agent(@account, { role: role.id, user_roles_attributes: user_role_attributes, workspace_info: [] }) }

            before do
              login_as(user)
            end

            it 'should render 404' do
              get :settings
              expect(response).to have_http_status(:not_found)
            end
          end

          context 'when user has access to default client and another client' do
            let(:client) { create_client }
            let(:user_role_attributes) do
              [
                { role_id: role.id, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, assignment_scope: User::TOKEN_MAPPING_BY_KEY[:gl] },
                { role_id: role.id, workspace_id: client.display_id, assignment_scope: User::TOKEN_MAPPING_BY_KEY[:gl] }
              ]
            end
            let(:user) { add_agent(@account, { role: role.id, user_roles_attributes: user_role_attributes, workspace_info: [] }) }

            before do
              login_as(user)
            end

            it 'should render settings page' do
              get :settings
              expect(response).to have_http_status(:ok)
            end
          end
        end
      end
    end
  end
end
