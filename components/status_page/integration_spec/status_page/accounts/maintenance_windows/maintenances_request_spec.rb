# frozen_string_literal: true

require Rails.root.join('components/change/spec/helpers/change/change_window_test_helper.rb')
require_relative '../../../../spec/helpers/status_page/configs_helper'
require_relative '../../../../spec/helpers/status_page/maintenances_helper'

RSpec.describe 'StatusPage::Accounts::MaintenanceWindows::Maintenances', type: :request do

  include RolesHelper
  include Change::ChangeWindowsTestHelper
  include StatusPage::ConfigsHelper
  include StatusPage::MaintenancesHelper
  include UsersHelper

  before_all do
    make_account_current do
      @account = Account.current
    end
  end

  let(:admin_user) { User.find_by(email: 'sample@freshservice.com') }
  let(:headers) { {} }
  let(:maintenance_window) { create_change_window(workspace_id: Workspace.primary_workspace_display_id) }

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

  describe 'GET /maintenance-windows/:maintenance_window_id/status-pages/maintenances' do
    context 'invalid scenarios' do
      context 'when maintenance_window_id is invalid' do
        it 'returns 404' do
          get "/api/_/maintenance-windows/#{Faker::Number.number(digits: 8)}/status-pages/maintenances", headers: headers
          expect(response).to have_http_status(:not_found)
        end
      end

      context 'when status page feature is not enabled' do
        it 'returns 403' do
          disable_feature(:status_page)
          get "/api/_/maintenance-windows/#{maintenance_window.id}/status-pages/maintenances", headers: headers
          expect(response).to have_http_status(:forbidden)
        end
      end

      context 'when status_page_config is absent for current workspace' do
        it 'returns 404' do
          get "/api/_/maintenance-windows/#{maintenance_window.id}/status-pages/maintenances", headers: headers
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
          get "/api/_/maintenance-windows/#{maintenance_window.id}/status-pages/maintenances", headers: headers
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
            user = add_test_esm_agent(Account.current, ws_info)
            headers['HTTP_COOKIE'] = generate_cookie(user)
            get "/api/_/maintenance-windows/#{maintenance_window.id}/status-pages/maintenances", headers: headers
            expect(response).to have_http_status(:forbidden)
          end
        end
      end

      context 'valid scenarios' do
        context 'when user has manage_change_lifecycle privilege' do
          it 'returns 200' do
            test_role = create_role(privilege_list: %w[manage_change_lifecycle], role_type: 1)
            ws_info = {
              workspace_info: [
                { workspace_id: maintenance_window.workspace.display_id, observer_of: [], member_of: [],
                  roles: [{ role_id: test_role.id, role_type: 1 }] }
              ],
              role: test_role.id
            }
            user = add_test_esm_agent(Account.current, ws_info)
            headers['HTTP_COOKIE'] = generate_cookie(user)
            get "/api/_/maintenance-windows/#{maintenance_window.id}/status-pages/maintenances", headers: headers
            expect(response).to have_http_status(:ok)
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

      it 'sets the maintenance window workspace as current workspace' do
        # Verify that the controller calls make_current on the maintenance window's workspace
        expect_any_instance_of(Workspace).to receive(:make_current).and_call_original
        get "/api/_/maintenance-windows/#{maintenance_window.id}/status-pages/maintenances", headers: headers
        expect(response).to have_http_status(:ok)
      end

      it 'returns the response from proxy service' do
        get "/api/_/maintenance-windows/#{maintenance_window.id}/status-pages/maintenances", headers: headers
        expect(response).to have_http_status(:ok)
        expect(JSON.parse(response.body)).to eq({ 'maintenances' => [] })
      end
    end
  end
end
