# frozen_string_literal: true

require_relative '../../../../spec_helper'
require Rails.root.join('components/change/spec/helpers/change/change_window_test_helper.rb')
require_relative '../../../../helpers/status_page/maintenances_helper'
require_relative '../../../../helpers/status_page/templates_helper'
require_relative '../../../../helpers/status_page/templates_helper'

RSpec.describe StatusPage::Templates::Change::MaintenanceTemplatesController, type: :controller, v2_controller: true do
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

  let(:change) { create_change }
  let(:maintenance_window) { create_change_window }
  let(:status_page_config) { save_status_page_config.config }
  let(:template_id) { Faker::Number.number(digits: 8) }

  describe '#preview' do
    context 'invalid scenarios' do
      context 'when invalid change_id' do
        it 'responds with not found' do
          get :preview, construct_params({ change_id: Faker::Number.number(digits: 8), status_page_id: status_page_config[:status_pages].first[:id], id: template_id })
          expect(response).to have_http_status(:not_found)
        end
      end

      context 'when invalid status_page_id' do
        it 'responds with not found' do
          get :preview, construct_params({ change_id: change.display_id, status_page_id: Faker::Number.number(digits: 8), id: template_id })
          expect(response).to have_http_status(:not_found)
        end
      end

      context 'when change does not have a maintenance window' do
        before { change }

        it 'responds with not found' do
          get :preview, construct_params({ change_id: change.display_id, status_page_id: status_page_config[:status_pages].first[:id], id: template_id })
          expect(response).to have_http_status(:not_found)
        end
      end

      context 'when status_page_config is absent for the current workspace' do
        it 'responds with not found' do
          get :preview, construct_params({ change_id: change.display_id, status_page_id: Faker::Number.number(digits: 8), id: template_id })
          expect(response).to have_http_status(:not_found)
        end
      end

      context 'when status page feature is not enabled' do
        before { @account.features.status_page.destroy }

        it 'responds with forbidden' do
          get :preview, construct_params({ change_id: change.display_id, status_page_id: Faker::Number.number(digits: 8), id: template_id })
          expect(response).to have_http_status(:forbidden)
        end
      end

      context 'when status_page_id is not present in status_page_config' do
        before { save_status_page_config }

        it 'responds with not found' do
          get :preview, construct_params({ change_id: change.display_id, status_page_id: Faker::Number.number(digits: 8), id: template_id })
          expect(response).to have_http_status(:not_found)
        end
      end
    end

    context 'valid scenarios' do
      let(:template_response) { maintenance_template_response }
      let(:status_page_config) { save_status_page_config.config }

      before do
        change.update(change_window: maintenance_window)
        allow_any_instance_of(StatusPage::ProxyService).to receive(:perform).and_return(double(body: template_response.to_json, code: 201))
      end

      shared_context 'valid preview cases' do
        it 'calls proxy service with correct params' do
          expect_any_instance_of(StatusPage::ProxyService).to receive(:initialize).with(anything, StatusPage::Constants::ENDPOINTS[:maintenance_templates][:member] % { id: template_id }, :POST, { host: status_page_config[:status_pages].first[:domain], run_as_user: @agent.id })
          get :preview, construct_params({ change_id: change.display_id, status_page_id: status_page_config[:status_pages].first[:id], id: template_id })
          expect(response).to have_http_status(:created)
        end

        it 'sends empty payload' do
          expect(StatusPage::ProxyService).to receive(:new) do |payload, *_|
            expect(payload).to eq({})
          end.and_call_original

          get :preview, construct_params({ change_id: change.display_id, status_page_id: status_page_config[:status_pages].first[:id], id: template_id })
        end

        context 'when response code is not 201' do
          before do
            allow_any_instance_of(RestClient::Exception).to(receive(:http_code).and_return(500))
            allow_any_instance_of(StatusPage::ProxyService).to receive(:perform).and_raise(RestClient::Exception)
          end

          it 'should return the response' do
            get :preview, construct_params({ change_id: change.display_id, status_page_id: status_page_config[:status_pages].first[:id], id: template_id })
            expect(response).to have_http_status(:internal_server_error)
          end
        end
      end

      context 'for private api' do
        include_context 'valid preview cases'
      end
    end

    describe 'privileges'  do
      context 'invalid scenarios' do
        context 'when user does not have upsert_change_status_page_maintenances privilege' do
          it 'should return 403' do
            test_role = create_role(privilege_list: %w[view_changes])
            ws_info = {
              workspace_info: [
                { workspace_id: change.workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2 }] }
              ]
            }
            user = add_test_esm_agent(@account, ws_info)
            login_as(user)
            get :preview, construct_params({ change_id: change.display_id, status_page_id: Faker::Number.number(digits: 1).to_i, id: template_id })
            expect(response).to have_http_status(:forbidden)
          end
        end

        context 'when agent has upsert_change_status_page_maintenances privilege but not in the workspace of the change' do
          let(:new_it_ws) { create_workspaces({ template_type: Workspace::TEMPLATE_TYPE[:it] }) }

          # Creating change before creating new workspace as new workspace creation makes it as current and will be used as change workspace.
          before { change.update(change_window: maintenance_window) }
          it 'should return 403' do
            test_role = create_role(privilege_list: %w[upsert_change_status_page_maintenances])
            ws_info = {
              workspace_info: [
                { workspace_id: new_it_ws.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2 }] }
              ]
            }
            user = add_test_esm_agent(@account, ws_info)
            login_as(user)
            get :preview, construct_params({ change_id: change.display_id, status_page_id: Faker::Number.number(digits: 1).to_i, id: template_id })
            expect(response).to have_http_status(:forbidden)
          end
        end

        context 'when change is assigned to a group' do
          context 'when agent has upsert_change_status_page_maintenances with group scope' do
            context 'when agent is not part of the group' do
              let!(:change) { create_change({}, group1) }
              let(:group1) { create_group(@account, workspace_id: Workspace.primary_workspace) }

              it 'should return 403' do
                test_role = create_role(privilege_list: %w[upsert_change_status_page_maintenances])
                group = create_group(@account, workspace_id: change.workspace.display_id)
                ws_info = {
                  workspace_info: [
                    { workspace_id: change.workspace.display_id, observer_of: [], member_of: [group.id], roles: [{ role_id: test_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['member_groups'], role_type: 2 }] }
                  ]
                }
                user = add_test_esm_agent(@account, ws_info)
                login_as(user)
                get :preview, construct_params({ change_id: change.display_id, status_page_id: Faker::Number.number(digits: 1).to_i, id: template_id })
                expect(response).to have_http_status(:forbidden)
              end
            end
          end
        end

        context 'when change is assigned to an agent' do
          context 'when agent has upsert_change_status_page_maintenances with assigned scope' do
            context 'when change is not assigned to the logged in agent' do
              let(:agent) { add_test_esm_agent(@account) }
              let(:change) { create_change({ owner_id: agent.id }) }

              it 'should return 403' do
                test_role = create_role(privilege_list: %w[upsert_change_status_page_maintenances])
                ws_info = {
                  workspace_info: [
                    { workspace_id: change.workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['assigned_items'], role_type: 2 }] }
                  ]
                }
                user = add_test_esm_agent(@account, ws_info)
                login_as(user)
                get :preview, construct_params({ change_id: change.display_id, status_page_id: Faker::Number.number(digits: 1).to_i, id: template_id })
                expect(response).to have_http_status(:forbidden)
              end
            end
          end
        end
      end

      context 'valid scenarios' do
        before do
          allow_any_instance_of(StatusPage::ProxyService).to receive(:perform).and_return(double(body: maintenance_template_response.to_json, code: 201))
          change.update(change_window: maintenance_window)
        end

        context 'when user has upsert_change_status_page_maintenances privilege' do
          it 'should return 201' do
            test_role = create_role(privilege_list: %w[view_changes upsert_change_status_page_maintenances])
            ws_info = {
              workspace_info: [
                { workspace_id: change.workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2 }] }
              ]
            }
            user = add_test_esm_agent(@account, ws_info)
            login_as(user)
            get :preview, construct_params({ change_id: change.display_id, status_page_id: status_page_config[:status_pages].first[:id], id: template_id })
            expect(response).to have_http_status(:created)
          end
        end

        context 'when change is assigned to a group' do
          context 'when user has upsert_change_status_page_maintenances privilege with group scope' do
            context 'when agent is part of the group' do
              let!(:change) { create_change({}, group) }
              let(:group) { create_group(@account) }

              it 'should return 201' do
                test_role = create_role(privilege_list: %w[view_changes upsert_change_status_page_maintenances])
                ws_info = {
                  workspace_info: [
                    { workspace_id: change.workspace.display_id, observer_of: [], member_of: [group.id], roles: [{ role_id: test_role.id, role_type: 2, scope: User::SCOPE_MAPPING_BY_TOKEN['member_groups'] }] }
                  ]
                }
                user = add_test_esm_agent(@account, ws_info)
                login_as(user)
                get :preview, construct_params({ change_id: change.display_id, status_page_id: status_page_config[:status_pages].first[:id], id: template_id })
                expect(response).to have_http_status(:created)
              end
            end
          end
        end

        context 'when change is assigned to an agent' do
          context 'when user has upsert_change_status_page_maintenances privilege with assigned scope' do
            context 'when change is assigned to the logged in agent' do
              it 'should return 201' do
                test_role = create_role(privilege_list: %w[view_changes upsert_change_status_page_maintenances])
                ws_info = {
                  workspace_info: [
                    { workspace_id: change.workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2, scope: User::SCOPE_MAPPING_BY_TOKEN['assigned_items'] }] }
                  ]
                }
                user = add_test_esm_agent(@account, ws_info)
                change.update(responder_id: user.id)
                login_as(user)
                get :preview, construct_params({ change_id: change.display_id, status_page_id: status_page_config[:status_pages].first[:id], id: template_id })
                expect(response).to have_http_status(:created)
              end
            end
          end
        end
      end
    end
  end
end
