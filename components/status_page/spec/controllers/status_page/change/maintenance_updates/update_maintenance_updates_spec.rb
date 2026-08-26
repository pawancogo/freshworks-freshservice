# frozen_string_literal: true

require_relative '../../../../spec_helper'
require Rails.root.join('components/change/spec/helpers/change/change_window_test_helper.rb')
require_relative '../../../../helpers/status_page/incident_updates_helper'
require_relative '../../../../helpers/status_page/module_mappings_helper'

RSpec.describe StatusPage::Change::MaintenanceUpdatesController, type: :controller, v2_controller: true do
  routes { StatusPage::Engine.routes }

  include UsersHelper
  include RolesHelper
  include WorkspaceHelper
  include WorkspacesHelper
  include ControllerTestHelper
  include Change::ChangeWindowsTestHelper
  include StatusPage::ConfigsHelper
  include StatusPage::IncidentUpdatesHelper
  include StatusPage::ModuleMappingsHelper
  include Itil::ChangeHelper
  include GroupHelper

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

  let(:maintenance_window) { create_change_window }
  let(:status_page_config) { save_status_page_config.config }
  let(:change) { create_change }
  describe '#update' do
    context 'invalid scenarios' do
      context 'when change is not found' do
        it 'returns 404' do
          put :update, construct_params({ change_id: Faker::Number.number(digits: 2), status_page_id: Faker::Number.number(digits: 2), maintenance_id: Faker::Number.number(digits: 2), id: Faker::Number.number(digits: 2), maintenance_update: incident_update_update_params })
          expect(response).to have_http_status(:not_found)
        end
      end

      context 'when status_page is not found' do
        it 'returns 404' do
          put :update, construct_params({ change_id: change.display_id, status_page_id: Faker::Number.number(digits: 2), maintenance_id: Faker::Number.number(digits: 2), id: Faker::Number.number(digits: 2), maintenance_update: incident_update_update_params })
          expect(response).to have_http_status(:not_found)
        end
      end

      context 'when status page feature is not enabled' do
        before { @account.features.status_page.destroy! }

        it 'returns 403' do
          put :update, construct_params({ change_id: change.display_id, status_page_id: status_page_config[:status_pages].first[:id], maintenance_id: Faker::Number.number(digits: 2), id: Faker::Number.number(digits: 2), maintenance_update: incident_update_update_params })
          expect(response).to have_http_status(:forbidden)
        end
      end

      context 'when status_page_id is not present in status_page_config' do
        before { save_status_page_config }

        it 'returns 404' do
          put :update, construct_params({ change_id: change.display_id, status_page_id: Faker::Number.number(digits: 2), maintenance_id: Faker::Number.number(digits: 2), id: Faker::Number.number(digits: 2), maintenance_update: incident_update_update_params })
          expect(response).to have_http_status(:not_found)
        end
      end

      context 'when status_page_ref_id is not present in maintenance window' do
        it 'renders 404' do
          put :update, construct_params({ change_id: change.display_id, status_page_id: status_page_config[:status_pages].first[:id], maintenance_id: Faker::Number.number(digits: 1), id: Faker::Number.number(digits: 1), maintenance_update: incident_update_update_params })
          expect(response).to have_http_status(:not_found)
        end
      end

      context 'when maintenance window status_page_ref_id is not equal to maintenance_id' do
        before do
          create_module_mapping(
            source: maintenance_window,
            status_page_id: status_page_config[:status_pages].first[:id],
            disruption_id: Faker::Number.number(digits: 1)
          )
        end

        it 'renders 404' do
          put :update, construct_params({ change_id: change.display_id, status_page_id: status_page_config[:status_pages].first[:id], maintenance_id: Faker::Number.number(digits: 2), id: Faker::Number.number(digits: 1), maintenance_update: incident_update_update_params })
          expect(response).to have_http_status(:not_found)
        end
      end

      context 'when itom_sp_asm is disabled' do
        let(:sp_maintenance_id) { Faker::Number.number(digits: 1).to_i }
        let(:maintenance_window) { create_change_window(workspace_id: Workspace.primary_workspace_display_id, status_page_ref_id: sp_maintenance_id) }
        let!(:module_mapping) do
          create_module_mapping(
            source: maintenance_window,
            status_page_id: status_page_config[:status_pages].first[:id],
            disruption_id: sp_maintenance_id
          )
        end

        let(:maintenance_update_id) { Faker::Number.number(digits: 1).to_i }

        before do
          allow(@account).to receive(:itom_sp_asm?).and_return(false)
          change.update(change_window: maintenance_window)
        end

        it 'rejects unpermitted notify_channels and visibility params' do
          params = incident_update_update_params.merge(
            'notify_channels' => [1],
            'visibility' => 1
          )
          put :update, construct_params({ change_id: change.display_id, status_page_id: status_page_config[:status_pages].first[:id], maintenance_id: sp_maintenance_id, id: maintenance_update_id, maintenance_update: params })
          expect(response).to have_http_status(:bad_request)
          errors = JSON.parse(response.body)['errors']
          expect(errors).to contain_exactly(
            a_hash_including('field' => 'notify_channels', 'code' => 'invalid_field'),
            a_hash_including('field' => 'visibility', 'code' => 'invalid_field')
          )
        end
      end

      context 'when notify_channels is passed on update' do
        let(:sp_maintenance_id) { Faker::Number.number(digits: 1).to_i }
        let(:maintenance_window) { create_change_window(workspace_id: Workspace.primary_workspace_display_id, status_page_ref_id: sp_maintenance_id) }
        let!(:module_mapping) do
          create_module_mapping(
            source: maintenance_window,
            status_page_id: status_page_config[:status_pages].first[:id],
            disruption_id: sp_maintenance_id
          )
        end

        let(:maintenance_update_id) { Faker::Number.number(digits: 1).to_i }

        before do
          allow(@account).to receive(:itom_sp_asm?).and_return(true)
          change.update(change_window: maintenance_window)
        end

        it 'rejects notify_channels' do
          params = incident_update_update_params.merge('notify_channels' => [1])
          put :update, construct_params({ change_id: change.display_id, status_page_id: status_page_config[:status_pages].first[:id], maintenance_id: sp_maintenance_id, id: maintenance_update_id, maintenance_update: params })
          expect(response).to have_http_status(:bad_request)
          expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('notify_channels', :invalid_field)])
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

        let(:maintenance_update_id) { Faker::Number.number(digits: 1).to_i }

        before do
          stub_public_api
          change.update(change_window: maintenance_window)
        end

        after { stub_private_api }

        context 'when notify_channels and visibility are passed while itom_sp_asm is enabled' do
          before { allow(@account).to receive(:itom_sp_asm?).and_return(true) }

          it 'should return 400' do
            params = incident_update_update_params.merge(
              'notify_channels' => [1],
              'visibility' => 1
            )
            put :update, construct_params({ change_id: change.display_id, status_page_id: status_page_config[:status_pages].first[:id], maintenance_id: sp_maintenance_id, id: maintenance_update_id, maintenance_update: params })
            expect(response).to have_http_status(:bad_request)
            errors = JSON.parse(response.body)['errors']
            expect(errors).to contain_exactly(
              a_hash_including('field' => 'notify_channels', 'code' => 'invalid_field'),
              a_hash_including('field' => 'visibility', 'code' => 'invalid_field')
            )
          end
        end
      end
    end

    context 'valid scenarios' do
      let(:sp_maintenance_id) { Faker::Number.number(digits: 1).to_i }
      let(:maintenance_window) { create_change_window(workspace_id: Workspace.primary_workspace_display_id, status_page_ref_id: sp_maintenance_id) }
      let(:stub_response)  do
        incident_update_show_response.tap do |response|
          response[:maintenance_update] = response.delete(:incident_update)
        end
      end
      let!(:module_mapping) do
        create_module_mapping(
          source: maintenance_window,
          status_page_id: status_page_config[:status_pages].first[:id],
          disruption_id: sp_maintenance_id
        )
      end

      before do
        allow_any_instance_of(StatusPage::ProxyService).to receive(:perform).and_return(double(code: 200, body: stub_response.to_json ))
        change.update(change_window: maintenance_window)
      end

      it 'succeeds when visibility params is passed and itom_sp_asm is enabled' do
        allow(@account).to receive(:itom_sp_asm?).and_return(true)
        maintenance_update_id = Faker::Number.number(digits: 1).to_i
        params = incident_update_update_params.merge('visibility' => 1)
        expect_any_instance_of(StatusPage::ProxyService).to receive(:initialize).with(
          satisfy { |payload| payload.to_h.stringify_keys['visibility'] == 1 },
          StatusPage::Constants::ENDPOINTS[:maintenance_updates][:member] % { maintenance_id: sp_maintenance_id, id: maintenance_update_id },
          :PUT,
          { host: status_page_config[:status_pages].first[:domain], run_as_user: @agent.id }
        ).and_call_original
        put :update, construct_params({ change_id: change.display_id, status_page_id: status_page_config[:status_pages].first[:id], maintenance_id: sp_maintenance_id, id: maintenance_update_id, maintenance_update: params })
        expect(response).to have_http_status(:ok)
      end

      shared_context 'update valid scenarios' do
        it 'updates a maintenance update' do
          put :update, construct_params({ change_id: change.display_id, status_page_id: status_page_config[:status_pages].first[:id], maintenance_id: sp_maintenance_id, id: Faker::Number.number(digits: 1), maintenance_update: incident_update_update_params })
          expect(response).to have_http_status(:ok)
        end

        it 'calls ProxyService with correct params' do
          maintenance_update_id = Faker::Number.number(digits: 2)
          expect_any_instance_of(StatusPage::ProxyService).to receive(:initialize).with(anything, StatusPage::Constants::ENDPOINTS[:maintenance_updates][:member] % { maintenance_id: sp_maintenance_id, id: maintenance_update_id }, :PUT, { host: status_page_config[:status_pages].first[:domain], run_as_user: @agent.id })
          put :update, construct_params({ change_id: change.display_id, status_page_id: status_page_config[:status_pages].first[:id], maintenance_id: sp_maintenance_id, id: maintenance_update_id, maintenance_update: incident_update_update_params })
          expect(response).to have_http_status(:ok)
        end
      end

      context 'for private API' do
        include_context 'update valid scenarios'
      end

      context 'for public API' do
        before { stub_public_api }

        include_context 'update valid scenarios'
      end
    end

    describe 'privileges' do
      context 'invalid scenarios' do
        context 'when user does not have upsert_change_status_page_maintenances privilege' do
          it 'returns 403' do
            test_role = create_role(privilege_list: %w[view_changes])
            ws_info = {
              workspace_info: [
                { workspace_id: change.workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2 }] }
              ]
            }
            user = add_test_esm_agent(@account, ws_info)
            login_as(user)
            put :update, construct_params({ change_id: change.display_id, status_page_id: status_page_config[:status_pages].first[:id], maintenance_id: Faker::Number.number(digits: 1), id: Faker::Number.number(digits: 1), maintenance_update: incident_update_update_params })
            expect(response).to have_http_status(:forbidden)
          end
        end

        context 'when change is assigned to a group' do
          let(:change) { create_change({}, group1) }
          let(:group1) { create_group(@account, workspace_id: Workspace.primary_workspace) }
          context 'when agent has upsert_change_status_page_maintenances privilege' do
            context 'when agent is not part of the group' do
              it 'returns 403' do
                test_role = create_role(privilege_list: %w[view_changes upsert_change_status_page_maintenances])
                group = create_group(@account, workspace_id: change.workspace.display_id)
                ws_info = {
                  workspace_info: [
                    { workspace_id: change.workspace.display_id, observer_of: [], member_of: [group.id], roles: [{ role_id: test_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['member_groups'], role_type: 2 }] }
                  ]
                }
                user = add_test_esm_agent(@account, ws_info)
                login_as(user)
                put :update, construct_params({ change_id: change.display_id, status_page_id: status_page_config[:status_pages].first[:id], maintenance_id: Faker::Number.number(digits: 1), id: Faker::Number.number(digits: 1), maintenance_update: incident_update_update_params })
                expect(response).to have_http_status(:forbidden)
              end
            end
          end
        end

        context 'when change is assigned to an agent' do
          let(:agent) { add_test_esm_agent(@account) }
          let(:change) { create_change({ owner_id: agent.id }) }
          context 'when agent has upsert_change_status_page_maintenances privilege' do
            context 'when agent is not the assigned agent' do
              it 'returns 403' do
                test_role = create_role(privilege_list: %w[view_changes upsert_change_status_page_maintenances])
                ws_info = {
                  workspace_info: [
                    { workspace_id: change.workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['assigned_items'], role_type: 2 }] }
                  ]
                }
                user = add_test_esm_agent(@account, ws_info)
                login_as(user)
                put :update, construct_params({ change_id: change.display_id, status_page_id: status_page_config[:status_pages].first[:id], maintenance_id: Faker::Number.number(digits: 1), id: Faker::Number.number(digits: 1), maintenance_update: incident_update_update_params })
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
            allow_any_instance_of(FsApi::Auth::FidOauthAuthenticator).to receive(:path).and_return('/changes/[id]/status/pages/[id]/maintenances/[id]/updates/[id]')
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
            it 'returns 403' do
              put :update, construct_params({ change_id: change.display_id, status_page_id: status_page_config[:status_pages].first[:id], maintenance_id: Faker::Number.number(digits: 1), id: Faker::Number.number(digits: 1), maintenance_update: incident_update_update_params })
              expect(response).to have_http_status(:forbidden)
            end
          end
        end
      end

      context 'valid scenarios' do
        let(:sp_maintenance_id) { Faker::Number.number(digits: 1).to_i }
        let(:maintenance_window) { create_change_window(workspace_id: Workspace.primary_workspace_display_id, status_page_ref_id: sp_maintenance_id) }
        let(:stub_response)  do
          incident_update_show_response.tap do |response|
            response[:maintenance_update] = response.delete(:incident_update)
          end
        end
        let!(:module_mapping) do
          create_module_mapping(
            source: maintenance_window,
            status_page_id: status_page_config[:status_pages].first[:id],
            disruption_id: sp_maintenance_id
          )
        end

        before do
          allow_any_instance_of(StatusPage::ProxyService).to receive(:perform).and_return(double(body: stub_response.to_json, code: 200))
          change.update(change_window: maintenance_window)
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
            put :update, construct_params({ change_id: change.display_id, status_page_id: status_page_config[:status_pages].first[:id], maintenance_id: sp_maintenance_id, id: Faker::Number.number(digits: 1), maintenance_update: incident_update_update_params })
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
                put :update, construct_params({ change_id: change.display_id, status_page_id: status_page_config[:status_pages].first[:id], maintenance_id: sp_maintenance_id, id: Faker::Number.number(digits: 1), maintenance_update: incident_update_update_params })
                expect(response).to have_http_status(:ok)
              end
            end
          end
        end

        context 'when change is assigned to an agent' do
          context 'when agent has upsert_change_status_page_maintenances privilege' do

            context 'when agent is the assigned agent' do
              it 'returns 200' do
                test_role = create_role(privilege_list: %w[view_changes upsert_change_status_page_maintenances])
                ws_info = {
                  workspace_info: [
                    { workspace_id: change.workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2 }] }
                  ]
                }
                user = add_test_esm_agent(@account, ws_info)
                change.update(owner_id: user.id)
                login_as(user)
                put :update, construct_params({ change_id: change.display_id, status_page_id: status_page_config[:status_pages].first[:id], maintenance_id: sp_maintenance_id, id: Faker::Number.number(digits: 1), maintenance_update: incident_update_update_params })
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
            allow_any_instance_of(FsApi::Auth::FidOauthAuthenticator).to receive(:path).and_return('/changes/[id]/status/pages/[id]/maintenances/[id]/updates/[id]')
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
            it 'returns 200' do
              put :update, construct_params({ change_id: change.display_id, status_page_id: status_page_config[:status_pages].first[:id], maintenance_id: sp_maintenance_id, id: Faker::Number.number(digits: 1), maintenance_update: incident_update_update_params })
              expect(response).to have_http_status(:ok)
            end
          end
        end
      end
    end
  end
end
