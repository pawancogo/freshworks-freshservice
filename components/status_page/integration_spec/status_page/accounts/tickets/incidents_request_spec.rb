# frozen_string_literal: true

require_relative '../../../../spec/helpers/status_page/configs_helper'
require_relative '../../../../spec/helpers/status_page/incidents_helper'

RSpec.describe 'StatusPage::Accounts::Tickets::Incidents', type: :request do
  include RolesHelper
  include GroupHelper
  include TicketHelper
  include StatusPage::ConfigsHelper
  include StatusPage::IncidentsHelper
  include UsersHelper

  before_all do
    make_account_current do
      @account = Account.current
    end
  end

  let(:admin_user) { User.find_by(email: 'sample@freshservice.com') }
  let(:headers) { {} }
  let(:ticket) { create_ticket }

  before do
    make_account_current do
      enable_feature(:status_page)
      enable_feature(:service_awareness)
      headers['HTTP_COOKIE'] = generate_cookie(admin_user)
      headers.delete('Content-Type')
    end
  end

  after do
    make_account_current do
      disable_feature(:status_page)
      disable_feature(:service_awareness)
    end
  end

  describe 'GET /tickets/:ticket_id/status-pages/incidents' do
    context 'invalid scenarios' do
      context 'when ticket_id is invalid' do
        it 'returns 404', testId: 'TC-61788028' do
          get "/api/_/tickets/#{Faker::Number.number(digits: 8)}/status-pages/incidents", headers: headers
          expect(response).to have_http_status(:not_found)
        end
      end

      context 'when status page feature is not enabled' do
        it 'returns 403' do
          disable_feature(:status_page)
          get "/api/_/tickets/#{ticket.display_id}/status-pages/incidents", headers: headers
          expect(response).to have_http_status(:forbidden)
        end
      end

      context 'when status_page_config is absent for current workspace' do
        it 'returns 404' do
          get "/api/_/tickets/#{ticket.display_id}/status-pages/incidents", headers: headers
          expect(response).to have_http_status(:not_found)
        end
      end

      context 'when status_page account_id is not present in config' do
        before do
          Workspace.primary_workspace.make_current if Workspace.primary_workspace
          config = save_status_page_config
          allow(StatusPage).to receive(:account_config).and_return(
            double(config: { status_pages: config.config[:status_pages] })
          )
        end

        it 'returns 404' do
          get "/api/_/tickets/#{ticket.display_id}/status-pages/incidents", headers: headers
          expect(response).to have_http_status(:not_found)
        end
      end

      context 'when ticket is deleted' do
        let(:deleted_ticket) { create_ticket({ deleted: true }) }

        it 'returns 404', testId: 'TC-61788036' do
          get "/api/_/tickets/#{deleted_ticket.display_id}/status-pages/incidents", headers: headers
          expect(response).to have_http_status(:not_found)
        end
      end
    end

    context 'privilege scenarios' do
      before do
        Workspace.primary_workspace.make_current if Workspace.primary_workspace
        save_status_page_config
      end

      context 'invalid scenarios' do
        context 'when user does not have manage_tickets privilege' do
          it 'returns 403', testId: 'TC-61788029' do
            test_role = create_role(privilege_list: %w[view_ci])
            ws_info = {
              workspace_info: [
                { workspace_id: ticket.workspace.display_id, observer_of: [], member_of: [],
                  roles: [{ role_id: test_role.id, role_type: 2 }] }
              ]
            }
            user = add_test_esm_agent(Account.current, ws_info)
            headers['HTTP_COOKIE'] = generate_cookie(user)
            get "/api/_/tickets/#{ticket.display_id}/status-pages/incidents", headers: headers
            expect(response).to have_http_status(:forbidden)
          end
        end

        context 'when agent has manage_tickets privilege but not in the workspace of the ticket' do
          let(:new_it_ws) do
            Account.current.workspaces.create!(
              name: 'Secondary IT Workspace',
              state: Workspace::WORKSPACE_STATE[:active],
              template_type: Workspace::TEMPLATE_TYPE[:it],
              primary: false,
              display_id: Account.current.workspaces.maximum(:display_id).to_i + 1
            )
          end

          before { ticket }

          it 'returns 403' do
            test_role = create_role(privilege_list: %w[manage_tickets])
            ws_info = {
              workspace_info: [
                { workspace_id: new_it_ws.display_id, observer_of: [], member_of: [],
                  roles: [{ role_id: test_role.id, role_type: 2 }] }
              ]
            }
            user = add_test_esm_agent(Account.current, ws_info)
            headers['HTTP_COOKIE'] = generate_cookie(user)
            get "/api/_/tickets/#{ticket.display_id}/status-pages/incidents", headers: headers
            expect(response).to have_http_status(:forbidden)
          end
        end

        context 'when ticket is assigned to a group' do
          context 'when agent has manage_tickets privilege with group scope' do
            context 'when agent is not part of the group' do
              let!(:ticket) { create_ticket({}, group1) }
              let(:group1) { create_group(Account.current, workspace_id: Workspace.primary_workspace) }

              it 'returns 403' do
                test_role = create_role(privilege_list: %w[manage_tickets])
                group = create_group(Account.current, workspace_id: ticket.workspace.display_id)
                ws_info = {
                  workspace_info: [
                    { workspace_id: ticket.workspace.display_id, observer_of: [], member_of: [group.id],
                      roles: [{ role_id: test_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['member_groups'], role_type: 2 }] }
                  ]
                }
                user = add_test_esm_agent(Account.current, ws_info)
                headers['HTTP_COOKIE'] = generate_cookie(user)
                get "/api/_/tickets/#{ticket.display_id}/status-pages/incidents", headers: headers
                expect(response).to have_http_status(:forbidden)
              end
            end
          end
        end

        context 'when ticket is assigned to an agent' do
          context 'when agent has manage_tickets privilege with assigned scope' do
            context 'when ticket is not assigned to the logged in agent' do
              let(:agent) { add_test_esm_agent(Account.current) }
              let(:ticket) { create_ticket({ responder_id: agent.id }) }

              it 'returns 403' do
                test_role = create_role(privilege_list: %w[manage_tickets])
                ws_info = {
                  workspace_info: [
                    { workspace_id: ticket.workspace.display_id, observer_of: [], member_of: [],
                      roles: [{ role_id: test_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['assigned_items'], role_type: 2 }] }
                  ]
                }
                user = add_test_esm_agent(Account.current, ws_info)
                headers['HTTP_COOKIE'] = generate_cookie(user)
                get "/api/_/tickets/#{ticket.display_id}/status-pages/incidents", headers: headers
                expect(response).to have_http_status(:forbidden)
              end
            end
          end
        end
      end

      context 'valid scenarios' do
        context 'when user has manage_tickets privilege' do
          it 'returns 200', testId: %w[TC-61788025 TC-61788030] do
            test_role = create_role(privilege_list: %w[manage_tickets])
            ws_info = {
              workspace_info: [
                { workspace_id: ticket.workspace.display_id, observer_of: [], member_of: [],
                  roles: [{ role_id: test_role.id, role_type: 2 }] }
              ]
            }
            user = add_test_esm_agent(Account.current, ws_info)
            headers['HTTP_COOKIE'] = generate_cookie(user)
            get "/api/_/tickets/#{ticket.display_id}/status-pages/incidents", headers: headers
            expect(response).to have_http_status(:ok)
          end
        end

        context 'when ticket is assigned to a group' do
          context 'when user has manage_tickets privilege with group scope' do
            context 'when agent is part of the group' do
              let!(:ticket) { create_ticket({}, group) }
              let(:group) { create_group(Account.current) }

              it 'returns 200' do
                test_role = create_role(privilege_list: %w[manage_tickets])
                ws_info = {
                  workspace_info: [
                    { workspace_id: ticket.workspace.display_id, observer_of: [], member_of: [group.id],
                      roles: [{ role_id: test_role.id, role_type: 2, scope: User::SCOPE_MAPPING_BY_TOKEN['member_groups'] }] }
                  ]
                }
                user = add_test_esm_agent(Account.current, ws_info)
                headers['HTTP_COOKIE'] = generate_cookie(user)
                get "/api/_/tickets/#{ticket.display_id}/status-pages/incidents", headers: headers
                expect(response).to have_http_status(:ok)
              end
            end
          end
        end

        context 'when ticket is assigned to an agent' do
          context 'when user has manage_tickets privilege with assigned scope' do
            context 'when ticket is assigned to the logged in agent' do
              it 'returns 200' do
                test_role = create_role(privilege_list: %w[manage_tickets])
                ws_info = {
                  workspace_info: [
                    { workspace_id: ticket.workspace.display_id, observer_of: [], member_of: [],
                      roles: [{ role_id: test_role.id, role_type: 2, scope: User::SCOPE_MAPPING_BY_TOKEN['assigned_items'] }] }
                  ]
                }
                user = add_test_esm_agent(Account.current, ws_info)
                ticket.update(responder_id: user.id)
                headers['HTTP_COOKIE'] = generate_cookie(user)
                get "/api/_/tickets/#{ticket.display_id}/status-pages/incidents", headers: headers
                expect(response).to have_http_status(:ok)
              end
            end
          end
        end
      end
    end

    context 'valid scenarios' do
      let(:status_page_config) { save_status_page_config.config }

      before do
        Workspace.primary_workspace.make_current if Workspace.primary_workspace
        save_status_page_config
      end

      it 'sets the ticket workspace as current workspace' do
        # Verify that the controller calls make_current on the ticket's workspace
        expect_any_instance_of(Workspace).to receive(:make_current).and_call_original
        get "/api/_/tickets/#{ticket.display_id}/status-pages/incidents", headers: headers
        expect(response).to have_http_status(:ok)
      end

      it 'returns the response from proxy service' do
        get "/api/_/tickets/#{ticket.display_id}/status-pages/incidents", headers: headers
        expect(response).to have_http_status(:ok)
        expect(JSON.parse(response.body)).to eq({ 'incidents' => [] })
      end
    end
  end
end
