# frozen_string_literal: true

require_relative '../../../spec_helper'
require Rails.root.join('components/change/spec/helpers/change/change_window_test_helper.rb')
require_relative '../../../helpers/status_page/maintenances_helper'
require_relative '../../../helpers/status_page/module_mappings_helper'

RSpec.describe StatusPage::MaintenanceWindow::MaintenancesController, type: :controller, v2_controller: true do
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
  include JwtTestHelper

  # ConfigsHelper uses rand(1..100) for status page ids. Single-digit Faker ids collide ~10% of the time;
  # then before_actions pass and #create calls params.require(:maintenance), which rejects {} as blank.
  let(:absent_status_page_id) { 999_999 }
  let(:absent_maintenance_window_id) { 999_998 }
  let(:minimal_maintenance_params) { { title: 'spec-placeholder' } }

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

  let(:maintenance_window) { create_change_window(workspace_id: Workspace.primary_workspace_display_id) }
  let(:status_page_config) { save_status_page_config.config }

  describe '#show'  do
    context 'invalid scenarios' do
      context 'when maintenance window is not found' do
        it 'returns 404' do
          get :show, construct_params({ maintenance_window_id: Faker::Number.number(digits: 1), status_page_id: Faker::Number.number(digits: 1), id: Faker::Number.number(digits: 1) })
          expect(response).to have_http_status(:not_found)
        end
      end

      context 'when status page config is not found' do
        it 'returns 404' do
          get :show, construct_params({ maintenance_window_id: maintenance_window.id, status_page_id: Faker::Number.number(digits: 1), id: Faker::Number.number(digits: 1) })
          expect(response).to have_http_status(:not_found)
        end
      end

      context 'when status page feature is not enabled' do
        before { @account.features.status_page.destroy }

        it 'returns 403' do
          get :show, construct_params({ maintenance_window_id: maintenance_window.id, status_page_id: Faker::Number.number(digits: 1), id: Faker::Number.number(digits: 1) })
          expect(response).to have_http_status(:forbidden)
        end
      end

      context 'when status_page_id is not present in status_page_config' do
        before { save_status_page_config }

        it 'responds with not found' do
          get :show, construct_params({ maintenance_window_id: maintenance_window.id, status_page_id: Faker::Number.number(digits: 1), id: Faker::Number.number(digits: 1) })
          expect(response).to have_http_status(:not_found)
        end
      end

      context 'when status_page_ref_id is not present in maintenance window' do
        it 'renders 404' do
          get :show, construct_params({ maintenance_window_id: maintenance_window.id, status_page_id: status_page_config[:status_pages].first[:id], maintenance_id: Faker::Number.number(digits: 1), id: Faker::Number.number(digits: 1) })
          expect(response).to have_http_status(:not_found)
        end
      end

      context 'when maintenance id for this status page is not equal to maintenance_id passed in the request' do
        before do
          create_module_mapping(
            source: maintenance_window,
            status_page_id: status_page_config[:status_pages].first[:id],
            disruption_id: Faker::Number.number(digits: 1)
          )
        end

        it 'renders 404' do
          get :show, construct_params({ maintenance_window_id: maintenance_window.id, status_page_id: status_page_config[:status_pages].first[:id], maintenance_id: Faker::Number.number(digits: 2), id: Faker::Number.number(digits: 3) })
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

      before { allow_any_instance_of(StatusPage::ProxyService).to receive(:perform).and_return(double(code: 200, body: mw_response.to_json)) }

      shared_context 'valid show cases' do
        it 'returns maintenance' do
          get :show, construct_params({ maintenance_window_id: maintenance_window.id, status_page_id: status_page_config[:status_pages].first[:id], id: sp_maintenance_id })
          expect(response).to have_http_status(:ok)
          expect(response.body).to eq(mw_response.to_json)
        end

        it 'calls ProxyService with correct params' do
          expect_any_instance_of(StatusPage::ProxyService).to receive(:initialize).with(nil, StatusPage::Constants::ENDPOINTS[:maintenances][:member] % { id: sp_maintenance_id }, :GET, { host: status_page_config[:status_pages].first[:domain] })
          get :show, construct_params({ maintenance_window_id: maintenance_window.id, status_page_id: status_page_config[:status_pages].first[:id], id: sp_maintenance_id })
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

    describe 'privileges' do
      context 'invalid scenarios' do
        context 'when user does not have manage_change_lifecycle privilege' do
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
            get :show, construct_params({ maintenance_window_id: maintenance_window.id, status_page_id: status_page_config[:status_pages].first[:id], id: Faker::Number.number(digits: 1).to_i })
            expect(response).to have_http_status(:forbidden)
          end
        end

        context 'OAuth cases' do
          before do
            stub_public_api
            setup_org_v2
            setup_user_in_freshid
            BaseRedis.set_key(Redis::RedisKeys::FID_OAUTH_SUPPORT, true)
            allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
            allow_any_instance_of(FsApi::Auth::FidOauthAuthenticator).to receive(:path).and_return('/maintenance-windows/[id]/status/pages/[id]/maintenances/[id]')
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
            it 'should return 403' do
              get :show, construct_params({ maintenance_window_id: maintenance_window.id, status_page_id: status_page_config[:status_pages].first[:id], id: Faker::Number.number(digits: 1) })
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

        before { allow_any_instance_of(StatusPage::ProxyService).to receive(:perform).and_return(double(code: 200, body: mw_response.to_json)) }

        context 'when user has manage_change_lifecycle privilege' do
          it 'should return 200' do
            test_role = create_role(privilege_list: %w[manage_change_lifecycle], role_type: 1)
            ws_info = {
              workspace_info: [
                { workspace_id: maintenance_window.workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 1 }] }
              ],
              role: test_role.id
            }
            user = add_test_esm_agent(@account, ws_info)
            login_as(user)
            get :show, construct_params({ maintenance_window_id: maintenance_window.id, status_page_id: status_page_config[:status_pages].first[:id], id: sp_maintenance_id })
            expect(response).to have_http_status(:ok)
          end
        end

        context 'OAuth cases' do
          before do
            stub_public_api
            setup_org_v2
            setup_user_in_freshid
            BaseRedis.set_key(Redis::RedisKeys::FID_OAUTH_SUPPORT, true)
            allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
            allow_any_instance_of(FsApi::Auth::FidOauthAuthenticator).to receive(:path).and_return('/maintenance-windows/[id]/status/pages/[id]/maintenances/[id]')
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
            it 'should return 200' do
              get :show, construct_params({ maintenance_window_id: maintenance_window.id, status_page_id: status_page_config[:status_pages].first[:id], id: sp_maintenance_id })
              expect(response).to have_http_status(:ok)
            end
          end
        end
      end
    end
  end

  describe '#create' do
    context 'invalid scenarios' do
      context 'when status page config is not found' do
        it 'returns 404' do
          post :create, construct_params({ maintenance_window_id: maintenance_window.id, status_page_id: absent_status_page_id, maintenance: minimal_maintenance_params })
          expect(response).to have_http_status(:not_found)
        end
      end

      context 'when status page feature is not enabled' do
        before { @account.features.status_page.destroy }

        it 'returns 403' do
          post :create, construct_params({ maintenance_window_id: maintenance_window.id, status_page_id: absent_status_page_id, maintenance: minimal_maintenance_params })
          expect(response).to have_http_status(:forbidden)
        end
      end

      context 'when status_page_id is not present in status_page_config' do
        before { save_status_page_config }

        it 'responds with not found' do
          post :create, construct_params({ maintenance_window_id: maintenance_window.id, status_page_id: absent_status_page_id, maintenance: minimal_maintenance_params })
          expect(response).to have_http_status(:not_found)
        end
      end

      context 'when maintenance window is not found' do
        it 'returns 404' do
          post :create, construct_params({ maintenance_window_id: absent_maintenance_window_id, status_page_id: absent_status_page_id, maintenance: minimal_maintenance_params })
          expect(response).to have_http_status(:not_found)
        end
      end

      context 'when unpermitted params are passed' do
        let(:params) do
          maintenance_create_params.tap do |params|
            params[:external_display_id] = Faker::Number.number(digits: 2).to_i
          end
        end

        it 'should return 400' do
          post :create, construct_params({ maintenance_window_id: maintenance_window.id, status_page_id: status_page_config[:status_pages].first[:id], maintenance: params })
          expect(response).to have_http_status(:bad_request)
          expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('external_display_id', :invalid_field)])
        end
      end

      context 'for private API' do
        context 'when impacted services is not an array' do
          it 'should return 400' do
            params = maintenance_create_params
            params[:impacted_services] = Faker::Lorem.word
            post :create, construct_params({ maintenance_window_id: maintenance_window.id, status_page_id: status_page_config[:status_pages].first[:id], maintenance: params })
            expect(response).to have_http_status(:bad_request)
            expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('impacted_services', :invalid_field)])
          end
        end
      end

      context 'for public API' do
        before do
          stub_public_api
        end

        after do
          stub_private_api
        end

        context 'when impacted services is not an array of hash with ID & status as keys' do
          it 'should return 400' do
            params = maintenance_create_params
            params[:impacted_services] = Faker::Lorem.word
            post :create, construct_params({ maintenance_window_id: maintenance_window.id, status_page_id: status_page_config[:status_pages].first[:id], maintenance: params })
            expect(response).to have_http_status(:bad_request)
            expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('impacted_services', :invalid_field)])
          end
        end

        context 'when impacted services contains invalid keys' do
          it 'should return 400' do
            params = maintenance_create_params
            params[:impacted_services] = [{ id: Faker::Number.number(digits: 3).to_i, status: 5, invalid_key: Faker::Lorem.word }]
            post :create, construct_params({ maintenance_window_id: maintenance_window.id, status_page_id: status_page_config[:status_pages].first[:id], maintenance: params })
            expect(response).to have_http_status(:bad_request)
            expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('invalid_key', :invalid_field)])
          end
        end
      end

      context 'when invalid params are passed' do
        it 'should return 400' do
          post :create, construct_params({ maintenance_window_id: maintenance_window.id, status_page_id: status_page_config[:status_pages].first[:id], maintenance: { invalid_param: 'invalid' } })
          expect(response).to have_http_status(:bad_request)
          expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('invalid_param', :invalid_field)])
        end
      end

      context 'when response code is not 201' do
        let(:mw_response) { maintenance_response }

        before do
          maintenance_window
          allow_any_instance_of(RestClient::Exception).to(receive(:http_code).and_return(500))
          allow_any_instance_of(StatusPage::ProxyService).to receive(:perform).and_raise(RestClient::Exception)
        end

        it 'should return status code received from the microservice' do
          post :create, construct_params({ maintenance_window_id: maintenance_window.id, status_page_id: status_page_config[:status_pages].first[:id], maintenance: maintenance_create_params })
          expect(response).to have_http_status(:internal_server_error)
        end
      end
    end

    context 'valid scenarios' do
      let(:mw_response) { maintenance_response }

      before do
        allow_any_instance_of(StatusPage::ProxyService).to receive(:perform).and_return(double(code: 201, body: mw_response.to_json))
      end

      it 'succeeds when notify_channels param is passed and itom_sp_asm is enabled' do
        allow(@account).to receive(:itom_sp_asm?).and_return(true)
        params = maintenance_create_params.merge('notify_channels' => [1])
        expect_any_instance_of(StatusPage::ProxyService).to receive(:initialize).with(
          satisfy { |payload| payload.to_h.stringify_keys['notify_channels'] == [1] },
          StatusPage::Constants::ENDPOINTS[:maintenances][:collection],
          :POST,
          { host: status_page_config[:status_pages].first[:domain], run_as_user: @agent.id }
        ).and_return(double(code: 201, body: mw_response.to_json))
        post :create, construct_params({ maintenance_window_id: maintenance_window.id, status_page_id: status_page_config[:status_pages].first[:id], maintenance: params })
        expect(response).to have_http_status(:created)
      end

      shared_context 'valid create cases' do
        def location_path
          if Current.private_api?
            maintenance_window_status_page_maintenance_url(maintenance_window_id: maintenance_window.id, status_page_id: status_page_config[:status_pages].first[:id], id: mw_response[:maintenance][:id])
          else
            api_v2_maintenance_window_status_page_maintenance_url(maintenance_window_id: maintenance_window.id, status_page_id: status_page_config[:status_pages].first[:id], id: mw_response[:maintenance][:id])
          end
        end

        it 'calls ProxyService with correct params' do
          expect_any_instance_of(StatusPage::ProxyService).to receive(:initialize).with(anything, StatusPage::Constants::ENDPOINTS[:maintenances][:collection], :POST, { host: status_page_config[:status_pages].first[:domain], run_as_user: @agent.id })
          post :create, construct_params({ maintenance_window_id: maintenance_window.id, status_page_id: status_page_config[:status_pages].first[:id], maintenance: maintenance_create_params })
          expect(response).to have_http_status(:created)
        end

        it 'sets location header' do
          post :create, construct_params({ maintenance_window_id: maintenance_window.id, status_page_id: status_page_config[:status_pages].first[:id], maintenance: maintenance_create_params })
          expect(response).to have_http_status(:created)
          expect(response.body).to eq(mw_response.to_json)
          expect(response.headers['Location']).to eq(location_path)
        end
      end

      context 'for private api' do
        include_context 'valid create cases'

        it 'creates maintenance successfully' do
          post :create, construct_params({ maintenance_window_id: maintenance_window.id, status_page_id: status_page_config[:status_pages].first[:id], maintenance: maintenance_create_params })
          expect(response).to have_http_status(:created)
          expect(response.body).to eq(mw_response.to_json)
        end
      end

      context 'for public api' do
        before do
          stub_public_api
        end

        after do
          stub_private_api
        end

        include_context 'valid create cases'

        it 'creates maintenance successfully' do
          params = maintenance_create_params
          params[:impacted_services] = [{ id: Faker::Number.number(digits: 3).to_i, status: 5 }]
          post :create, construct_params({ maintenance_window_id: maintenance_window.id, status_page_id: status_page_config[:status_pages].first[:id], maintenance: maintenance_create_params })
          expect(response).to have_http_status(:created)
          expect(response.body).to eq(mw_response.to_json)
        end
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
            post :create, construct_params({ maintenance_window_id: maintenance_window.id, status_page_id: status_page_config[:status_pages].first[:id], maintenance: maintenance_create_params })
            expect(response).to have_http_status(:forbidden)
          end
        end

        context 'OAuth cases' do
          before do
            stub_public_api
            setup_org_v2
            setup_user_in_freshid
            BaseRedis.set_key(Redis::RedisKeys::FID_OAUTH_SUPPORT, true)
            allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
            allow_any_instance_of(FsApi::Auth::FidOauthAuthenticator).to receive(:path).and_return('/maintenance-windows/[id]/status/pages/[id]/maintenances')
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
              post :create, construct_params({ maintenance_window_id: maintenance_window.id, status_page_id: status_page_config[:status_pages].first[:id], maintenance: maintenance_create_params })
              expect(response).to have_http_status(:forbidden)
            end
          end
        end
      end

      context 'valid scenarios' do
        let(:mw_response) { maintenance_response }

        before { allow_any_instance_of(StatusPage::ProxyService).to receive(:perform).and_return(double(code: 201, body: mw_response.to_json)) }

        context 'when user has upsert_status_page_maintenances privilege' do
          it 'should return 201' do
            test_role = create_role(privilege_list: %w[upsert_status_page_maintenances])
            ws_info = {
              workspace_info: [
                { workspace_id: maintenance_window.workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2 }] }
              ]
            }
            user = add_test_esm_agent(@account, ws_info)
            login_as(user)
            post :create, construct_params({ maintenance_window_id: maintenance_window.id, status_page_id: status_page_config[:status_pages].first[:id], maintenance: maintenance_create_params })
            expect(response).to have_http_status(:created)
          end
        end

        context 'OAuth cases' do
          before do
            stub_public_api
            setup_org_v2
            setup_user_in_freshid
            BaseRedis.set_key(Redis::RedisKeys::FID_OAUTH_SUPPORT, true)
            allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
            allow_any_instance_of(FsApi::Auth::FidOauthAuthenticator).to receive(:path).and_return('/maintenance-windows/[id]/status/pages/[id]/maintenances')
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
            it 'should return 201' do
              post :create, construct_params({ maintenance_window_id: maintenance_window.id, status_page_id: status_page_config[:status_pages].first[:id], maintenance: maintenance_create_params })
              expect(response).to have_http_status(:created)
            end
          end
        end
      end
    end
  end

  describe '#update' do
    context 'invalid scenarios' do
      context 'when status page config is not found' do
        it 'returns 404' do
          put :update, construct_params({ maintenance_window_id: maintenance_window.id, status_page_id: Faker::Number.number(digits: 1), id: Faker::Number.number(digits: 1), maintenance: maintenance_update_params })
          expect(response).to have_http_status(:not_found)
        end
      end

      context 'when status page feature is not enabled' do
        before { @account.features.status_page.destroy }

        it 'returns 403' do
          put :update, construct_params({ maintenance_window_id: maintenance_window.id, status_page_id: Faker::Number.number(digits: 1), id: Faker::Number.number(digits: 1), maintenance: maintenance_update_params })
          expect(response).to have_http_status(:forbidden)
        end
      end

      context 'when status_page_id is not present in status_page_config' do
        before { save_status_page_config }

        it 'responds with not found' do
          put :update, construct_params({ maintenance_window_id: maintenance_window.id, status_page_id: Faker::Number.number(digits: 1), id: Faker::Number.number(digits: 1), maintenance: maintenance_update_params })
          expect(response).to have_http_status(:not_found)
        end
      end

      context 'when maintenance window is not found' do
        it 'returns 404' do
          put :update, construct_params({ maintenance_window_id: Faker::Number.number(digits: 1), status_page_id: Faker::Number.number(digits: 1), id: Faker::Number.number(digits: 1), maintenance: maintenance_update_params })
          expect(response).to have_http_status(:not_found)
        end
      end

      context 'when unpermitted params are passed' do
        let(:sp_maintenance_id) { Faker::Number.number(digits: 1).to_i }
        let(:maintenance_window) { create_change_window(workspace_id: Workspace.primary_workspace_display_id, status_page_ref_id: sp_maintenance_id) }
        let!(:module_mapping) do
          create_module_mapping(
            source: maintenance_window,
            status_page_id: status_page_config[:status_pages].first[:id],
            disruption_id: sp_maintenance_id
          )
        end

        it 'should return 400' do
          put :update, construct_params({ maintenance_window_id: maintenance_window.id, status_page_id: status_page_config[:status_pages].first[:id], id: sp_maintenance_id, maintenance: { invalid_param: 'invalid' } })
          expect(response).to have_http_status(:bad_request)
          expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('invalid_param', :invalid_field)])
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
          save_status_page_config
          allow(@account).to receive(:itom_sp_asm?).and_return(false)
        end

        it 'should return 400' do
          params = maintenance_update_params.merge('notify_channels' => [1])
          put :update, construct_params({ maintenance_window_id: maintenance_window.id, status_page_id: status_page_config[:status_pages].first[:id], id: sp_maintenance_id, maintenance: params })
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

        context 'when impacted services is not an array' do
          it 'should return 400' do
            params = maintenance_update_params
            params[:impacted_services] = Faker::Lorem.word
            put :update, construct_params({ maintenance_window_id: maintenance_window.id, status_page_id: status_page_config[:status_pages].first[:id], id: sp_maintenance_id, maintenance: params })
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
          stub_public_api
        end

        after do
          stub_private_api
        end

        context 'when impacted services is not an array of hash with ID & status as keys' do
          it 'should return 400' do
            params = maintenance_update_params
            params[:impacted_services] = Faker::Lorem.word
            put :update, construct_params({ maintenance_window_id: maintenance_window.id, status_page_id: status_page_config[:status_pages].first[:id], id: sp_maintenance_id, maintenance: params })
            expect(response).to have_http_status(:bad_request)
            expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('impacted_services', :invalid_field)])
          end
        end

        context 'when impacted services contains invalid keys' do
          it 'should return 400' do
            params = maintenance_update_params
            params[:impacted_services] = [{ id: Faker::Number.number(digits: 3).to_i, status: 5, invalid_key: Faker::Lorem.word }]
            put :update, construct_params({ maintenance_window_id: maintenance_window.id, status_page_id: status_page_config[:status_pages].first[:id], id: sp_maintenance_id, maintenance: params })
            expect(response).to have_http_status(:bad_request)
            expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('invalid_key', :invalid_field)])
          end
        end
      end

      context 'when status_page_ref_id is not present in maintenance window' do
        it 'renders 404' do
          put :update, construct_params({ maintenance_window_id: Faker::Number.number(digits: 1), status_page_id: status_page_config[:status_pages].first[:id], id: Faker::Number.number(digits: 1), maintenance: maintenance_update_params })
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
          put :update, construct_params({ maintenance_window_id: Faker::Number.number(digits: 1), status_page_id: status_page_config[:status_pages].first[:id], id: Faker::Number.number(digits: 1), maintenance: maintenance_update_params })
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

      before { allow_any_instance_of(StatusPage::ProxyService).to receive(:perform).and_return(double(code: 200, body: mw_response.to_json)) }

      it 'forwards notify_channels to the proxy when itom_sp_asm is enabled' do
        allow(@account).to receive(:itom_sp_asm?).and_return(true)
        params = maintenance_update_params.merge('notify_channels' => [1])
        expect_any_instance_of(StatusPage::ProxyService).to receive(:initialize).with(
          satisfy { |payload| payload.to_h.stringify_keys['notify_channels'] == [1] },
          StatusPage::Constants::ENDPOINTS[:maintenances][:member] % { id: sp_maintenance_id },
          :PUT,
          { host: status_page_config[:status_pages].first[:domain], run_as_user: @agent.id }
        ).and_return(double(code: 200, body: mw_response.to_json))
        put :update, construct_params({ maintenance_window_id: maintenance_window.id, status_page_id: status_page_config[:status_pages].first[:id], id: sp_maintenance_id, maintenance: params })
        expect(response).to have_http_status(:ok)
      end

      shared_context 'update valid cases' do
        it 'calls ProxyService with correct params' do
          expect_any_instance_of(StatusPage::ProxyService).to receive(:initialize).with(anything, StatusPage::Constants::ENDPOINTS[:maintenances][:member] % { id: sp_maintenance_id }, :PUT, { host: status_page_config[:status_pages].first[:domain], run_as_user: @agent.id })
          put :update, construct_params({ maintenance_window_id: maintenance_window.id, status_page_id: status_page_config[:status_pages].first[:id], id: sp_maintenance_id, maintenance: maintenance_update_params })
          expect(response).to have_http_status(:ok)
        end
      end

      context 'for private API' do
        include_context 'update valid cases'

        it 'updates maintenance successfully' do
          put :update, construct_params({ maintenance_window_id: maintenance_window.id, status_page_id: status_page_config[:status_pages].first[:id], id: sp_maintenance_id, maintenance: maintenance_update_params })
          expect(response).to have_http_status(:ok)
          expect(response.body).to eq(mw_response.to_json)
        end
      end

      context 'for public API' do
        before do
          stub_public_api
        end

        include_context 'update valid cases'

        it 'updates maintenance successfully' do
          params = maintenance_update_params
          params[:impacted_services] = [{ id: Faker::Number.number(digits: 3).to_i, status: 5 }]
          put :update, construct_params({ maintenance_window_id: maintenance_window.id, status_page_id: status_page_config[:status_pages].first[:id], id: sp_maintenance_id, maintenance: params })
          expect(response).to have_http_status(:ok)
          expect(response.body).to eq(mw_response.to_json)
        end
      end
    end

    describe 'privileges' do
      context 'invalid scenarios' do
        context 'when user does not have upsert_status_page_maintenances privilege' do
          it 'should return 403' do
            test_role = create_role(privilege_list: %w[manage_status_page_configuration], role_type: 1)
            ws_info = {
              workspace_info: [
                { workspace_id: maintenance_window.workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2 }] }
              ],
              role: test_role.id
            }
            user = add_test_esm_agent(@account, ws_info)
            login_as(user)
            put :update, construct_params({ maintenance_window_id: maintenance_window.id, status_page_id: status_page_config[:status_pages].first[:id], id: Faker::Number.number(digits: 1).to_i, maintenance: minimal_maintenance_params })
            expect(response).to have_http_status(:forbidden)
          end
        end

        context 'OAuth cases' do
          before do
            stub_public_api
            setup_org_v2
            setup_user_in_freshid
            BaseRedis.set_key(Redis::RedisKeys::FID_OAUTH_SUPPORT, true)
            allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
            allow_any_instance_of(FsApi::Auth::FidOauthAuthenticator).to receive(:path).and_return('/maintenance-windows/[id]/status/pages/[id]/maintenances/[id]')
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
              put :update, construct_params({ maintenance_window_id: maintenance_window.id, status_page_id: status_page_config[:status_pages].first[:id], id: Faker::Number.number(digits: 1).to_i, maintenance: minimal_maintenance_params })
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

        before { allow_any_instance_of(StatusPage::ProxyService).to receive(:perform).and_return(double(code: 200, body: mw_response.to_json)) }

        context 'when user has upsert_status_page_maintenances privilege' do
          it 'should return 200' do
            test_role = create_role(privilege_list: %w[upsert_status_page_maintenances])
            ws_info = {
              workspace_info: [
                { workspace_id: maintenance_window.workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2 }] }
              ]
            }
            user = add_test_esm_agent(@account, ws_info)
            login_as(user)
            put :update, construct_params({ maintenance_window_id: maintenance_window.id, status_page_id: status_page_config[:status_pages].first[:id], id: sp_maintenance_id, maintenance: maintenance_update_params })
            expect(response).to have_http_status(:ok)
          end
        end

        context 'OAuth cases' do
          before do
            stub_public_api
            setup_org_v2
            setup_user_in_freshid
            BaseRedis.set_key(Redis::RedisKeys::FID_OAUTH_SUPPORT, true)
            allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
            allow_any_instance_of(FsApi::Auth::FidOauthAuthenticator).to receive(:path).and_return('/maintenance-windows/[id]/status/pages/[id]/maintenances/[id]')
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
              put :update, construct_params({ maintenance_window_id: maintenance_window.id, status_page_id: status_page_config[:status_pages].first[:id], id: sp_maintenance_id, maintenance: maintenance_update_params })
              expect(response).to have_http_status(:ok)
            end
          end
        end
      end
    end
  end

  describe '#destroy' do
    context 'invalid scenarios' do
      context 'when status page config is not found' do
        it 'returns 404' do
          delete :destroy, construct_params({ maintenance_window_id: maintenance_window.id, status_page_id: Faker::Number.number(digits: 1), id: Faker::Number.number(digits: 1) })
          expect(response).to have_http_status(:not_found)
        end
      end

      context 'when status page feature is not enabled' do
        before { @account.features.status_page.destroy }

        it 'returns 403' do
          delete :destroy, construct_params({ maintenance_window_id: maintenance_window.id, status_page_id: Faker::Number.number(digits: 1), id: Faker::Number.number(digits: 1) })
          expect(response).to have_http_status(:forbidden)
        end
      end

      context 'when status_page_id is not present in status_page_config' do
        before { save_status_page_config }

        it 'responds with not found' do
          delete :destroy, construct_params({ maintenance_window_id: maintenance_window.id, status_page_id: Faker::Number.number(digits: 1), id: Faker::Number.number(digits: 1) })
          expect(response).to have_http_status(:not_found)
        end
      end

      context 'when maintenance window is not found' do
        it 'returns 404' do
          delete :destroy, construct_params({ maintenance_window_id: Faker::Number.number(digits: 1), status_page_id: Faker::Number.number(digits: 1), id: Faker::Number.number(digits: 1) })
          expect(response).to have_http_status(:not_found)
        end
      end

      context 'when response code is not 204' do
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
          allow_any_instance_of(RestClient::Exception).to(receive(:http_code).and_return(500))
          allow_any_instance_of(StatusPage::ProxyService).to receive(:perform).and_raise(RestClient::Exception)
        end

        it 'should return status code received from the microservice' do
          delete :destroy, construct_params({ maintenance_window_id: maintenance_window.id, status_page_id: status_page_config[:status_pages].first[:id], id: sp_maintenance_id })
          expect(response).to have_http_status(:internal_server_error)
        end
      end

      context 'when status_page_ref_id is not present in maintenance window' do
        it 'renders 404' do
          delete :destroy, construct_params({ maintenance_window_id: maintenance_window.id, status_page_id: status_page_config[:status_pages].first[:id], id: Faker::Number.number(digits: 1) })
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
          delete :destroy, construct_params({ maintenance_window_id: maintenance_window.id, status_page_id: status_page_config[:status_pages].first[:id], id: Faker::Number.number(digits: 2) })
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
        allow_any_instance_of(StatusPage::ProxyService).to receive(:perform).and_return(double(code: 204, body: mw_response.to_json))
      end

      shared_context 'delete valid cases' do
        it 'deletes maintenance successfully' do
          delete :destroy, construct_params({ maintenance_window_id: maintenance_window.id, status_page_id: status_page_config[:status_pages].first[:id], id: sp_maintenance_id })
          expect(response).to have_http_status(:no_content)
        end

        it 'calls ProxyService with correct params' do
          expect_any_instance_of(StatusPage::ProxyService).to receive(:initialize).with(nil, StatusPage::Constants::ENDPOINTS[:maintenances][:member] % { id: sp_maintenance_id }, :DELETE, { host: status_page_config[:status_pages].first[:domain], run_as_user: @agent.id })
          delete :destroy, construct_params({ maintenance_window_id: maintenance_window.id, status_page_id: status_page_config[:status_pages].first[:id], id: sp_maintenance_id })
          expect(response).to have_http_status(:no_content)
        end

        it 'updates the status_page_ref_id in the maintenance window successfully' do
          delete :destroy, construct_params({ maintenance_window_id: maintenance_window.id, status_page_id: status_page_config[:status_pages].first[:id], id: sp_maintenance_id })
          expect(response).to have_http_status(:no_content)
          expect(maintenance_window.reload.status_page_ref_id).to be_nil
          expect(StatusPage::ModuleMapping.exists?(module_mapping.id)).to be_falsey
        end
      end

      context 'for private api' do
        include_context 'delete valid cases'
      end

      context 'for public api' do
        before do
          stub_public_api
        end

        include_context 'delete valid cases'
      end
    end

    describe 'privileges' do
      context 'invalid scenarios' do
        context 'when user does not have delete_status_page_maintenances privilege' do
          it 'should return 403' do
            test_role = create_role(privilege_list: %w[manage_status_page_configuration], role_type: 1)
            ws_info = {
              workspace_info: [
                { workspace_id: maintenance_window.workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2 }] }
              ],
              role: test_role.id
            }
            user = add_test_esm_agent(@account, ws_info)
            login_as(user)
            delete :destroy, construct_params({ maintenance_window_id: maintenance_window.id, status_page_id: status_page_config[:status_pages].first[:id], id: Faker::Number.number(digits: 1).to_i })
            expect(response).to have_http_status(:forbidden)
          end
        end

        context 'OAuth cases' do
          before do
            stub_public_api
            setup_org_v2
            setup_user_in_freshid
            BaseRedis.set_key(Redis::RedisKeys::FID_OAUTH_SUPPORT, true)
            allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
            allow_any_instance_of(FsApi::Auth::FidOauthAuthenticator).to receive(:path).and_return('/maintenance-windows/[id]/status/pages/[id]/maintenances/[id]')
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

          context 'when user does not have freshservice.statuspage.maintenances.delete scope' do
            it 'should return 403' do
              delete :destroy, construct_params({ maintenance_window_id: maintenance_window.id, status_page_id: status_page_config[:status_pages].first[:id], id: Faker::Number.number(digits: 1).to_i })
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

        before { allow_any_instance_of(StatusPage::ProxyService).to receive(:perform).and_return(double(code: 200, body: mw_response.to_json)) }

        context 'when user has delete_status_page_maintenances privilege' do
          it 'should return 204' do
            test_role = create_role(privilege_list: %w[delete_status_page_maintenances])
            ws_info = {
              workspace_info: [
                { workspace_id: maintenance_window.workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2 }] }
              ]
            }
            user = add_test_esm_agent(@account, ws_info)
            login_as(user)
            delete :destroy, construct_params({ maintenance_window_id: maintenance_window.id, status_page_id: status_page_config[:status_pages].first[:id], id: sp_maintenance_id })
            expect(response).to have_http_status(:no_content)
          end
        end

        context 'OAuth cases' do
          before do
            stub_public_api
            setup_org_v2
            setup_user_in_freshid
            BaseRedis.set_key(Redis::RedisKeys::FID_OAUTH_SUPPORT, true)
            allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
            allow_any_instance_of(FsApi::Auth::FidOauthAuthenticator).to receive(:path).and_return('/maintenance-windows/[id]/status/pages/[id]/maintenances/[id]')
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
               'scope': %w[freshservice.statuspage.maintenances.delete],
               'sub': freshid_user_id
             }.transform_keys(&:to_s)]
          end

          context 'when user has freshservice.statuspage.maintenances.delete scope' do
            it 'should return 204' do
              delete :destroy, construct_params({ maintenance_window_id: maintenance_window.id, status_page_id: status_page_config[:status_pages].first[:id], id: sp_maintenance_id })
              expect(response).to have_http_status(:no_content)
            end
          end
        end
      end
    end
  end
end
