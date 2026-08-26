# frozen_string_literal: true

require_relative '../../../../spec_helper'
require Rails.root.join('components/change/spec/helpers/change/change_window_test_helper.rb')
require_relative '../../../../helpers/status_page/maintenances_helper'

RSpec.describe StatusPage::Accounts::MaintenanceWindows::MaintenancesController, type: :controller, v2_controller: true do
  routes { StatusPage::Engine.routes }

  include UsersHelper
  include GroupHelper
  include RolesHelper
  include WorkspaceHelper
  include WorkspacesHelper
  include ControllerTestHelper
  include Change::ChangeWindowsTestHelper
  include StatusPage::ConfigsHelper
  include StatusPage::MaintenancesHelper

  before do
    setup
    stub_private_api
  end

  let(:maintenance_window) { create_change_window(workspace_id: Workspace.primary_workspace_display_id) }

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

      context 'when maintenance_window_id is invalid', testId: 'TC-61788048' do
        it 'returns 404' do
          get :index, params: controller_params(maintenance_window_id: Faker::Number.number(digits: 8))[:params]
          expect(response).to have_http_status(:not_found)
        end
      end

      context 'when status page feature is not enabled' do
        it 'returns 403' do
          @account.features.status_page.destroy!
          get :index, params: controller_params(maintenance_window_id: maintenance_window.id)[:params]
          expect(response).to have_http_status(:forbidden)
        end
      end

      context 'when status_page_config is absent for current workspace' do
        it 'returns 404' do
          get :index, params: controller_params(maintenance_window_id: maintenance_window.id)[:params]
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
          get :index, params: controller_params(maintenance_window_id: maintenance_window.id)[:params]
          expect(response).to have_http_status(:not_found)
        end
      end
    end

    context 'privilege scenarios' do
      let(:status_page_config) { save_status_page_config.config }

      before do
        save_status_page_config
        allow_any_instance_of(StatusPage::ProxyService).to receive(:perform).and_return(
          double(body: { maintenances: [] }.to_json, code: 200)
        )
      end

      context 'invalid scenarios' do
        context 'when user does not have manage_change_lifecycle privilege' do
          it 'returns 403' do
            test_role = create_role(privilege_list: %w[manage_status_page_configuration], role_type: 1)
            ws_info = {
              workspace_info: [
                { workspace_id: maintenance_window.workspace.display_id, observer_of: [], member_of: [],
                  roles: [{ role_id: test_role.id, role_type: 1 }] }
              ],
              role: test_role.id
            }
            user = add_test_esm_agent(@account, ws_info)
            login_as(user)

            get :index, params: controller_params(maintenance_window_id: maintenance_window.id)[:params]
            expect(response).to have_http_status(:forbidden)
          end
        end

        context 'when agent has manage_change_lifecycle privilege but not in the workspace of the maintenance window' do
          let(:new_it_ws) do
            @account.workspaces.create!(
              name: 'Secondary IT Workspace',
              state: Workspace::WORKSPACE_STATE[:active],
              template_type: Workspace::TEMPLATE_TYPE[:it],
              primary: false,
              display_id: @account.workspaces.maximum(:display_id).to_i + 1
            )
          end

          before { maintenance_window }

          it 'returns 403' do
            test_role = create_role(privilege_list: %w[manage_change_lifecycle], role_type: 1)
            ws_info = {
              workspace_info: [
                { workspace_id: new_it_ws.display_id, observer_of: [], member_of: [],
                  roles: [{ role_id: test_role.id, role_type: 1 }] }
              ],
              role: test_role.id
            }
            user = add_test_esm_agent(@account, ws_info)
            login_as(user)

            get :index, params: controller_params(maintenance_window_id: maintenance_window.id)[:params]
            expect(response).to have_http_status(:forbidden)
          end
        end
      end

      context 'valid scenarios' do
        context 'when user has manage_change_lifecycle privilege', testId: 'TC-61788037' do
          it 'returns 200' do
            test_role = create_role(privilege_list: %w[manage_change_lifecycle], role_type: 1)
            ws_info = {
              workspace_info: [
                { workspace_id: maintenance_window.workspace.display_id, observer_of: [], member_of: [],
                  roles: [{ role_id: test_role.id, role_type: 1 }] }
              ],
              role: test_role.id
            }
            user = add_test_esm_agent(@account, ws_info)
            login_as(user)

            get :index, params: controller_params(maintenance_window_id: maintenance_window.id)[:params]
            expect(response).to have_http_status(:ok)
          end
        end

        context 'when user has view_change_windows privilege' do
          it 'returns 200' do
            test_role = create_role(privilege_list: %w[manage_change_lifecycle], role_type: 1)
            ws_info = {
              workspace_info: [
                { workspace_id: maintenance_window.workspace.display_id, observer_of: [], member_of: [],
                  roles: [{ role_id: test_role.id, role_type: 1 }] }
              ],
              role: test_role.id
            }
            user = add_test_esm_agent(@account, ws_info)
            login_as(user)

            get :index, params: controller_params(maintenance_window_id: maintenance_window.id)[:params]
            expect(response).to have_http_status(:ok)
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
          double(body: { maintenances: [] }.to_json, code: 200)
        )
      end

      it 'sets the maintenance window workspace as current workspace' do
        expect_any_instance_of(Workspace).to receive(:make_current).and_call_original
        get :index, params: controller_params(maintenance_window_id: maintenance_window.id)[:params]
        expect(response).to have_http_status(:ok)
      end

      it 'calls proxy service with correct params' do
        expect_any_instance_of(StatusPage::ProxyService).to receive(:initialize).with(
          nil,
          "#{StatusPage::Constants::ENDPOINTS[:account_maintenances][:collection]}?external_display_id=#{maintenance_window.id}",
          :GET,
          { sp_account_id: status_page_config[:account_id], run_as_user: @agent.id }
        )
        get :index, params: controller_params(maintenance_window_id: maintenance_window.id)[:params]
        expect(response).to have_http_status(:ok)
      end

      it 'returns the response from proxy service', testId: 'TC-61788041' do
        get :index, params: controller_params(maintenance_window_id: maintenance_window.id)[:params]
        expect(response).to have_http_status(:ok)
        expect(JSON.parse(response.body)).to eq({ 'maintenances' => [] })
      end

      it 'handles proxy service returning non-200 status', testId: 'TC-61788042' do
        allow_any_instance_of(StatusPage::ProxyService).to receive(:perform).and_return(
          double(body: { error: 'Service unavailable' }.to_json, code: 503)
        )
        get :index, params: controller_params(maintenance_window_id: maintenance_window.id)[:params]
        expect(response).to have_http_status(503)
        expect(JSON.parse(response.body)).to eq({ 'error' => 'Service unavailable' })
      end
    end
  end
end
