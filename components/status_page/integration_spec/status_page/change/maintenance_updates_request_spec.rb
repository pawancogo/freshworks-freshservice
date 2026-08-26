# frozen_string_literal: true

require Rails.root.join('components/change/spec/helpers/change/change_window_test_helper.rb')
require_relative '../../../spec/helpers/status_page/configs_helper'
require_relative '../../../spec/helpers/status_page/incident_updates_helper'

RSpec.describe 'StatusPage::Change::MaintenanceUpdates', type: :request do
  include RolesHelper
  include GroupHelper
  include Itil::ChangeHelper
  include Change::ChangeWindowsTestHelper
  include StatusPage::ConfigsHelper
  include StatusPage::IncidentUpdatesHelper
  include UsersHelper

  before_all do
    make_account_current do
      @account = Account.current
      Workspace.primary_workspace.make_current if Workspace.primary_workspace
    end
  end

  let_it_be(:admin_user) { User.find_by(email: 'sample@freshservice.com') }
  let(:headers) { {} }
  let_it_be(:change) { create_change }
  let_it_be(:sp_maintenance_id) { Faker::Number.number(digits: 1).to_i }

  before do
    make_account_current do
      enable_feature(:status_page)
      enable_feature(:service_awareness)
      headers['HTTP_COOKIE'] = generate_cookie(admin_user)
      Workspace.primary_workspace.make_current if Workspace.primary_workspace
      save_status_page_config
    end
  end

  after do
    make_account_current do
      disable_feature(:status_page)
      disable_feature(:service_awareness)
    end
  end

  describe 'GET /api/_/changes/:change_id/status-pages/:status_page_id/maintenances/:maintenance_id/updates' do
    context 'privilege scenarios' do
      context 'when agent has view_changes privilege but not in the workspace of the change' do
        let(:new_it_ws) do
          Account.current.workspaces.create!(
            name: 'Secondary IT Workspace for Get Change Maintenance Updates (view)',
            state: Workspace::WORKSPACE_STATE[:active],
            template_type: Workspace::TEMPLATE_TYPE[:it],
            primary: false,
            seed_template_data: false
          )
        end

        it 'returns 403' do
          test_role = create_role(privilege_list: %w[view_changes])
          ws_info = {
            workspace_info: [
              { workspace_id: new_it_ws.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2 }] }
            ]
          }
          user = add_test_esm_agent(Account.current, ws_info)

          headers['Authorization'] = generate_authorization_header(user)

          get "/api/_/changes/#{change.display_id}/status-pages/#{Faker::Number.number(digits: 1)}/maintenances/#{sp_maintenance_id}/updates",
              headers: headers

          expect(response).to have_http_status(:forbidden)
        end
      end

      context 'when agent has upsert_change_status_page_maintenances privilege but not in the workspace of the change' do
        let(:new_it_ws) do
          Account.current.workspaces.create!(
            name: 'Secondary IT Workspace for Get Change Maintenance Updates (upsert)',
            state: Workspace::WORKSPACE_STATE[:active],
            template_type: Workspace::TEMPLATE_TYPE[:it],
            primary: false,
            seed_template_data: false
          )
        end

        it 'returns 403' do
          test_role = create_role(privilege_list: %w[view_changes upsert_change_status_page_maintenances])
          ws_info = {
            workspace_info: [
              { workspace_id: new_it_ws.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2 }] }
            ]
          }
          user = add_test_esm_agent(Account.current, ws_info)

          headers['Authorization'] = generate_authorization_header(user)

          get "/api/_/changes/#{change.display_id}/status-pages/#{Faker::Number.number(digits: 1)}/maintenances/#{sp_maintenance_id}/updates",
              headers: headers

          expect(response).to have_http_status(:forbidden)
        end
      end
    end
  end

  describe 'POST /api/_/changes/:change_id/status-pages/:status_page_id/maintenances/:maintenance_id/updates' do
    context 'privilege scenarios' do
      context 'when agent has upsert_change_status_page_maintenances privilege but not in the workspace of the change' do
        let(:new_it_ws) do
          Account.current.workspaces.create!(
            name: 'Secondary IT Workspace for Create Change Maintenance Update',
            state: Workspace::WORKSPACE_STATE[:active],
            template_type: Workspace::TEMPLATE_TYPE[:it],
            primary: false,
            seed_template_data: false
          )
        end

        it 'returns 403' do
          test_role = create_role(privilege_list: %w[view_changes upsert_change_status_page_maintenances])
          ws_info = {
            workspace_info: [
              { workspace_id: new_it_ws.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2 }] }
            ]
          }
          user = add_test_esm_agent(Account.current, ws_info)

          headers['Authorization'] = generate_authorization_header(user)
          post "/api/_/changes/#{change.display_id}/status-pages/#{Faker::Number.number(digits: 1)}/maintenances/#{Faker::Number.number(digits: 1)}/updates",
               params: { maintenance_update: incident_update_create_params }.to_json,
               headers: headers

          expect(response).to have_http_status(:forbidden)
        end
      end
    end
  end

  describe 'PUT /api/_/changes/:change_id/status-pages/:status_page_id/maintenances/:maintenance_id/updates/:id' do
    context 'privilege scenarios' do
      context 'when agent has upsert_change_status_page_maintenances privilege but not in the workspace of the change' do
        let(:new_it_ws) do
          Account.current.workspaces.create!(
            name: 'Secondary IT Workspace for Update Change Maintenance Update',
            state: Workspace::WORKSPACE_STATE[:active],
            template_type: Workspace::TEMPLATE_TYPE[:it],
            primary: false,
            seed_template_data: false
          )
        end

        it 'returns 403' do
          test_role = create_role(privilege_list: %w[view_changes upsert_change_status_page_maintenances])
          ws_info = {
            workspace_info: [
              { workspace_id: new_it_ws.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2 }] }
            ]
          }
          user = add_test_esm_agent(Account.current, ws_info)

          headers['Authorization'] = generate_authorization_header(user)

          put "/api/_/changes/#{change.display_id}/status-pages/#{Faker::Number.number(digits: 1)}/maintenances/#{Faker::Number.number(digits: 1)}/updates/#{Faker::Number.number(digits: 1)}",
              params: { maintenance_update: incident_update_update_params }.to_json,
              headers: headers

          expect(response).to have_http_status(:forbidden)
        end
      end
    end
  end

  describe 'DELETE /api/_/changes/:change_id/status-pages/:status_page_id/maintenances/:maintenance_id/updates/:id' do
    context 'privilege scenarios' do
      context 'when agent has delete_change_status_page_maintenances privilege but not in the workspace of the change' do
        let(:new_it_ws) do
          Account.current.workspaces.create!(
            name: 'Secondary IT Workspace for Delete Change Maintenance Update',
            state: Workspace::WORKSPACE_STATE[:active],
            template_type: Workspace::TEMPLATE_TYPE[:it],
            primary: false,
            seed_template_data: false
          )
        end

        it 'returns 403' do
          test_role = create_role(privilege_list: %w[view_changes delete_change_status_page_maintenances])
          ws_info = {
            workspace_info: [
              { workspace_id: new_it_ws.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2 }] }
            ]
          }
          user = add_test_esm_agent(Account.current, ws_info)

          headers['Authorization'] = generate_authorization_header(user)

          delete "/api/_/changes/#{change.display_id}/status-pages/#{Faker::Number.number(digits: 1)}/maintenances/#{Faker::Number.number(digits: 1)}/updates/#{Faker::Number.number(digits: 1)}",
                 headers: headers

          expect(response).to have_http_status(:forbidden)
        end
      end
    end
  end
end
