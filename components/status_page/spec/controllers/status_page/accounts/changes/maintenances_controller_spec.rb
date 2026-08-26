# frozen_string_literal: true

require_relative '../../../../spec_helper'
require Rails.root.join('components/change/spec/helpers/change/change_window_test_helper.rb')
require_relative '../../../../helpers/status_page/maintenances_helper'

RSpec.describe StatusPage::Accounts::Changes::MaintenancesController, type: :controller, v2_controller: true do
  routes { StatusPage::Engine.routes }

  include UsersHelper
  include GroupHelper
  include RolesHelper
  include WorkspaceHelper
  include WorkspacesHelper
  include ControllerTestHelper
  include Itil::ChangeHelper
  include Change::ChangeWindowsTestHelper
  include StatusPage::ConfigsHelper
  include StatusPage::MaintenancesHelper

  before do
    setup
    stub_private_api
  end

  let(:change) { create_change }
  let(:maintenance_window) { create_change_window }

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

      context 'when change_id is invalid', testId: 'TC-61788052' do
        it 'returns 404' do
          get :index, params: controller_params(change_id: Faker::Number.number(digits: 8))[:params]
          expect(response).to have_http_status(:not_found)
        end
      end

      context 'when status page feature is not enabled' do
        it 'returns 403' do
          @account.features.status_page.destroy!
          get :index, params: controller_params(change_id: change.display_id)[:params]
          expect(response).to have_http_status(:forbidden)
        end
      end

      context 'when status_page_config is absent for current workspace' do
        it 'returns 404' do
          get :index, params: controller_params(change_id: change.display_id)[:params]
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
          get :index, params: controller_params(change_id: change.display_id)[:params]
          expect(response).to have_http_status(:not_found)
        end
      end

      context 'when change does not have a maintenance window' do
        before do
          save_status_page_config
        end

        it 'returns 404' do
          get :index, params: controller_params(change_id: change.display_id)[:params]
          expect(response).to have_http_status(:not_found)
        end
      end

      context 'when change is deleted', testId: 'TC-61788059' do
        before do
          save_status_page_config
          change.update(deleted: true)
        end

        it 'returns 404' do
          get :index, params: controller_params(change_id: change.display_id)[:params]
          expect(response).to have_http_status(:not_found)
        end
      end
    end

    context 'privilege scenarios' do
      let(:status_page_config) { save_status_page_config.config }

      before do
        save_status_page_config
        change.update(change_window: maintenance_window)
        allow_any_instance_of(StatusPage::ProxyService).to receive(:perform).and_return(
          double(body: { maintenances: [] }.to_json, code: 200)
        )
      end

      context 'invalid scenarios' do
        context 'when user does not have view_changes privilege', testId: 'TC-61788053' do
          it 'returns 403' do
            test_role = create_role(privilege_list: %w[manage_tickets])
            ws_info = {
              workspace_info: [
                { workspace_id: change.workspace.display_id, observer_of: [], member_of: [],
                  roles: [{ role_id: test_role.id, role_type: 2 }] }
              ]
            }
            user = add_test_esm_agent(@account, ws_info)
            login_as(user)

            get :index, params: controller_params(change_id: change.display_id)[:params]
            expect(response).to have_http_status(:forbidden)
          end
        end

        context 'when agent has view_changes privilege but not in the workspace of the change' do
          let(:new_it_ws) do
            @account.workspaces.create!(
              name: 'Secondary IT Workspace',
              state: Workspace::WORKSPACE_STATE[:active],
              template_type: Workspace::TEMPLATE_TYPE[:it],
              primary: false,
              display_id: @account.workspaces.maximum(:display_id).to_i + 1
            )
          end

          before { change }

          it 'returns 403' do
            test_role = create_role(privilege_list: %w[view_changes])
            ws_info = {
              workspace_info: [
                { workspace_id: new_it_ws.display_id, observer_of: [], member_of: [],
                  roles: [{ role_id: test_role.id, role_type: 2 }] }
              ]
            }
            user = add_test_esm_agent(@account, ws_info)
            login_as(user)

            get :index, params: controller_params(change_id: change.display_id)[:params]
            expect(response).to have_http_status(:forbidden)
          end
        end

        context 'when change is assigned to a group' do
          context 'when agent has view_changes privilege with group scope' do
            context 'when agent is not part of the group' do
              let(:group1) { create_group(@account, workspace_id: Workspace.primary_workspace) }
              let!(:change_with_group) { create_change({}, group1) }

              before do
                change_with_group.update(change_window: maintenance_window)
              end

              it 'returns 403' do
                test_role = create_role(privilege_list: %w[view_changes])
                group2 = create_group(@account, workspace_id: change_with_group.workspace.display_id)
                ws_info = {
                  workspace_info: [
                    { workspace_id: change_with_group.workspace.display_id, observer_of: [], member_of: [group2.id],
                      roles: [{ role_id: test_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['member_groups'], role_type: 2 }] }
                  ]
                }
                user = add_test_esm_agent(@account, ws_info)
                login_as(user)

                get :index, params: controller_params(change_id: change_with_group.display_id)[:params]
                expect(response).to have_http_status(:forbidden)
              end
            end
          end
        end

        context 'when change is assigned to an agent' do
          context 'when agent has view_changes privilege with assigned scope' do
            context 'when change is not assigned to the logged in agent' do
              let(:agent) { add_test_esm_agent(@account) }
              let!(:change_with_agent) { create_change({ agent_id: agent.id }) }

              before do
                change_with_agent.update(change_window: maintenance_window)
              end

              it 'returns 403' do
                test_role = create_role(privilege_list: %w[view_changes])
                ws_info = {
                  workspace_info: [
                    { workspace_id: change_with_agent.workspace.display_id, observer_of: [], member_of: [],
                      roles: [{ role_id: test_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['assigned_items'], role_type: 2 }] }
                  ]
                }
                user = add_test_esm_agent(@account, ws_info)
                login_as(user)

                get :index, params: controller_params(change_id: change_with_agent.display_id)[:params]
                expect(response).to have_http_status(:forbidden)
              end
            end
          end
        end
      end

      context 'valid scenarios' do
        context 'when user has view_changes privilege', testId: 'TC-61788049' do
          it 'returns 200' do
            test_role = create_role(privilege_list: %w[view_changes])
            ws_info = {
              workspace_info: [
                { workspace_id: change.workspace.display_id, observer_of: [], member_of: [],
                  roles: [{ role_id: test_role.id, role_type: 2 }] }
              ]
            }
            user = add_test_esm_agent(@account, ws_info)
            login_as(user)

            get :index, params: controller_params(change_id: change.display_id)[:params]
            expect(response).to have_http_status(:ok)
          end
        end

        context 'when change is assigned to a group' do
          context 'when user has view_changes privilege with group scope' do
            context 'when agent is part of the group', testId: 'TC-61788054' do
              let(:group) { create_group(@account) }
              let!(:change_with_group) { create_change({}, group) }

              before do
                change_with_group.update(change_window: maintenance_window)
              end

              it 'returns 200' do
                test_role = create_role(privilege_list: %w[view_changes])
                ws_info = {
                  workspace_info: [
                    { workspace_id: change_with_group.workspace.display_id, observer_of: [], member_of: [group.id],
                      roles: [{ role_id: test_role.id, role_type: 2, scope: User::SCOPE_MAPPING_BY_TOKEN['member_groups'] }] }
                  ]
                }
                user = add_test_esm_agent(@account, ws_info)
                login_as(user)

                get :index, params: controller_params(change_id: change_with_group.display_id)[:params]
                expect(response).to have_http_status(:ok)
              end
            end
          end
        end

        context 'when change is assigned to an agent' do
          context 'when user has view_changes privilege with assigned scope' do
            context 'when change is assigned to the logged in agent', testId: 'TC-61788058' do
              it 'returns 200' do
                test_role = create_role(privilege_list: %w[view_changes])
                ws_info = {
                  workspace_info: [
                    { workspace_id: change.workspace.display_id, observer_of: [], member_of: [],
                      roles: [{ role_id: test_role.id, role_type: 2, scope: User::SCOPE_MAPPING_BY_TOKEN['assigned_items'] }] }
                  ]
                }
                user = add_test_esm_agent(@account, ws_info)
                change.update(change_window: maintenance_window, responder_id: user.id)
                login_as(user)

                get :index, params: controller_params(change_id: change.display_id)[:params]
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
        change.update(change_window: maintenance_window)
        allow_any_instance_of(StatusPage::ProxyService).to receive(:perform).and_return(
          double(body: { maintenances: [] }.to_json, code: 200)
        )
      end

      it 'sets the change workspace as current workspace' do
        expect_any_instance_of(Workspace).to receive(:make_current).and_call_original
        get :index, params: controller_params(change_id: change.display_id)[:params]
        expect(response).to have_http_status(:ok)
      end

      it 'calls proxy service with correct params' do
        expect_any_instance_of(StatusPage::ProxyService).to receive(:initialize).with(
          nil,
          "#{StatusPage::Constants::ENDPOINTS[:account_maintenances][:collection]}?external_display_id=#{maintenance_window.id}",
          :GET,
          { sp_account_id: status_page_config[:account_id], run_as_user: @agent.id }
        )
        get :index, params: controller_params(change_id: change.display_id)[:params]
        expect(response).to have_http_status(:ok)
      end

      it 'returns the response from proxy service' do
        get :index, params: controller_params(change_id: change.display_id)[:params]
        expect(response).to have_http_status(:ok)
        expect(JSON.parse(response.body)).to eq({ 'maintenances' => [] })
      end

      it 'handles proxy service returning non-200 status' do
        allow_any_instance_of(StatusPage::ProxyService).to receive(:perform).and_return(
          double(body: { error: 'Service unavailable' }.to_json, code: 503)
        )
        get :index, params: controller_params(change_id: change.display_id)[:params]
        expect(response).to have_http_status(503)
        expect(JSON.parse(response.body)).to eq({ 'error' => 'Service unavailable' })
      end
    end
  end
end
