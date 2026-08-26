# frozen_string_literal: true

require_relative '../../../../spec_helper'
require Rails.root.join('components/change/spec/helpers/change/change_window_test_helper.rb')
require_relative '../../../../helpers/status_page/maintenances_helper'
require_relative '../../../../helpers/status_page/templates_helper'

RSpec.describe StatusPage::Templates::MaintenanceWindow::MaintenanceTemplatesController, type: :controller, v2_controller: true do
  routes { StatusPage::Engine.routes }

  include UsersHelper
  include GroupHelper
  include RolesHelper
  include WorkspaceHelper
  include WorkspacesHelper
  include ControllerTestHelper
  include Change::ChangeWindowsTestHelper
  include StatusPage::ConfigsHelper
  include Itil::ChangeHelper
  include StatusPage::MaintenancesHelper
  include StatusPage::TemplatesHelper

  before do
    setup
    stub_private_api
  end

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

  let(:maintenance_window) { create_change_window(workspace_id: Workspace.primary_workspace_display_id) }
  let(:status_page_config) { save_status_page_config.config }
  let(:template_id) { Faker::Number.number(digits: 8) }

  describe '#preview' do
    context 'invalid scenarios' do
      context 'when status page config is not found' do
        it 'returns 404' do
          get :preview, construct_params({ maintenance_window_id: maintenance_window.id, status_page_id: Faker::Number.number(digits: 1), id: template_id })
          expect(response).to have_http_status(:not_found)
        end
      end

      context 'when status page feature is not enabled' do
        before { @account.features.status_page.destroy }

        it 'returns 403' do
          get :preview, construct_params({ maintenance_window_id: maintenance_window.id, status_page_id: status_page_config[:status_pages].first[:id], id: template_id })
          expect(response).to have_http_status(:forbidden)
        end
      end

      context 'when status_page_id is not present in status_page_config' do
        before { save_status_page_config }

        it 'responds with not found' do
          get :preview, construct_params({ maintenance_window_id: maintenance_window.id, status_page_id: Faker::Number.number(digits: 1), id: template_id })
          expect(response).to have_http_status(:not_found)
        end
      end

      context 'when maintenance window is not found' do
        it 'returns 404' do
          get :preview, construct_params({ maintenance_window_id: Faker::Number.number(digits: 1), status_page_id: status_page_config[:status_pages].first[:id], id: template_id })
          expect(response).to have_http_status(:not_found)
        end
      end
    end

    context 'valid scenarios' do
      let(:template_response) { maintenance_template_response }

      before do
        allow_any_instance_of(StatusPage::ProxyService).to receive(:perform).and_return(double(code: 201, body: template_response.to_json))
      end

      shared_context 'valid preview cases' do
        it 'calls ProxyService with correct params' do
          expect_any_instance_of(StatusPage::ProxyService).to receive(:initialize).with(anything, StatusPage::Constants::ENDPOINTS[:maintenance_templates][:member] % { id: template_id }, :POST, { host: status_page_config[:status_pages].first[:domain], run_as_user: @agent.id })
          get :preview, construct_params({ maintenance_window_id: maintenance_window.id, status_page_id: status_page_config[:status_pages].first[:id], id: template_id })
          expect(response).to have_http_status(:created)
        end

        it 'sends empty payload' do
          expect(StatusPage::ProxyService).to receive(:new) do |payload, *_|
            expect(payload).to eq({})
          end.and_call_original

          get :preview, construct_params({ maintenance_window_id: maintenance_window.id, status_page_id: status_page_config[:status_pages].first[:id], id: template_id })
        end

        context 'when response code is not 201' do
          before do
            allow_any_instance_of(RestClient::Exception).to(receive(:http_code).and_return(500))
            allow_any_instance_of(StatusPage::ProxyService).to receive(:perform).and_raise(RestClient::Exception)
          end

          it 'should return the response' do
            get :preview, construct_params({ maintenance_window_id: maintenance_window.id, status_page_id: status_page_config[:status_pages].first[:id], id: template_id })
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
        context 'when user does not have upsert_status_page_maintenances privilege' do
          it 'should return 403' do
            test_role = create_role(privilege_list: %w[manage_status_page_configuration], role_type: 1)
            ws_info = {
              workspace_info: [
                { workspace_id: maintenance_window.workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 1 }] }
              ],
              role: test_role.id
            }
            user = add_test_esm_agent(@account, ws_info)
            login_as(user)
            get :preview, construct_params({ maintenance_window_id: maintenance_window.id, status_page_id: status_page_config[:status_pages].first[:id], id: template_id })
            expect(response).to have_http_status(:forbidden)
          end
        end
      end

      context 'valid scenarios' do
        let(:template_response) { maintenance_template_response }

        before { allow_any_instance_of(StatusPage::ProxyService).to receive(:perform).and_return(double(code: 201, body: template_response.to_json)) }

        context 'when user has manage_status_page_maintenances privilege' do
          it 'should return 201' do
            test_role = create_role(privilege_list: %w[manage_status_page_maintenances])
            ws_info = {
              workspace_info: [
                { workspace_id: maintenance_window.workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2 }] }
              ]
            }
            user = add_test_esm_agent(@account, ws_info)
            login_as(user)
            get :preview, construct_params({ maintenance_window_id: maintenance_window.id, status_page_id: status_page_config[:status_pages].first[:id], id: template_id })
            expect(response).to have_http_status(:created)
          end
        end
      end
    end
  end
end
