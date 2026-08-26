# frozen_string_literal: true

require_relative '../../../spec_helper'
require_relative '../../../helpers/status_page/templates_helper'

RSpec.describe StatusPage::Templates::IncidentTemplatesController, type: :controller, v2_controller: true do
  routes { StatusPage::Engine.routes }

  include UsersHelper
  include GroupHelper
  include RolesHelper
  include WorkspaceHelper
  include WorkspacesHelper
  include ControllerTestHelper
  include TicketHelper
  include StatusPage::ConfigsHelper
  include StatusPage::TemplatesHelper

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

  def setup_org_v2
    organisation = Organisation.create(name: Faker::Lorem.word, org_uid: Faker::Lorem.characters(number: 15), domain: org_domain)
    OrgAccount.create(account_id: @account.id, org_id: organisation.id)
  end

  def setup_user_in_freshid
    user = @account.users.last
    user.string_uc05 = freshid_user_id
    user.build_freshid_authorization(uid: freshid_user_id)
    user.save
  end

  describe '#preview'  do
    let(:status_page_config) { save_status_page_config.config }
    let(:template_id) { Faker::Number.number(digits: 8) }
    let(:template_response) { incident_template_response }

    context 'invalid scenarios' do
      context 'when ticket_id is invalid' do
        it 'should return 404' do
          get :preview, construct_params({ ticket_id: Faker::Number.number(digits: 8), status_page_id: status_page_config[:status_pages].first[:id], id: template_id })
          expect(response).to have_http_status(:not_found)
        end
      end

      context 'when status page feature is not enabled' do
        it 'should return 403' do
          @account.features.status_page.destroy!
          get :preview, construct_params({ ticket_id: ticket.display_id, status_page_id: Faker::Number.number(digits: 8), id: template_id })
          expect(response).to have_http_status(:forbidden)
        end
      end

      context 'when status_page_config is absent for current workspace' do
        it 'should return 404' do
          get :preview, construct_params({ ticket_id: ticket.display_id, status_page_id: Faker::Number.number(digits: 8), id: template_id })
          expect(response).to have_http_status(:not_found)
        end
      end

      context 'when status_page_id is not present in status_page_config' do
        before { save_status_page_config }

        it 'should return 404' do
          get :preview, construct_params({ ticket_id: ticket.display_id, status_page_id: Faker::Number.number(digits: 8), id: template_id })
          expect(response).to have_http_status(:not_found)
        end
      end

      context 'when ticket is not of incident type' do
        let(:service_request_ticket) { create_ticket(ticket_type: (TicketConstants::SERVICE_REQUEST)) }

        it 'returns bad request' do
          get :preview, construct_params({ ticket_id: service_request_ticket.display_id, status_page_id: status_page_config[:status_pages].first[:id], id: template_id })
          expect(response).to have_http_status(:bad_request)
          expect(parsed_response).to eq({ 'code' => 'Bad Request', 'message' => 'Cannot publish to status page from this ticket' })
        end
      end

      context 'when ticket is not active' do
        let(:inactive_ticket) { create_ticket(status: 4) }

        it 'returns bad request' do
          get :preview, construct_params({ ticket_id: inactive_ticket.display_id, status_page_id: status_page_config[:status_pages].first[:id], id: template_id })
          expect(response).to have_http_status(:bad_request)
          expect(parsed_response).to eq({ 'code' => 'Bad Request', 'message' => 'Cannot publish to status page from closed/resolved ticket' })
        end
      end

      context 'when ticket is deleted' do
        let(:deleted_ticket) { create_ticket(status: 2, deleted: true) }

        it 'returns bad request' do
          get :preview, construct_params({ ticket_id: deleted_ticket.display_id, status_page_id: status_page_config[:status_pages].first[:id], id: template_id })
          expect(response).to have_http_status(:bad_request)
          expect(parsed_response).to eq({ 'code' => 'Bad Request', 'message' => 'Cannot publish to status page from spam/deleted ticket' })
        end
      end

      context 'when ticket is spam' do
        let(:deleted_ticket) { create_ticket(status: 2, spam: true) }

        it 'returns bad request' do
          get :preview, construct_params({ ticket_id: deleted_ticket.display_id, status_page_id: status_page_config[:status_pages].first[:id], id: template_id })
          expect(response).to have_http_status(:bad_request)
          expect(parsed_response).to eq({ 'code' => 'Bad Request', 'message' => 'Cannot publish to status page from spam/deleted ticket' })
        end
      end

      context 'sends nil timezone in the payload when context is nil' do

        before { allow_any_instance_of(StatusPage::ProxyService).to receive(:perform).and_return(double(body: template_response.to_json, code: 201)) }

        it 'sends nil timezone in request payload' do
          allow(controller).to receive(:user_or_account_context).and_return(nil)

          expect(StatusPage::ProxyService).to receive(:new).once do |payload, *_|
            expect(payload['timezone']).to be_nil
          end.and_call_original

          get :preview, construct_params({ ticket_id: ticket.display_id, status_page_id: status_page_config[:status_pages].first[:id], id: template_id })
        end
      end
    end

    context 'valid scenarios' do
      before { allow_any_instance_of(StatusPage::ProxyService).to receive(:perform).and_return(double(body: template_response.to_json, code: 201)) }

      shared_context 'valid preview cases' do
        it 'calls proxy service with correct params' do
          expect_any_instance_of(StatusPage::ProxyService).to receive(:initialize).with(anything, StatusPage::Constants::ENDPOINTS[:incident_templates][:member] % { id: template_id }, :POST, { host: status_page_config[:status_pages].first[:domain], run_as_user: @agent.id })
          get :preview, construct_params({ ticket_id: ticket.display_id, status_page_id: status_page_config[:status_pages].first[:id], id: template_id })
          expect(response).to have_http_status(:created)
        end

        it 'sends ticket and timezone in the payload' do
          expect(StatusPage::ProxyService).to receive(:new).once do |payload, *_|
            expect(payload).to include('ticket')
            expect(payload).to include('timezone')
          end.and_call_original

          get :preview, construct_params({ ticket_id: ticket.display_id, status_page_id: status_page_config[:status_pages].first[:id], id: template_id })
        end

        context 'when response code is not 201' do
          before do
            allow_any_instance_of(RestClient::Exception).to(receive(:http_code).and_return(500))
            allow_any_instance_of(StatusPage::ProxyService).to receive(:perform).and_raise(RestClient::Exception)
          end

          it 'should return the response' do
            get :preview, construct_params({ ticket_id: ticket.display_id, status_page_id: status_page_config[:status_pages].first[:id], id: template_id })
            expect(response).to have_http_status(:internal_server_error)
          end
        end
      end

      context 'for private api' do
        include_context 'valid preview cases'
      end
    end

    describe 'privileges' do
      context 'invalid scenarios' do
        context 'when user does not have manage_status_page_incidents privilege' do
          it 'should return 403' do
            test_role = create_role(privilege_list: %w[manage_tickets])
            ws_info = {
              workspace_info: [
                { workspace_id: ticket.workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2 }] }
              ]
            }
            user = add_test_esm_agent(@account, ws_info)
            login_as(user)
            get :preview, construct_params({ ticket_id: ticket.display_id, status_page_id: status_page_config[:status_pages].first[:id], id: template_id })
            expect(response).to have_http_status(:forbidden)
          end
        end

        context 'when agent has manage_status_page_incidents privilege but not in the workspace of the ticket' do
          let(:new_it_ws) { create_workspaces({ template_type: Workspace::TEMPLATE_TYPE[:it] }) }

          # Creating ticket before creating new workspace as new workspace creation makes it as current and will be used as ticket workspace.
          before { ticket }
          it 'should return 403' do
            test_role = create_role(privilege_list: %w[manage_status_page_incidents])
            ws_info = {
              workspace_info: [
                { workspace_id: new_it_ws.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2 }] }
              ]
            }
            user = add_test_esm_agent(@account, ws_info)
            login_as(user)
            get :preview, construct_params({ ticket_id: ticket.display_id, status_page_id: status_page_config[:status_pages].first[:id], id: template_id })
            expect(response).to have_http_status(:forbidden)
          end
        end

        context 'when ticket is assigned to a group' do
          context 'when agent has manage_status_page_incidents with group scope' do
            context 'when agent is not part of the group' do
              let!(:ticket) { create_ticket({}, group1) }
              let(:group1) { create_group(@account, workspace_id: Workspace.primary_workspace) }

              it 'should return 403' do
                test_role = create_role(privilege_list: %w[manage_status_page_incidents])
                group = create_group(@account, workspace_id: ticket.workspace.display_id)
                ws_info = {
                  workspace_info: [
                    { workspace_id: ticket.workspace.display_id, observer_of: [], member_of: [group.id], roles: [{ role_id: test_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['member_groups'], role_type: 2 }] }
                  ]
                }
                user = add_test_esm_agent(@account, ws_info)
                login_as(user)
                get :preview, construct_params({ ticket_id: ticket.display_id, status_page_id: status_page_config[:status_pages].first[:id], id: template_id })
                expect(response).to have_http_status(:forbidden)
              end
            end
          end
        end

        context 'when ticket is assigned to an agent' do
          context 'when agent has manage_status_page_incidents with assigned scope' do
            context 'when ticket is not assigned to the logged in agent' do
              let(:agent) { add_test_esm_agent(@account) }
              let(:ticket) { create_ticket({ responder_id: agent.id }) }

              it 'should return 403' do
                test_role = create_role(privilege_list: %w[manage_status_page_incidents])
                ws_info = {
                  workspace_info: [
                    { workspace_id: ticket.workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['assigned_items'], role_type: 2 }] }
                  ]
                }
                user = add_test_esm_agent(@account, ws_info)
                login_as(user)
                get :preview, construct_params({ ticket_id: ticket.display_id, status_page_id: status_page_config[:status_pages].first[:id], id: template_id })
                expect(response).to have_http_status(:forbidden)
              end
            end
          end
        end
      end

      context 'valid scenarios' do
        before { allow_any_instance_of(StatusPage::ProxyService).to receive(:perform).and_return(double(body: incident_template_response.to_json, code: 201)) }

        context 'when user has manage_status_page_incidents privilege' do
          it 'should return 201' do
            test_role = create_role(privilege_list: %w[manage_tickets manage_status_page_incidents])
            ws_info = {
              workspace_info: [
                { workspace_id: ticket.workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2 }] }
              ]
            }
            user = add_test_esm_agent(@account, ws_info)
            login_as(user)
            get :preview, construct_params({ ticket_id: ticket.display_id, status_page_id: status_page_config[:status_pages].first[:id], id: template_id })
            expect(response).to have_http_status(:created)
          end
        end

        context 'when ticket is assigned to a group' do
          context 'when user has manage_status_page_incidents privilege with group scope' do
            context 'when agent is part of the group' do
              let!(:ticket) { create_ticket({}, group) }
              let(:group) { create_group(@account) }

              it 'should return 201' do
                test_role = create_role(privilege_list: %w[manage_tickets manage_status_page_incidents])
                ws_info = {
                  workspace_info: [
                    { workspace_id: ticket.workspace.display_id, observer_of: [], member_of: [group.id], roles: [{ role_id: test_role.id, role_type: 2, scope: User::SCOPE_MAPPING_BY_TOKEN['member_groups'] }] }
                  ]
                }
                user = add_test_esm_agent(@account, ws_info)
                login_as(user)
                get :preview, construct_params({ ticket_id: ticket.display_id, status_page_id: status_page_config[:status_pages].first[:id], id: template_id })
                expect(response).to have_http_status(:created)
              end
            end
          end
        end

        context 'when ticket is assigned to an agent' do
          context 'when user has manage_status_page_incidents privilege with assigned scope' do
            context 'when ticket is assigned to the logged in agent' do
              it 'should return 201' do
                test_role = create_role(privilege_list: %w[manage_tickets manage_status_page_incidents])
                ws_info = {
                  workspace_info: [
                    { workspace_id: ticket.workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2, scope: User::SCOPE_MAPPING_BY_TOKEN['assigned_items'] }] }
                  ]
                }
                user = add_test_esm_agent(@account, ws_info)
                ticket.update(responder_id: user.id)
                login_as(user)
                get :preview, construct_params({ ticket_id: ticket.display_id, status_page_id: status_page_config[:status_pages].first[:id], id: template_id })
                expect(response).to have_http_status(:created)
              end
            end
          end
        end
      end
    end
  end
end
