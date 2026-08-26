# frozen_string_literal: true

require_relative '../../../../spec_helper'
require_relative '../../../../helpers/status_page/configs_helper'
require_relative '../../../../helpers/status_page/incidents_helper'

RSpec.describe StatusPage::Accounts::Tickets::IncidentsController, type: :controller, v2_controller: true do
  routes { StatusPage::Engine.routes }

  include UsersHelper
  include GroupHelper
  include RolesHelper
  include WorkspaceHelper
  include WorkspacesHelper
  include ControllerTestHelper
  include TicketHelper
  include StatusPage::ConfigsHelper
  include StatusPage::IncidentsHelper

  before do
    setup
    stub_private_api
  end

  let(:ticket) { create_ticket }

  before do
    @account.features.status_page.create
    @account.features.service_awareness.create
    @account.reload
  end

  after do
    @account.features.status_page.destroy!
    @account.features.service_awareness.destroy!
  end

  describe 'GET #index' do
    context 'invalid scenarios' do
      before do
        login_as(@agent)
      end

      context 'when ticket_id is invalid', testId: 'TC-61788028' do
        it 'returns 404' do
          get :index, params: controller_params(ticket_id: Faker::Number.number(digits: 8))[:params]
          expect(response).to have_http_status(:not_found)
        end
      end

      context 'when status page feature is not enabled' do
        it 'returns 403' do
          @account.features.status_page.destroy!
          get :index, params: controller_params(ticket_id: ticket.display_id)[:params]
          expect(response).to have_http_status(:forbidden)
        end
      end

      context 'when status_page_config is absent for current workspace' do
        it 'returns 404' do
          get :index, params: controller_params(ticket_id: ticket.display_id)[:params]
          expect(response).to have_http_status(:not_found)
        end
      end

      context 'when status_page account_id is not present in config' do
        before do
          config = save_status_page_config
          allow(StatusPage).to receive(:account_config).and_return(
            double(config: { status_pages: config.config[:status_pages] })
          )
        end

        it 'returns 404' do
          get :index, params: controller_params(ticket_id: ticket.display_id)[:params]
          expect(response).to have_http_status(:not_found)
        end
      end

      context 'when ticket is deleted', testId: 'TC-61788036' do
        let(:deleted_ticket) { create_ticket(status: 2, deleted: true) }
        before do
          save_status_page_config
        end
        it 'returns 404' do
          get :index, params: controller_params(ticket_id: deleted_ticket.display_id)[:params]
          expect(response).to have_http_status(:not_found)
        end
      end

      context 'when ticket is not of incident or major incident type' do
        let(:service_request_ticket) { create_ticket(ticket_type: TicketConstants::SERVICE_REQUEST) }

        before do
          save_status_page_config
        end

        it 'returns 400 with invalid ticket type message' do
          get :index, params: controller_params(ticket_id: service_request_ticket.display_id)[:params]
          expect(response).to have_http_status(:bad_request)
          expect(parsed_response).to eq({
            'code' => I18n.t('application_errors.bad_request'),
            'message' => I18n.t('ticket.status_page.invalid_ticket_type')
          })
        end
      end
    end

    context 'privilege scenarios' do
      let(:status_page_config) { save_status_page_config.config }

      before do
        save_status_page_config
        allow_any_instance_of(StatusPage::ProxyService).to receive(:perform).and_return(
          double(body: { incidents: [] }.to_json, code: 200)
        )
      end

      context 'invalid scenarios' do
        context 'when user does not have manage_tickets privilege', testId: 'TC-61788029' do
          it 'returns 403' do
            test_role = create_role(privilege_list: %w[view_ci])
            ws_info = {
              workspace_info: [
                { workspace_id: ticket.workspace.display_id, observer_of: [], member_of: [],
                  roles: [{ role_id: test_role.id, role_type: 2 }] }
              ]
            }
            user = add_test_esm_agent(@account, ws_info)
            login_as(user)

            get :index, params: controller_params(ticket_id: ticket.display_id)[:params]
            expect(response).to have_http_status(:forbidden)
          end
        end

        context 'when agent has manage_tickets privilege but not in the workspace of the ticket' do
          let(:new_it_ws) do
            @account.workspaces.create!(
              name: 'Secondary IT Workspace',
              state: Workspace::WORKSPACE_STATE[:active],
              template_type: Workspace::TEMPLATE_TYPE[:it],
              primary: false,
              display_id: @account.workspaces.maximum(:display_id).to_i + 1
            )
          end

          # Creating ticket before creating new workspace as new workspace creation makes it as current and will be used as ticket workspace.
          before { ticket }

          it 'returns 403' do
            test_role = create_role(privilege_list: %w[manage_tickets])
            ws_info = {
              workspace_info: [
                { workspace_id: new_it_ws.display_id, observer_of: [], member_of: [],
                  roles: [{ role_id: test_role.id, role_type: 2 }] }
              ]
            }
            user = add_test_esm_agent(@account, ws_info)
            login_as(user)

            get :index, params: controller_params(ticket_id: ticket.display_id)[:params]
            expect(response).to have_http_status(:forbidden)
          end
        end

        context 'when ticket is assigned to a group' do
          context 'when agent has manage_tickets privilege with group scope' do
            context 'when agent is not part of the group' do
              let(:group1) { create_group(@account, workspace_id: Workspace.primary_workspace) }
              let!(:ticket_with_group) { create_ticket({}, group1) }

              it 'returns 403' do
                test_role = create_role(privilege_list: %w[manage_tickets])
                group2 = create_group(@account, workspace_id: ticket_with_group.workspace.display_id)
                ws_info = {
                  workspace_info: [
                    { workspace_id: ticket_with_group.workspace.display_id, observer_of: [], member_of: [group2.id],
                      roles: [{ role_id: test_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['member_groups'], role_type: 2 }] }
                  ]
                }
                user = add_test_esm_agent(@account, ws_info)
                login_as(user)

                get :index, params: controller_params(ticket_id: ticket_with_group.display_id)[:params]
                expect(response).to have_http_status(:forbidden)
              end
            end
          end
        end

        context 'when ticket is assigned to an agent' do
          context 'when agent has manage_tickets privilege with assigned scope' do
            context 'when ticket is not assigned to the logged in agent' do
              let(:agent) { add_test_esm_agent(@account) }
              let!(:ticket_with_agent) { create_ticket({ responder_id: agent.id }) }

              it 'returns 403' do
                test_role = create_role(privilege_list: %w[manage_tickets])
                ws_info = {
                  workspace_info: [
                    { workspace_id: ticket_with_agent.workspace.display_id, observer_of: [], member_of: [],
                      roles: [{ role_id: test_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['assigned_items'], role_type: 2 }] }
                  ]
                }
                user = add_test_esm_agent(@account, ws_info)
                login_as(user)

                get :index, params: controller_params(ticket_id: ticket_with_agent.display_id)[:params]
                expect(response).to have_http_status(:forbidden)
              end
            end
          end
        end
      end

      context 'valid scenarios' do
        context 'when user has manage_tickets privilege', testId: 'TC-61788025' do
          it 'returns 200' do
            test_role = create_role(privilege_list: %w[manage_tickets])
            ws_info = {
              workspace_info: [
                { workspace_id: ticket.workspace.display_id, observer_of: [], member_of: [],
                  roles: [{ role_id: test_role.id, role_type: 2 }] }
              ]
            }
            user = add_test_esm_agent(@account, ws_info)
            login_as(user)

            get :index, params: controller_params(ticket_id: ticket.display_id)[:params]
            expect(response).to have_http_status(:ok)
          end
        end

        context 'when user has upsert_ticket_status_page_incidents privilege' do
          it 'returns 200' do
            test_role = create_role(privilege_list: %w[manage_tickets upsert_ticket_status_page_incidents])
            ws_info = {
              workspace_info: [
                { workspace_id: ticket.workspace.display_id, observer_of: [], member_of: [],
                  roles: [{ role_id: test_role.id, role_type: 2 }] }
              ]
            }
            user = add_test_esm_agent(@account, ws_info)
            login_as(user)

            get :index, params: controller_params(ticket_id: ticket.display_id)[:params]
            expect(response).to have_http_status(:ok)
          end
        end

        context 'when ticket is assigned to a group' do
          context 'when user has manage_tickets privilege with group scope' do
            context 'when agent is part of the group', testId: 'TC-61788030' do
              let(:group) { create_group(@account) }
              let!(:ticket_with_group) { create_ticket({}, group) }

              it 'returns 200' do
                test_role = create_role(privilege_list: %w[manage_tickets])
                ws_info = {
                  workspace_info: [
                    { workspace_id: ticket_with_group.workspace.display_id, observer_of: [], member_of: [group.id],
                      roles: [{ role_id: test_role.id, role_type: 2, scope: User::SCOPE_MAPPING_BY_TOKEN['member_groups'] }] }
                  ]
                }
                user = add_test_esm_agent(@account, ws_info)
                login_as(user)

                get :index, params: controller_params(ticket_id: ticket_with_group.display_id)[:params]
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
                user = add_test_esm_agent(@account, ws_info)
                assigned_ticket = create_ticket({ responder_id: user.id })
                login_as(user)

                get :index, params: controller_params(ticket_id: assigned_ticket.display_id)[:params]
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
        login_as(@agent)
        save_status_page_config
        allow_any_instance_of(StatusPage::ProxyService).to receive(:perform).and_return(
          double(body: { incidents: [] }.to_json, code: 200)
        )
      end

      it 'sets the ticket workspace as current workspace' do
        expect_any_instance_of(Workspace).to receive(:make_current).and_call_original
        get :index, params: controller_params(ticket_id: ticket.display_id)[:params]
        expect(response).to have_http_status(:ok)
      end

      it 'calls proxy service with correct params' do
        expect_any_instance_of(StatusPage::ProxyService).to receive(:initialize).with(
          nil,
          "#{StatusPage::Constants::ENDPOINTS[:account_incidents][:collection]}?external_display_id=#{ticket.display_id}",
          :GET,
          { sp_account_id: status_page_config[:account_id], run_as_user: @agent.id }
        )
        get :index, params: controller_params(ticket_id: ticket.display_id)[:params]
        expect(response).to have_http_status(:ok)
      end

      it 'returns the response from proxy service' do
        get :index, params: controller_params(ticket_id: ticket.display_id)[:params]
        expect(response).to have_http_status(:ok)
        expect(JSON.parse(response.body)).to eq({ 'incidents' => [] })
      end

      it 'handles proxy service returning non-200 status' do
        allow_any_instance_of(StatusPage::ProxyService).to receive(:perform).and_return(
          double(body: { error: 'Service unavailable' }.to_json, code: 503)
        )
        get :index, params: controller_params(ticket_id: ticket.display_id)[:params]
        expect(response).to have_http_status(503)
        expect(JSON.parse(response.body)).to eq({ 'error' => 'Service unavailable' })
      end

      context 'when ticket is an incident type' do
        let(:incident_ticket) { create_ticket(ticket_type: TicketConstants::INCIDENT) }

        before do
          save_status_page_config
          allow_any_instance_of(StatusPage::ProxyService).to receive(:perform).and_return(
            double(body: { incidents: [] }.to_json, code: 200)
          )
        end

        it 'returns 200 and allows the request' do
          get :index, params: controller_params(ticket_id: incident_ticket.display_id)[:params]
          expect(response).to have_http_status(:ok)
        end
      end

      context 'when ticket is a major incident type' do
        let(:major_incident_ticket) { create_ticket(ticket_type: TicketConstants::MAJOR_INCIDENT) }

        before do
          save_status_page_config
          allow_any_instance_of(StatusPage::ProxyService).to receive(:perform).and_return(
            double(body: { incidents: [] }.to_json, code: 200)
          )
          @account.features.major_incident.create if @account.features.major_incident.blank?
          Current::MajorIncident.mim_event!
        end

        it 'returns 200 and allows the request' do
          get :index, params: controller_params(ticket_id: major_incident_ticket.display_id)[:params]
          expect(response).to have_http_status(:ok)
        end
      end
    end
  end
end
