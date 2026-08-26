# frozen_string_literal: true

require_relative '../../../spec_helper'
require_relative '../../../helpers/status_page/incident_updates_helper'
require_relative '../../../helpers/status_page/module_mappings_helper'

RSpec.describe StatusPage::IncidentUpdatesController, type: :controller, v2_controller: true do
  routes { StatusPage::Engine.routes }

  include UsersHelper
  include GroupHelper
  include RolesHelper
  include WorkspaceHelper
  include WorkspacesHelper
  include ControllerTestHelper
  include TicketHelper
  include StatusPage::ConfigsHelper
  include StatusPage::IncidentUpdatesHelper
  include StatusPage::ModuleMappingsHelper
  include JwtTestHelper

  before do
    setup
    stub_private_api
    allow(Account).to receive(:current).and_return(@account)
  end

  let(:ticket) { create_ticket }
  let(:status_page_config) { save_status_page_config.config }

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

  describe '#update' do
    context 'invalid scenarios' do
      context 'when ticket_id is invalid' do
        it 'should return 404' do
          put :update, construct_params({ ticket_id: Faker::Number.number(digits: 3), status_page_id: Faker::Number.number(digits: 3), incident_id: Faker::Number.number(digits: 3), id: Faker::Number.number(digits: 3), incident_update: incident_update_update_params })
          expect(response).to have_http_status(:not_found)
        end
      end

      context 'when status_page_id is invalid' do
        before { status_page_config }

        it 'should return 404' do
          put :update, construct_params({ ticket_id: ticket.display_id, status_page_id: Faker::Number.number(digits: 3), incident_id: Faker::Number.number(digits: 3), id: Faker::Number.number(digits: 3), incident_update: incident_update_update_params })
          expect(response).to have_http_status(:not_found)
        end
      end

      context 'when incident_id is invalid' do
        it 'should return 404' do
          put :update, construct_params({ ticket_id: ticket.display_id, status_page_id: Faker::Number.number(digits: 3), incident_id: Faker::Number.number(digits: 3), id: Faker::Number.number(digits: 3), incident_update: incident_update_update_params })
          expect(response).to have_http_status(:not_found)
        end
      end

      context 'when status page feature is not enabled' do
        before { @account.features.status_page.destroy! }

        it 'should return 403' do
          put :update, construct_params({ ticket_id: ticket.display_id, status_page_id: Faker::Number.number(digits: 3), incident_id: Faker::Number.number(digits: 3), id: Faker::Number.number(digits: 3), incident_update: incident_update_update_params })
          expect(response).to have_http_status(:forbidden)
        end
      end

      context 'when status_page_config is absent for current workspace' do
        it 'should return 404' do
          put :update, construct_params({ ticket_id: ticket.display_id, status_page_id: Faker::Number.number(digits: 3), incident_id: Faker::Number.number(digits: 3), id: Faker::Number.number(digits: 3), incident_update: incident_update_update_params })
          expect(response).to have_http_status(:not_found)
        end
      end

      context 'when status_page_ref_id is not present in the incident' do
        it 'renders 404' do
          put :update, construct_params({ ticket_id: ticket.display_id, status_page_id: status_page_config[:status_pages].first[:id], incident_id: Faker::Number.number(digits: 3), id: Faker::Number.number(digits: 3), incident_update: incident_update_update_params })
          expect(response).to have_http_status(:not_found)
        end
      end

      context 'when incident status_page_ref_id is not equal to incident_id' do
        before do
          create_module_mapping(
            source: ticket,
            status_page_id: status_page_config[:status_pages].first[:id],
            disruption_id: Faker::Number.number(digits: 1)
          )
        end

        it 'renders 404' do
          put :update, construct_params({ ticket_id: ticket.display_id, status_page_id: status_page_config[:status_pages].first[:id], incident_id: Faker::Number.number(digits: 3), id: Faker::Number.number(digits: 3), incident_update: incident_update_update_params })
          expect(response).to have_http_status(:not_found)
        end
      end

      context 'when itom_sp_asm is disabled' do
        let(:sp_incident_id) { Faker::Number.number(digits: 1).to_i }
        let(:incident_update_id) { Faker::Number.number(digits: 1).to_i }
        let!(:module_mapping) do
          create_module_mapping(
            source: ticket,
            status_page_id: status_page_config[:status_pages].first[:id],
            disruption_id: sp_incident_id
          )
        end

        before do
          allow(@account).to receive(:itom_sp_asm?).and_return(false)
          ticket.update!(status_page_ref_id: sp_incident_id)
        end

        it 'rejects unpermitted notify_channels and visibility params' do
          params = incident_update_update_params.merge(
            'notify_channels' => [1],
            'visibility' => 1
          )
          put :update, construct_params({ ticket_id: ticket.display_id, status_page_id: status_page_config[:status_pages].first[:id], incident_id: sp_incident_id, id: incident_update_id, incident_update: params })
          expect(response).to have_http_status(:bad_request)
          errors = JSON.parse(response.body)['errors']
          expect(errors).to contain_exactly(
            a_hash_including('field' => 'notify_channels', 'code' => 'invalid_field'),
            a_hash_including('field' => 'visibility', 'code' => 'invalid_field')
          )
        end
      end

      context 'when notify_channels is passed on update and when itom_sp_asm is enabled' do
        let(:sp_incident_id) { Faker::Number.number(digits: 1).to_i }
        let(:incident_update_id) { Faker::Number.number(digits: 1).to_i }
        let!(:module_mapping) do
          create_module_mapping(
            source: ticket,
            status_page_id: status_page_config[:status_pages].first[:id],
            disruption_id: sp_incident_id
          )
        end

        before do
          # notify_channels is only permitted for create, not update
          allow(@account).to receive(:itom_sp_asm?).and_return(true)
          ticket.update!(status_page_ref_id: sp_incident_id)
        end

        it 'rejects notify_channels' do
          params = incident_update_update_params.merge('notify_channels' => [1])
          put :update, construct_params({ ticket_id: ticket.display_id, status_page_id: status_page_config[:status_pages].first[:id], incident_id: sp_incident_id, id: incident_update_id, incident_update: params })
          expect(response).to have_http_status(:bad_request)
          expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('notify_channels', :invalid_field)])
        end
      end

      context 'for public API' do
        let(:sp_incident_id) { Faker::Number.number(digits: 1).to_i }
        let(:incident_update_id) { Faker::Number.number(digits: 1).to_i }
        let!(:module_mapping) do
          create_module_mapping(
            source: ticket,
            status_page_id: status_page_config[:status_pages].first[:id],
            disruption_id: sp_incident_id
          )
        end

        before do
          stub_public_api
          @account.make_current
          ticket.update!(status_page_ref_id: sp_incident_id)
        end

        context 'when notify_channels and visibility are passed while itom_sp_asm is enabled' do
          before { allow(@account).to receive(:itom_sp_asm?).and_return(true) }

          it 'should return 400' do
            params = incident_update_update_params.merge(
              'notify_channels' => [1],
              'visibility' => 1
            )
            put :update, construct_params({ ticket_id: ticket.display_id, status_page_id: status_page_config[:status_pages].first[:id], incident_id: sp_incident_id, id: incident_update_id, incident_update: params })
            expect(response).to have_http_status(:bad_request)
            errors = JSON.parse(response.body)['errors']
            expect(errors).to contain_exactly(
              a_hash_including('field' => 'notify_channels', 'code' => 'invalid_field'),
              a_hash_including('field' => 'visibility', 'code' => 'invalid_field')
            )
          end
        end

        it 'fails with 400 when resolution_note param is passed' do
          update_params = {
            "message": Faker::Lorem.sentence,
            "resolution_note": true
          }

          put :update, construct_params({
                                          ticket_id: ticket.display_id,
                                          status_page_id: status_page_config[:status_pages].first[:id],
                                          incident_id: sp_incident_id,
                                          id: incident_update_id,
                                          incident_update: update_params
                                        })
          expect(response).to have_http_status(:bad_request)
        end
      end
    end

    context 'valid scenarios' do
      let(:sp_incident_id) { Faker::Number.number(digits: 1).to_i }
      let(:incident_update_id) { Faker::Number.number(digits: 1).to_i }
      let!(:module_mapping) do
        create_module_mapping(
          source: ticket,
          status_page_id: status_page_config[:status_pages].first[:id],
          disruption_id: sp_incident_id
        )
      end

      before do
        ticket.update!(status_page_ref_id: sp_incident_id)
        allow_any_instance_of(StatusPage::ProxyService).to receive(:perform).and_return(double(body: incident_update_show_response.to_json, code: 200))
      end

      context 'resolution_note feature' do
        before do
          @account.make_current
        end

        it 'succeeds when resolution_note param is passed' do
          update_params = {
            "message": Faker::Lorem.sentence,
            "resolution_note": true
          }

          put :update, construct_params({
                                          ticket_id: ticket.display_id,
                                          status_page_id: status_page_config[:status_pages].first[:id],
                                          incident_id: sp_incident_id,
                                          id: incident_update_id,
                                          incident_update: update_params
                                        })
          expect(response).to have_http_status(:ok)
        end

        it 'succeeds when resolution_note param is not passed' do
          update_params = {
            "message": Faker::Lorem.sentence
          }

          put :update, construct_params({
                                          ticket_id: ticket.display_id,
                                          status_page_id: status_page_config[:status_pages].first[:id],
                                          incident_id: sp_incident_id,
                                          id: incident_update_id,
                                          incident_update: update_params
                                        })
          expect(response).to have_http_status(:ok)
        end
      end

      it 'forwards visibility to the proxy when itom_sp_asm is enabled' do
        allow(@account).to receive(:itom_sp_asm?).and_return(true)
        params = incident_update_update_params.merge('visibility' => 1)
        expect_any_instance_of(StatusPage::ProxyService).to receive(:initialize).with(
          satisfy { |payload| payload.to_h.stringify_keys['visibility'] == 1 },
          StatusPage::Constants::ENDPOINTS[:incident_updates][:member] % { incident_id: sp_incident_id, id: incident_update_id },
          :PUT,
          { host: status_page_config[:status_pages].first[:domain], run_as_user: @agent.id }
        ).and_call_original
        put :update, construct_params({ ticket_id: ticket.display_id, status_page_id: status_page_config[:status_pages].first[:id], incident_id: sp_incident_id, id: incident_update_id, incident_update: params })
        expect(response).to have_http_status(:ok)
      end

      shared_context 'update valid cases' do
        it 'should return 200' do
          put :update, construct_params({ ticket_id: ticket.display_id, status_page_id: status_page_config[:status_pages].first[:id], incident_id: sp_incident_id, id: Faker::Number.number(digits: 1), incident_update: incident_update_update_params })
          expect(response).to have_http_status(:ok)
        end

        it 'calls the proxy service with correct params' do
          expect_any_instance_of(StatusPage::ProxyService).to receive(:initialize).with(anything, StatusPage::Constants::ENDPOINTS[:incident_updates][:member] % { incident_id: sp_incident_id, id: incident_update_id }, :PUT, { host: status_page_config[:status_pages].first[:domain], run_as_user: @agent.id }).and_call_original
          put :update, construct_params({ ticket_id: ticket.display_id, status_page_id: status_page_config[:status_pages].first[:id], incident_id: sp_incident_id, id: incident_update_id, incident_update: incident_update_update_params })
          expect(response).to have_http_status(:ok)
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
            put :update, construct_params({ ticket_id: ticket.display_id, status_page_id: Faker::Number.number(digits: 3), incident_id: Faker::Number.number(digits: 3), id: Faker::Number.number(digits: 3), incident_update: incident_update_update_params })
            expect(response).to have_http_status(:forbidden)
          end
        end

        context 'when ticket is assigned to a group' do
          context 'when agent has manage_status_page_incidents privilege with group scope' do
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
                put :update, construct_params({ ticket_id: ticket.display_id, status_page_id: status_page_config[:status_pages].first[:id], incident_id: Faker::Number.number(digits: 3), id: Faker::Number.number(digits: 3), incident_update: incident_update_update_params })
                expect(response).to have_http_status(:forbidden)
              end
            end
          end
        end

        context 'when ticket is assigned to an agent' do
          context 'when agent has manage_status_page_incidents privilege with assigned scope' do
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
                put :update, construct_params({ ticket_id: ticket.display_id, status_page_id: status_page_config[:status_pages].first[:id], incident_id: Faker::Number.number(digits: 3), id: Faker::Number.number(digits: 3), incident_update: incident_update_update_params })
                expect(response).to have_http_status(:forbidden)
              end
            end
          end
        end

        context 'OAuth cases' do
          before do
            stub_public_api
            setup_org_v2
            setup_user_in_freshid
            BaseRedis.set_key(Redis::RedisKeys::FID_OAUTH_SUPPORT, true)
            allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
            allow_any_instance_of(FsApi::Auth::FidOauthAuthenticator).to receive(:path).and_return('/tickets/[id]/status/pages/[id]/incidents/[id]/updates/[id]')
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
               'scope': %w[freshservice.statuspage.incidents.view],
               'sub': freshid_user_id
             }.transform_keys(&:to_s)]
          end

          context 'when user does not have freshservice.statuspage.incidents.publish scope' do
            it 'should return 403' do
              put :update, construct_params({ ticket_id: ticket.display_id, status_page_id: status_page_config[:status_pages].first[:id], incident_id: Faker::Number.number(digits: 1), id: Faker::Number.number(digits: 1), incident_update: incident_update_update_params })
              expect(response).to have_http_status(:forbidden)
            end
          end
        end
      end

      context 'valid scenarios' do
        let(:sp_incident_id) { Faker::Number.number(digits: 1).to_i }
        let!(:module_mapping) do
          create_module_mapping(
            source: ticket,
            status_page_id: status_page_config[:status_pages].first[:id],
            disruption_id: sp_incident_id
          )
        end

        before do
          ticket.update!(status_page_ref_id: sp_incident_id)
          allow_any_instance_of(StatusPage::ProxyService).to receive(:perform).and_return(double(body: incident_update_show_response.to_json, code: 200))
        end

        context 'when user has manage_status_page_incidents privilege' do
          it 'should return 200' do
            test_role = create_role(privilege_list: %w[manage_tickets manage_status_page_incidents])
            ws_info = {
              workspace_info: [
                { workspace_id: ticket.workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2 }] }
              ]
            }
            user = add_test_esm_agent(@account, ws_info)
            login_as(user)
            put :update, construct_params({ ticket_id: ticket.display_id, status_page_id: status_page_config[:status_pages].first[:id], incident_id: sp_incident_id, id: Faker::Number.number(digits: 1), incident_update: incident_update_update_params })
            expect(response).to have_http_status(:ok)
          end
        end

        context 'when ticket is assigned to a group' do
          context 'when user has manage_status_page_incidents privilege with group scope' do
            context 'when agent is part of the group' do
              let!(:ticket) { create_ticket({}, group) }
              let(:group) { create_group(@account) }

              it 'should return 200' do
                test_role = create_role(privilege_list: %w[manage_tickets manage_status_page_incidents])
                ws_info = {
                  workspace_info: [
                    { workspace_id: ticket.workspace.display_id, observer_of: [], member_of: [group.id], roles: [{ role_id: test_role.id, role_type: 2, scope: User::SCOPE_MAPPING_BY_TOKEN['member_groups'] }] }
                  ]
                }
                user = add_test_esm_agent(@account, ws_info)
                login_as(user)
                put :update, construct_params({ ticket_id: ticket.display_id, status_page_id: status_page_config[:status_pages].first[:id], incident_id: sp_incident_id, id: Faker::Number.number(digits: 1), incident_update: incident_update_update_params })
                expect(response).to have_http_status(:ok)
              end
            end
          end
        end

        context 'OAuth cases' do
          before do
            stub_public_api
            setup_org_v2
            setup_user_in_freshid
            BaseRedis.set_key(Redis::RedisKeys::FID_OAUTH_SUPPORT, true)
            allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
            allow_any_instance_of(FsApi::Auth::FidOauthAuthenticator).to receive(:path).and_return('/tickets/[id]/status/pages/[id]/incidents/[id]/updates/[id]')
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
               'scope': %w[freshservice.statuspage.incidents.publish],
               'sub': freshid_user_id
             }.transform_keys(&:to_s)]
          end

          context 'when user has freshservice.statuspage.incidents.publish scope' do
            it 'should return 200' do
              put :update, construct_params({ ticket_id: ticket.display_id, status_page_id: status_page_config[:status_pages].first[:id], incident_id: sp_incident_id, id: Faker::Number.number(digits: 1), incident_update: incident_update_update_params })
              expect(response).to have_http_status(:ok)
            end
          end
        end
      end
    end
  end
end
