# frozen_string_literal: true

require_relative '../../spec/helpers/status_page/configs_helper'
require_relative '../../spec/helpers/status_page/incidents_helper'

RSpec.describe 'StatusPage::Incidents', type: :request do
  include RolesHelper
  include GroupHelper
  include TicketHelper
  include StatusPage::ConfigsHelper
  include StatusPage::IncidentsHelper
  include UsersHelper

  before_all do
    make_account_current do
      @account = Account.current
      Workspace.primary_workspace.make_current if Workspace.primary_workspace
    end
  end

  let_it_be(:admin_user) { User.find_by(email: 'sample@freshservice.com') }
  let(:headers) { {} }
  let_it_be(:ticket) { create_ticket }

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

  describe 'POST /api/_/tickets/:ticket_id/status-pages/:status_page_id/incidents' do
    context 'privilege scenarios' do
      context 'when agent has manage_status_page_incidents privilege but not in the workspace of the ticket' do
        let(:new_it_ws) do
          Account.current.workspaces.create!(
            name: 'Secondary IT Workspace',
            state: Workspace::WORKSPACE_STATE[:active],
            template_type: Workspace::TEMPLATE_TYPE[:it],
            primary: false,
            seed_template_data: false
          )
        end

        it 'returns 403' do
          test_role = create_role(privilege_list: %w[manage_status_page_incidents])
          ws_info = {
            workspace_info: [
              { workspace_id: new_it_ws.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2 }] }
            ]
          }
          user = add_test_esm_agent(Account.current, ws_info)

          headers['Authorization'] = generate_authorization_header(user)
          post "/api/_/tickets/#{ticket.display_id}/status-pages/#{Faker::Number.number(digits: 3)}/incidents",
               params: { incident: incident_params }.to_json,
               headers: headers

          expect(response).to have_http_status(:forbidden)
        end
      end
    end
  end

  describe 'PUT /api/_/tickets/:ticket_id/status-pages/:status_page_id/incidents/:id' do
    context 'privilege scenarios' do
      context 'when agent has manage_status_page_incidents privilege but not in the workspace of the ticket' do
        let(:new_it_ws) do
          Account.current.workspaces.create!(
            name: 'Secondary IT Workspace for Update',
            state: Workspace::WORKSPACE_STATE[:active],
            template_type: Workspace::TEMPLATE_TYPE[:it],
            primary: false,
            seed_template_data: false
          )
        end

        it 'returns 403' do
          test_role = create_role(privilege_list: %w[manage_status_page_incidents])
          ws_info = {
            workspace_info: [
              { workspace_id: new_it_ws.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2 }] }
            ]
          }
          user = add_test_esm_agent(Account.current, ws_info)

          headers['Authorization'] = generate_authorization_header(user)

          put "/api/_/tickets/#{ticket.display_id}/status-pages/#{Faker::Number.number(digits: 3)}/incidents/#{Faker::Number.number(digits: 1)}",
               params: { incident: incident_resolve_params }.to_json,
               headers: headers

          expect(response).to have_http_status(:forbidden)
        end
      end
    end
  end

  describe 'GET /api/_/tickets/:ticket_id/status-pages/:status_page_id/incidents/:id' do
    context 'privilege scenarios' do
      context 'when agent has manage_tickets privilege but not in the workspace of the ticket' do
        let(:new_it_ws) do
          Account.current.workspaces.create!(
            name: 'Secondary IT Workspace for Get',
            state: Workspace::WORKSPACE_STATE[:active],
            template_type: Workspace::TEMPLATE_TYPE[:it],
            primary: false,
            seed_template_data: false
          )
        end

        it 'returns 403' do
          test_role = create_role(privilege_list: %w[manage_tickets])
          ws_info = {
            workspace_info: [
              { workspace_id: new_it_ws.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2 }] }
            ]
          }
          user = add_test_esm_agent(Account.current, ws_info)

          headers['Authorization'] = generate_authorization_header(user)

          get "/api/_/tickets/#{ticket.display_id}/status-pages/#{Faker::Number.number(digits: 3)}/incidents/#{Faker::Number.number(digits: 1)}",
              headers: headers

          expect(response).to have_http_status(:forbidden)
        end
      end
    end
  end

  describe 'DELETE /api/_/tickets/:ticket_id/status-pages/:status_page_id/incidents/:id' do
    context 'privilege scenarios' do
      context 'when agent has delete_status_page_incidents privilege but not in the workspace of the ticket' do
        let(:new_it_ws) do
          Account.current.workspaces.create!(
            name: 'Secondary IT Workspace for Delete',
            state: Workspace::WORKSPACE_STATE[:active],
            template_type: Workspace::TEMPLATE_TYPE[:it],
            primary: false,
            seed_template_data: false
          )
        end

        it 'returns 403' do
          test_role = create_role(privilege_list: %w[delete_status_page_incidents])
          ws_info = {
            workspace_info: [
              { workspace_id: new_it_ws.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2 }] }
            ]
          }
          user = add_test_esm_agent(Account.current, ws_info)

          headers['Authorization'] = generate_authorization_header(user)

          delete "/api/_/tickets/#{ticket.display_id}/status-pages/#{Faker::Number.number(digits: 3)}/incidents/#{Faker::Number.number(digits: 1)}",
                 headers: headers

          expect(response).to have_http_status(:forbidden)
        end
      end
    end
  end
end
