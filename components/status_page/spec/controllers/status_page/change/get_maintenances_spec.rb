# frozen_string_literal: true

require_relative '../../../spec_helper'
require Rails.root.join('components/change/spec/helpers/change/change_window_test_helper.rb')
require_relative '../../../helpers/status_page/maintenances_helper'
require_relative '../../../helpers/status_page/module_mappings_helper'

RSpec.describe StatusPage::Change::MaintenancesController, type: :controller, v2_controller: true do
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
  include StatusPage::ModuleMappingsHelper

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
    # Use @agent so OAuth resolves current_user via get_user_by_fid_uid('sub') to the same user
    # referenced in valid_jwt (user_email: @agent.email). Otherwise 403 when @agent != users.last.
    user = @agent
    user.string_uc05 = freshid_user_id
    user.build_freshid_authorization(uid: freshid_user_id.to_s)
    user.save
  end

  let(:change) { create_change }
  let(:maintenance_window) { create_change_window }
  let(:status_page_config) { save_status_page_config.config }

  describe '#show' do
    context 'invalid scenarios' do
      context 'when invalid change_id' do
        it 'responds with not found' do
          get :show, construct_params({ change_id: Faker::Number.number(digits: 8), status_page_id: Faker::Number.number(digits: 8), id: Faker::Number.number(digits: 1).to_i })
          expect(response).to have_http_status(:not_found)
        end
      end

      context 'when invalid status_page_id' do
        it 'responds with not found' do
          get :show, construct_params({ change_id: Faker::Number.number(digits: 8), status_page_id: Faker::Number.number(digits: 8), id: Faker::Number.number(digits: 1).to_i })
          expect(response).to have_http_status(:not_found)
        end
      end

      context 'when change does not have a maintenance window' do
        it 'responds with not found' do
          get :show, construct_params({ change_id: change.display_id, status_page_id: Faker::Number.number(digits: 8), id: Faker::Number.number(digits: 1).to_i })
          expect(response).to have_http_status(:not_found)
        end
      end

      context 'when status_page_config is absent for the current workspace' do
        it 'responds with not found' do
          get :show, construct_params({ change_id: change.display_id, status_page_id: Faker::Number.number(digits: 8), id: Faker::Number.number(digits: 1).to_i })
          expect(response).to have_http_status(:not_found)
        end
      end

      context 'when status page feature is not enabled' do
        before { @account.features.status_page.destroy }

        it 'responds with forbidden' do
          get :show, construct_params({ change_id: Faker::Number.number(digits: 8), status_page_id: Faker::Number.number(digits: 8), id: Faker::Number.number(digits: 1).to_i })
          expect(response).to have_http_status(:forbidden)
        end
      end

      context 'when status_page_id is not present in status_page_config' do
        before { save_status_page_config }

        it 'responds with not found' do
          get :show, construct_params({ change_id: change.display_id, status_page_id: Faker::Number.number(digits: 8), id: Faker::Number.number(digits: 1).to_i })
          expect(response).to have_http_status(:not_found)
        end
      end

      context 'when status_page_ref_id is not present in maintenance window' do
        it 'renders 404' do
          get :show, construct_params({ change_id: change.display_id, status_page_id: status_page_config[:status_pages].first[:id], id: Faker::Number.number(digits: 1).to_i })
          expect(response).to have_http_status(:not_found)
        end
      end

      context 'when maintenance id for this status page is not equal to maintenance_id passed in the request' do
        before do
          create_module_mapping(
            source: maintenance_window,
            status_page_id: status_page_config[:status_pages].first[:id],
            disruption_id: Faker::Number.number(digits: 2)
          )
          change.update(change_window: maintenance_window)
        end

        it 'renders 404' do
          get :show, construct_params({ change_id: change.display_id, status_page_id: status_page_config[:status_pages].first[:id], id: Faker::Number.number(digits: 1).to_i })
          expect(response).to have_http_status(:not_found)
        end
      end
    end

    context 'valid scenarios' do
      let(:mw_response) { maintenance_response }
      let(:sp_maintenance_id) { Faker::Number.number(digits: 1).to_i }
      let(:maintenance_window) { create_change_window(workspace_id: Workspace.primary_workspace_display_id, status_page_ref_id: sp_maintenance_id) }
      let!(:module_mapping) do
        create_module_mapping(
          source: maintenance_window,
          status_page_id: status_page_config[:status_pages].first[:id],
          disruption_id: sp_maintenance_id
        )
      end

      before do
        change.update(change_window: maintenance_window)
        save_status_page_config
        allow_any_instance_of(StatusPage::ProxyService).to receive(:perform).and_return(double(code: 200, body: mw_response.to_json))
      end

      shared_context 'valid show cases' do
        it 'returns the maintenance' do
          get :show, construct_params({ change_id: change.display_id, status_page_id: status_page_config[:status_pages].first[:id], id: sp_maintenance_id })
          expect(response).to have_http_status(:ok)
          expect(JSON.parse(response.body)).to match_json_expression(mw_response)
        end

        it 'calls proxy service with correct params' do
          expect_any_instance_of(StatusPage::ProxyService).to receive(:initialize).with(nil, StatusPage::Constants::ENDPOINTS[:maintenances][:member] % { id: sp_maintenance_id }, :GET, { host: status_page_config[:status_pages].first[:domain] }).and_return(double(code: 200, body: mw_response.to_json))
          get :show, construct_params({ change_id: change.display_id, status_page_id: status_page_config[:status_pages].first[:id], id: sp_maintenance_id })
          expect(response).to have_http_status(:ok)
        end
      end

      context 'for private api' do
        include_context 'valid show cases'
      end

      context 'for public api' do
        before do
          stub_public_api
        end

        include_context 'valid show cases'
      end
    end

    describe 'privileges'  do
      context 'invalid scenarios' do
        context 'when user does not have view_changes privilege' do
          let(:sp_maintenance_id) { Faker::Number.number(digits: 1).to_i }
          let(:maintenance_window) { create_change_window(workspace_id: Workspace.primary_workspace_display_id, status_page_ref_id: sp_maintenance_id) }

          before do
            change.update(change_window: maintenance_window)
            save_status_page_config
          end

          it 'should return 403' do
            test_role = create_role(privilege_list: %w[manage_tickets])
            ws_info = {
              workspace_info: [
                { workspace_id: change.workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2 }] }
              ]
            }
            user = add_test_esm_agent(@account, ws_info)
            login_as(user)
            get :show, construct_params({ change_id: change.display_id, status_page_id: status_page_config[:status_pages].first[:id], id: sp_maintenance_id })
            expect(response).to have_http_status(:forbidden)
          end
        end

        context 'when change is assigned to a group' do
          context 'when agent has view_changes with group scope' do
            context 'when agent is not part of the group' do
              let!(:change) { create_change({}, group1) }
              let(:group1) { create_group(@account, workspace_id: Workspace.primary_workspace) }
              let(:sp_maintenance_id) { Faker::Number.number(digits: 1).to_i }
              let(:maintenance_window) { create_change_window(workspace_id: Workspace.primary_workspace_display_id, status_page_ref_id: sp_maintenance_id) }

              before do
                change.update(change_window: maintenance_window)
                save_status_page_config
              end

              it 'should return 403' do
                test_role = create_role(privilege_list: %w[view_changes])
                group = create_group(@account, workspace_id: change.workspace.display_id)
                ws_info = {
                  workspace_info: [
                    { workspace_id: change.workspace.display_id, observer_of: [], member_of: [group.id], roles: [{ role_id: test_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['member_groups'], role_type: 2 }] }
                  ]
                }
                user = add_test_esm_agent(@account, ws_info)
                login_as(user)
                get :show, construct_params({ change_id: change.display_id, status_page_id: status_page_config[:status_pages].first[:id], id: sp_maintenance_id })
                expect(response).to have_http_status(:forbidden)
              end
            end
          end
        end

        context 'when change is assigned to an agent' do
          context 'when agent has view_changes with assigned scope' do
            context 'when change is not assigned to the logged in agent' do
              let(:agent) { add_test_esm_agent(@account) }
              let(:change) { create_change({ owner_id: agent.id }) }
              let(:sp_maintenance_id) { Faker::Number.number(digits: 1).to_i }
              let(:maintenance_window) { create_change_window(workspace_id: Workspace.primary_workspace_display_id, status_page_ref_id: sp_maintenance_id) }

              before do
                change.update(change_window: maintenance_window)
                save_status_page_config
              end

              it 'should return 403' do
                test_role = create_role(privilege_list: %w[view_changes])
                ws_info = {
                  workspace_info: [
                    { workspace_id: change.workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['assigned_items'], role_type: 2 }] }
                  ]
                }
                user = add_test_esm_agent(@account, ws_info)
                login_as(user)
                get :show, construct_params({ change_id: change.display_id, status_page_id: status_page_config[:status_pages].first[:id], id: sp_maintenance_id })
                expect(response).to have_http_status(:forbidden)
              end
            end
          end
        end

        context 'OAuth cases' do
          let(:change) { create_change(requester_id: @agent.id) }

          before do
            allow_any_instance_of(User).to receive(:freshid_v2_create_user?).and_return(false)
            allow_any_instance_of(User).to receive(:create_freshid_v2_user).and_return(true)
            stub_public_api
            setup_org_v2
            setup_user_in_freshid
            BaseRedis.set_key(Redis::RedisKeys::FID_OAUTH_SUPPORT, true)
            allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
            allow_any_instance_of(FsApi::Auth::FidOauthAuthenticator).to receive(:path).and_return('/changes/[id]/status/pages/[id]/maintenances/[id]')
            @controller.request.env['HTTP_AUTHORIZATION'] = "Bearer fwoauth_#{random_token}"
            allow(@controller).to receive(:current_user_session).and_return(false)
            allow(AuthHelper).to receive(:get_decoded_jwt_token).and_return(random_token)
            allow(AuthHelper).to receive(:validate_fid_oauth_token).and_return(valid_jwt)
          end

          after { BaseRedis.remove_key(Redis::RedisKeys::FID_OAUTH_SUPPORT) }

          let(:org_domain) { Faker::Internet.domain_name }
          let(:freshid_user_id) { Faker::Number.number(digits: 10).to_s }
          let(:random_token) { Faker::Lorem.characters(number: 10) }
          let(:valid_jwt) do
            [{
               'user_email': @agent.email,
               'organisation_id': @account.organisation.org_uid,
               'account_id':@account.id,
               'organisation_domain': org_domain,
               'scope': %w[freshservice.statuspage.maintenances.publish],
               'sub': freshid_user_id
             }.transform_keys(&:to_s)]
          end

          context 'when user does not have freshservice.statuspage.maintenances.view scope' do
            it 'returns 403' do
              get :show, construct_params({ change_id: change.display_id, status_page_id: Faker::Number.number(digits: 1).to_i, id: Faker::Number.number(digits: 1).to_i })
              expect(response).to have_http_status(:forbidden)
            end
          end
        end
      end

      context 'valid scenarios' do
        let(:mw_response) { maintenance_response }
        let(:sp_maintenance_id) { Faker::Number.number(digits: 1).to_i }
        let(:maintenance_window) { create_change_window(workspace_id: Workspace.primary_workspace_display_id, status_page_ref_id: sp_maintenance_id) }
        let!(:module_mapping) do
          create_module_mapping(
            source: maintenance_window,
            status_page_id: status_page_config[:status_pages].first[:id],
            disruption_id: sp_maintenance_id
          )
        end

        before do
          change.update(change_window: maintenance_window)
          save_status_page_config
          allow_any_instance_of(StatusPage::ProxyService).to receive(:perform).and_return(double(code: 200, body: mw_response.to_json))
        end

        context 'when user has view_change privilege' do
          it 'returns 200' do
            test_role = create_role(privilege_list: %w[view_changes])
            ws_info = {
              workspace_info: [
                { workspace_id: change.workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2 }] }
              ]
            }
            user = add_test_esm_agent(@account, ws_info)
            login_as(user)
            get :show, construct_params({ change_id: change.display_id, status_page_id: status_page_config[:status_pages].first[:id], id: sp_maintenance_id })
            expect(response).to have_http_status(:ok)
          end
        end

        context 'when user has upsert_change_status_page_maintenances privilege' do
          it 'returns 200' do
            test_role = create_role(privilege_list: %w[view_changes upsert_change_status_page_maintenances])
            ws_info = {
              workspace_info: [
                { workspace_id: change.workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2 }] }
              ]
            }
            user = add_test_esm_agent(@account, ws_info)
            login_as(user)
            get :show, construct_params({ change_id: change.display_id, status_page_id: status_page_config[:status_pages].first[:id], id: sp_maintenance_id })
            expect(response).to have_http_status(:ok)
          end
        end

        context 'when change is assigned to a group' do
          let(:change) { create_change({}, group) }
          let(:group) { create_group(@account, workspace_id: Workspace.primary_workspace) }

          context 'when agent has upsert_change_status_page_maintenances privilege' do
            context 'when agent is part of the group' do
              it 'returns 200' do
                test_role = create_role(privilege_list: %w[view_changes upsert_change_status_page_maintenances])
                ws_info = {
                  workspace_info: [
                    { workspace_id: change.workspace.display_id, observer_of: [], member_of: [group.id], roles: [{ role_id: test_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['member_groups'], role_type: 2 }] }
                  ]
                }
                user = add_test_esm_agent(@account, ws_info)
                login_as(user)
                get :show, construct_params({ change_id: change.display_id, status_page_id: status_page_config[:status_pages].first[:id], id: sp_maintenance_id })
                expect(response).to have_http_status(:ok)
              end
            end
          end

          context 'when agent has view_changes privilege' do
            context 'when agent is part of the group' do
              it 'returns 200' do
                test_role = create_role(privilege_list: %w[view_changes])
                ws_info = {
                  workspace_info: [
                    { workspace_id: change.workspace.display_id, observer_of: [], member_of: [group.id], roles: [{ role_id: test_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['member_groups'], role_type: 2 }] }
                  ]
                }
                user = add_test_esm_agent(@account, ws_info)
                login_as(user)
                get :show, construct_params({ change_id: change.display_id, status_page_id: status_page_config[:status_pages].first[:id], id: sp_maintenance_id })
                expect(response).to have_http_status(:ok)
              end
            end
          end
        end

        context 'when change is assigned to an agent' do
          context 'when agent has upsert_change_status_page_maintenances privilege' do
            context 'when agent is the assigned agent' do
              it 'returns 200' do
                change = create_change
                test_role = create_role(privilege_list: %w[view_changes upsert_change_status_page_maintenances])
                ws_info = {
                  workspace_info: [
                    { workspace_id: change.workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2 }] }
                  ]
                }
                user = add_test_esm_agent(@account, ws_info)
                change.update(owner_id: user.id, change_window: maintenance_window)
                login_as(user)
                get :show, construct_params({ change_id: change.display_id, status_page_id: status_page_config[:status_pages].first[:id], id: sp_maintenance_id })
                expect(response).to have_http_status(:ok)
              end
            end
          end

          context 'when agent has view_changes privilege' do
            context 'when agent is the assigned agent' do
              it 'returns 200' do
                change = create_change
                test_role = create_role(privilege_list: %w[view_changes])
                ws_info = {
                  workspace_info: [
                    { workspace_id: change.workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2 }] }
                  ]
                }
                user = add_test_esm_agent(@account, ws_info)
                change.update(owner_id: user.id, change_window: maintenance_window)
                login_as(user)
                get :show, construct_params({ change_id: change.display_id, status_page_id: status_page_config[:status_pages].first[:id], id: sp_maintenance_id })
                expect(response).to have_http_status(:ok)
              end
            end
          end
        end

        context 'OAuth cases' do
          let(:change) { create_change(requester_id: @agent.id) }

          before do
            allow_any_instance_of(User).to receive(:freshid_v2_create_user?).and_return(false)
            allow_any_instance_of(User).to receive(:create_freshid_v2_user).and_return(true)
            stub_public_api
            setup_org_v2
            setup_user_in_freshid
            BaseRedis.set_key(Redis::RedisKeys::FID_OAUTH_SUPPORT, true)
            allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
            allow_any_instance_of(FsApi::Auth::FidOauthAuthenticator).to receive(:path).and_return('/changes/[id]/status/pages/[id]/maintenances/[id]')
            @controller.request.env['HTTP_AUTHORIZATION'] = "Bearer fwoauth_#{random_token}"
            allow(@controller).to receive(:current_user_session).and_return(false)
            allow(AuthHelper).to receive(:get_decoded_jwt_token).and_return(random_token)
            allow(AuthHelper).to receive(:validate_fid_oauth_token).and_return(valid_jwt)
          end

          after { BaseRedis.remove_key(Redis::RedisKeys::FID_OAUTH_SUPPORT) }

          let(:org_domain) { Faker::Internet.domain_name }
          let(:freshid_user_id) { Faker::Number.number(digits: 10).to_s }
          let(:random_token) { Faker::Lorem.characters(number: 10) }
          let(:valid_jwt) do
            [{
               'user_email': @agent.email,
               'organisation_id': @account.organisation.org_uid,
               'account_id':@account.id,
               'organisation_domain': org_domain,
               'scope': %w[freshservice.statuspage.maintenances.view],
               'sub': freshid_user_id
             }.transform_keys(&:to_s)]
          end

          context 'when user has freshservice.statuspage.maintenances.view scope' do
            it 'returns 200' do
              get :show, construct_params({ change_id: change.display_id, status_page_id: status_page_config[:status_pages].first[:id], id: sp_maintenance_id })
              expect(response).to have_http_status(:ok)
            end
          end
        end
      end
    end
  end

end
