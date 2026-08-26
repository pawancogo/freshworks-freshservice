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
    allow(Account).to receive(:current).and_return(@account)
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

  describe '#update' do
    context 'invalid scenarios' do
      context 'when invalid change_id' do
        it 'responds with not found' do
          put :update, construct_params({ change_id: Faker::Number.number(digits: 8), status_page_id: Faker::Number.number(digits: 8), id: Faker::Number.number(digits: 1), maintenance: maintenance_update_params })
          expect(response).to have_http_status(:not_found)
        end
      end

      context 'when invalid status_page_id' do
        it 'responds with not found' do
          put :update, construct_params({ change_id: change.display_id, status_page_id: Faker::Number.number(digits: 8), id: Faker::Number.number(digits: 1), maintenance: maintenance_update_params })
          expect(response).to have_http_status(:not_found)
        end
      end

      context 'when change does not have a maintenance window' do
        it 'responds with not found' do
          put :update, construct_params({ change_id: change.display_id, status_page_id: Faker::Number.number(digits: 8), id: Faker::Number.number(digits: 1), maintenance: maintenance_update_params })
          expect(response).to have_http_status(:not_found)
        end
      end

      context 'when status_page_config is absent for the current workspace' do
        it 'responds with not found' do
          put :update, construct_params({ change_id: change.display_id, status_page_id: Faker::Number.number(digits: 8), id: Faker::Number.number(digits: 1), maintenance: maintenance_update_params })
          expect(response).to have_http_status(:not_found)
        end
      end

      context 'when status page feature is not enabled' do
        before { @account.features.status_page.destroy }

        it 'responds with forbidden' do
          put :update, construct_params({ change_id: change.display_id, status_page_id: Faker::Number.number(digits: 8), id: Faker::Number.number(digits: 1), maintenance: maintenance_update_params })
          expect(response).to have_http_status(:forbidden)
        end
      end

      context 'when status_page_id is not present in status_page_config' do
        before { save_status_page_config }

        it 'responds with not found' do
          put :update, construct_params({ change_id: change.display_id, status_page_id: Faker::Number.number(digits: 8), id: Faker::Number.number(digits: 1), maintenance: maintenance_update_params })
          expect(response).to have_http_status(:not_found)
        end
      end

      context 'when status_page_ref_id is not present in maintenance window' do
        it 'renders 404' do
          put :update, construct_params({ change_id: change.display_id, status_page_id: status_page_config[:status_pages].first[:id], id: Faker::Number.number(digits: 1), maintenance: maintenance_update_params })
          expect(response).to have_http_status(:not_found)
        end
      end

      context 'when notify_channels is passed but itom_sp_asm is disabled' do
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
          allow(@account).to receive(:itom_sp_asm?).and_return(false)
        end

        it 'should return 400' do
          params = maintenance_update_params.merge('notify_channels' => [1])
          put :update, construct_params({ change_id: change.display_id, status_page_id: status_page_config[:status_pages].first[:id], id: sp_maintenance_id, maintenance: params })
          expect(response).to have_http_status(:bad_request)
          expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('notify_channels', :invalid_field)])
        end
      end

      context 'for private API' do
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
        end

        context 'when impacted services is not an array' do
          it 'should return 400' do
            params = maintenance_update_params
            params[:impacted_services] = Faker::Lorem.word
            put :update, construct_params({ change_id: change.display_id, status_page_id: status_page_config[:status_pages].first[:id], id: sp_maintenance_id, maintenance: params })
            expect(response).to have_http_status(:bad_request)
            expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('impacted_services', :invalid_field)])
          end
        end
      end

      context 'for public API' do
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
          stub_public_api
        end

        after do
          stub_private_api
        end

        context 'when impacted services is not an array of hash with ID & status as keys' do
          it 'should return 400' do
            params = maintenance_update_params
            params[:impacted_services] = Faker::Lorem.word
            put :update, construct_params({ change_id: change.display_id, status_page_id: status_page_config[:status_pages].first[:id], id: sp_maintenance_id, maintenance: params })
            expect(response).to have_http_status(:bad_request)
            expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('impacted_services', :invalid_field)])
          end
        end

        context 'when impacted services contains invalid keys' do
          it 'should return 400' do
            params = maintenance_update_params
            params[:impacted_services] = [{ id: Faker::Number.number(digits: 3).to_i, status: 5, invalid_key: Faker::Lorem.word }]
            put :update, construct_params({ change_id: change.display_id, status_page_id: status_page_config[:status_pages].first[:id], id: sp_maintenance_id, maintenance: params })
            expect(response).to have_http_status(:bad_request)
            expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('invalid_key', :invalid_field)])
          end
        end

        context 'when notify_channels is passed while itom_sp_asm is enabled' do
          before { allow(@account).to receive(:itom_sp_asm?).and_return(true) }

          it 'should return 400' do
            params = maintenance_update_params.merge('notify_channels' => [1])
            put :update, construct_params({ change_id: change.display_id, status_page_id: status_page_config[:status_pages].first[:id], id: sp_maintenance_id, maintenance: params })
            expect(response).to have_http_status(:bad_request)
            expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('notify_channels', :invalid_field)])
          end
        end

      end

      context 'when maintenance window status_page_ref_id is not equal to maintenance_id' do
        before { maintenance_window.update!(status_page_ref_id: Faker::Number.number(digits: 1)) }

        it 'renders 404' do
          put :update, construct_params({ change_id: change.display_id, status_page_id: status_page_config[:status_pages].first[:id], id: Faker::Number.number(digits: 1), maintenance: maintenance_update_params })
          expect(response).to have_http_status(:not_found)
        end
      end
    end

    context 'valid scenarios' do
      let(:sp_maintenance_id) { Faker::Number.number(digits: 1).to_i }
      let(:maintenance_window) { create_change_window(workspace_id: Workspace.primary_workspace_display_id, status_page_ref_id: sp_maintenance_id) }
      let!(:module_mapping) do
        create_module_mapping(
          source: maintenance_window,
          status_page_id: status_page_config[:status_pages].first[:id],
          disruption_id: sp_maintenance_id
        )
      end
      let(:mw_response) { maintenance_response }

      before do
        change.update(change_window: maintenance_window)
        save_status_page_config
        allow_any_instance_of(StatusPage::ProxyService).to receive(:perform).and_return(double(code: 200, body: mw_response.to_json))
      end

      it 'forwards notify_channels to the proxy when itom_sp_asm is enabled' do
        allow(@account).to receive(:itom_sp_asm?).and_return(true)
        params = maintenance_update_params.merge('notify_channels' => [1])
        expect_any_instance_of(StatusPage::ProxyService).to receive(:initialize).with(
          satisfy { |payload| payload.to_h.stringify_keys['notify_channels'] == [1] },
          StatusPage::Constants::ENDPOINTS[:maintenances][:member] % { id: sp_maintenance_id },
          :PUT,
          { host: status_page_config[:status_pages].first[:domain], run_as_user: @agent.id }
        ).and_return(double(code: 200, body: mw_response.to_json))
        put :update, construct_params({ change_id: change.display_id, status_page_id: status_page_config[:status_pages].first[:id], id: sp_maintenance_id, maintenance: params })
        expect(response).to have_http_status(:ok)
      end

      shared_context 'update valid cases' do
        it 'updates the maintenance' do
          put :update, construct_params({ change_id: change.display_id, status_page_id: status_page_config[:status_pages].first[:id], id: sp_maintenance_id, maintenance: maintenance_update_params })
          expect(response).to have_http_status(:ok)
          expect(JSON.parse(response.body)).to match_json_expression(mw_response)
        end

        it 'calls proxy service with correct params' do
          expect_any_instance_of(StatusPage::ProxyService).to receive(:initialize).with(anything, StatusPage::Constants::ENDPOINTS[:maintenances][:member] % { id: sp_maintenance_id }, :PUT, { host: status_page_config[:status_pages].first[:domain], run_as_user: @agent.id }).and_return(double(code: 200, body: mw_response.to_json))
          put :update, construct_params({ change_id: change.display_id, status_page_id: status_page_config[:status_pages].first[:id], id: sp_maintenance_id, maintenance: maintenance_update_params })
          expect(response).to have_http_status(:ok)
        end

        context 'with skip_auto_close_on_end_date passed' do
          it 'should return 200' do
            maintenance_update_params[:skip_auto_close_on_end_date] = true
            put :update, construct_params({ change_id: change.display_id, status_page_id: status_page_config[:status_pages].first[:id], id: sp_maintenance_id, maintenance: maintenance_update_params })
            expect(response).to have_http_status(:ok)
          end
        end
      end

      context 'for private API' do
        include_context 'update valid cases'
      end

      context 'for public API' do
        before do
          stub_public_api
        end

        include_context 'update valid cases'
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
            put :update, construct_params({ change_id: change.display_id, status_page_id: Faker::Number.number(digits: 1).to_i, id: Faker::Number.number(digits: 1).to_i, maintenance: {} })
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
                put :update, construct_params({ change_id: change.display_id, status_page_id: Faker::Number.number(digits: 1).to_i, id: Faker::Number.number(digits: 1).to_i, maintenance: {} })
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
                put :update, construct_params({ change_id: change.display_id, status_page_id: Faker::Number.number(digits: 1).to_i, id: Faker::Number.number(digits: 1).to_i, maintenance: {} })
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
               'scope': %w[freshservice.statuspage.maintenances.view],
               'sub': freshid_user_id
             }.transform_keys(&:to_s)]
          end

          context 'when user does not have freshservice.statuspage.maintenances.publish scope' do
            it 'should return 403' do
              put :update, construct_params({ change_id: change.display_id, status_page_id: Faker::Number.number(digits: 1).to_i, id: Faker::Number.number(digits: 1).to_i, maintenance: {} })
              expect(response).to have_http_status(:forbidden)
            end
          end
        end
      end

      context 'valid scenarios' do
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
          allow_any_instance_of(StatusPage::ProxyService).to receive(:perform).and_return(double(body: maintenance_response.to_json, code: 200))
          change.update(change_window: maintenance_window)
        end

        context 'when user has upsert_change_status_page_maintenances privilege' do

          it 'should return 200' do
            test_role = create_role(privilege_list: %w[view_changes upsert_change_status_page_maintenances])
            ws_info = {
              workspace_info: [
                { workspace_id: change.workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2 }] }
              ]
            }
            user = add_test_esm_agent(@account, ws_info)
            login_as(user)
            put :update, construct_params({ change_id: change.display_id, status_page_id: status_page_config[:status_pages].first[:id], id: sp_maintenance_id, maintenance: maintenance_update_params })
            expect(response).to have_http_status(:ok)
          end
        end

        context 'when change is assigned to a group' do
          context 'when user has upsert_change_status_page_maintenances privilege with group scope' do
            context 'when agent is part of the group' do
              let!(:change) { create_change({}, group) }
              let(:group) { create_group(@account) }

              it 'should return 200' do
                test_role = create_role(privilege_list: %w[view_changes upsert_change_status_page_maintenances])
                ws_info = {
                  workspace_info: [
                    { workspace_id: change.workspace.display_id, observer_of: [], member_of: [group.id], roles: [{ role_id: test_role.id, role_type: 2, scope: User::SCOPE_MAPPING_BY_TOKEN['member_groups'] }] }
                  ]
                }
                user = add_test_esm_agent(@account, ws_info)
                login_as(user)
                put :update, construct_params({ change_id: change.display_id, status_page_id: status_page_config[:status_pages].first[:id], id: sp_maintenance_id, maintenance: maintenance_update_params })
                expect(response).to have_http_status(:ok)
              end
            end
          end
        end

        context 'when change is assigned to an agent' do
          context 'when user has upsert_change_status_page_maintenances privilege with assigned scope' do
            context 'when change is assigned to the logged in agent' do
              it 'should return 200' do
                test_role = create_role(privilege_list: %w[view_changes upsert_change_status_page_maintenances])
                ws_info = {
                  workspace_info: [
                    { workspace_id: change.workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2, scope: User::SCOPE_MAPPING_BY_TOKEN['assigned_items'] }] }
                  ]
                }
                user = add_test_esm_agent(@account, ws_info)
                change.update(responder_id: user.id)
                login_as(user)
                put :update, construct_params({ change_id: change.display_id, status_page_id: status_page_config[:status_pages].first[:id], id: sp_maintenance_id, maintenance: maintenance_update_params })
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
               'scope': %w[freshservice.statuspage.maintenances.publish],
               'sub': freshid_user_id
             }.transform_keys(&:to_s)]
          end

          context 'when user has freshservice.statuspage.maintenances.publish scope' do
            it 'should return 200' do
              put :update, construct_params({ change_id: change.display_id, status_page_id: status_page_config[:status_pages].first[:id], id: sp_maintenance_id, maintenance: maintenance_update_params })
              expect(response).to have_http_status(:ok)
            end
          end
        end
      end
    end
  end

end
