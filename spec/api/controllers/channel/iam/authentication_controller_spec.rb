require 'spec_helper'
require Rails.root.to_s.concat("/spec/support/account_helper.rb")
module Channel
  module Iam
    RSpec.describe AuthenticationController, type: :controller, v2_controller: true do
      include IntegrationsTestHelper
      before { setup }
      before_all do
        @account.make_current
        @oncall_feature_flag = @account.features_included?(:oncall_scheduling)
      end
      def fr_valid_prerequisites
        allow(ShardMapping).to receive(:lookup_with_domain).and_return(ShardMapping.first)
        @request.headers['x-client-path'] = ''
        @request.headers['X-client-id'] = 'fr_project'
        @request.headers['X-client-secret'] = 'dummy'
        @request.headers['x-api-method'] = 'PUT'
      end
      def decrypt_token
        token = @response.headers["authorization"].split[1]
        data = JWE.decrypt(token, FRESHRELEASE_CONFIG[:api_secret])
        JWT.decode(data, FRESHRELEASE_CONFIG[:api_secret])[0]
      end
      def fr_app_setup
        fr_valid_prerequisites
        allow_any_instance_of(User).to receive(:privilege?).and_return(true)
        @request.headers['x-api-method'] = 'POST'
        unless @account.features_included?(:fr_project) then
          @account.features.fr_project.create
        end
      end
      def fr_app_setup_with_installed_application
        fr_app_setup
        allow_any_instance_of(Account).to receive(:freshid_bundle_id).and_return(12345678)
        install_app("freshrelease", :inputs => ({}))
      end
      it "fr project authentication with403" do
        fr_valid_prerequisites
        allow_any_instance_of(User).to receive(:privilege?).and_return(true)
        get(:authenticate, :domain => @account.full_domain, :format => :json)
        assert_response(403)

      end
      it "fr project authentication with200" do
        begin
          (fr_app_setup
          get(:authenticate, :domain => @account.full_domain, :format => :json)
          assert_response(200))
        ensure
          @account.features.fr_project.destroy!

        end
      end
      it "fr project authentication with 200 decode token true" do
        begin
          (fr_app_setup_with_installed_application
          get(:authenticate, :domain => @account.full_domain, :format => :json)
          payload = decrypt_token
          expect(true).to(eq(payload["is_new_gen_enabled"])))
        ensure
          @account.features.fr_project.destroy!
          uninstall_app("freshrelease")


        end
      end
      it "fr project authentication with 200 decode token false" do
        begin
          (fr_app_setup
          get(:authenticate, :domain => @account.full_domain, :format => :json)
          payload = decrypt_token
          expect(false).to(eq(payload["is_new_gen_enabled"])))
        ensure
          @account.features.fr_project.destroy!

        end
      end

      # fs oncall test cases
      it 'fs oncall authentication with200' do
        fs_oncall_setup
        get :authenticate, params: { domain: @account.full_domain, format: :json }
        assert_response(200)
      ensure
        @account.features.oncall_scheduling.destroy!
      end

      it 'authenticates with 200 response code for public on-call endpoint' do
        fs_oncall_setup
        # overriding for public api
        @request.headers['x-client-path'] = '/api/v2/oncall/'
        get :authenticate, params: { domain: @account.full_domain }, format: :json
        assert_response(200)
      ensure
        @account.features.oncall_scheduling.destroy!
      end

      it 'fs oncall authentication with403' do
        allow_any_instance_of(Account).to receive(:has_features?).and_return(false)
        fs_oncall_setup

        get :authenticate, params: { domain: @account.full_domain, format: :json }
        assert_response(403)
      end

      def fs_oncall_setup
        @account.features.oncall_scheduling.create if !@account.features_included?(:oncall_scheduling)
        allow(ShardMapping).to receive(:lookup_with_domain).and_return(ShardMapping.first)
        allow_any_instance_of(User).to receive(:privilege?).and_return(true)
        @request.headers['x-client-path'] = '/api/_/oncall/'
        @request.headers['X-client-id'] = 'fsoncall'
        @request.headers['X-client-secret'] = AuthHelper.get_iam_service_secret(:fsoncall)
        @request.headers['x-api-method'] = 'PUT'
      end
      def org_v2_setup
        organisation = Organisation.create(name: Faker::Lorem.word, org_uid: Faker::Lorem.characters(number: 15), domain: 'satheesh1.staging.myfreshworks.dev')
        OrgAccount.create(account_id: @account.id, org_id: organisation.id)
        user = @account.users.last
        user.string_uc05 = '2121331214121213412'
        user.build_freshid_authorization(uid: '2121331214121213412')
        user.save
      end

      it 'workflow_service authentication with 200' do
        begin
          @account.features.alert_management.create unless @account.features_included?(:alert_management)
          @request.headers['x-client-path'] = '/api/_/automator/'
          @request.headers['X-client-id'] = 'workflow_service'
          @request.headers['X-client-secret'] = AuthHelper.get_service_secret('workflow_service')
          @request.headers['x-api-method'] = 'POST'
          get :authenticate, params: controller_params(domain: @account.full_domain)[:params]
          assert_response(200)
        ensure
          @account.features.alert_management.destroy!
        end
      end

      it 'workflow_service authentication with 403' do
        allow_any_instance_of(Account).to receive(:has_features?).and_return(false)
        @request.headers['x-client-path'] = '/api/_/automator/'
        @request.headers['X-client-id'] = 'workflow_service'
        @request.headers['X-client-secret'] = AuthHelper.get_service_secret('workflow_service')
        get :authenticate, params: controller_params(domain: @account.full_domain)[:params]
        assert_response(403)
      end

      describe 'status page authentication' do
        before do
          @request.headers['x-client-path'] = '/api/_/status/pages/'
          @request.headers['X-client-id'] = 'status_page'
        end

        context 'when status page feature is available' do
          before do
            @account.features.status_page.create unless @account.features_included?(:status_page)
          end

          after do
            @account.features.status_page.destroy!
          end

          context 'with valid client secret' do
            before do
              @request.headers['X-client-secret'] = AuthHelper.get_service_secret('status_page')
            end

            it 'responds with 200 status code' do
              get :authenticate, params: controller_params(domain: @account.full_domain)[:params]
              expect(response).to have_http_status(:ok)
            end
          end

          context 'with invalid client secret' do
            before do
              @request.headers['X-client-secret'] = Faker::Lorem.word
            end

            it 'responds with 401 status code' do
              get :authenticate, params: controller_params(domain: @account.full_domain)[:params]
              expect(response).to have_http_status(:unauthorized)
            end
          end
        end

        context 'when status page feature is unavailable' do
          before do
            @account.features.status_page.destroy! if @account.features_included?(:status_page)
            @request.headers['X-client-secret'] = AuthHelper.get_iam_service_secret('status_page')
          end

          it 'responds with 403 status code' do
            get :authenticate, params: controller_params(domain: @account.full_domain)[:params]
            expect(response).to have_http_status(:forbidden)
          end
        end
      end

      context 'Fid oauth case' do
        it 'authenticates with 200 response code for public  endpoint' do
          begin
            org_v2_setup
            fs_oncall_setup
            # overriding for public api
            @request.headers['x-client-path'] = '/api/v2/oncall/'
            @request.headers['authorization'] = 'Bearer fwoauth_tokenval'
            @request.headers['x-api-method'] = 'GET'
            BaseRedis.set_key(Redis::RedisKeys::FID_OAUTH_SUPPORT, true)
            allow(AuthHelper).to receive(:get_decoded_jwt_token).and_return('random_tokne')
            allow(AuthHelper).to receive(:validate_fid_oauth_token).and_return([{ 'scopes': 'dummy', 'sub': '2121331214121213412' }.transform_keys(&:to_s)])
            allow_any_instance_of(FsApi::Auth::FidOauthAuthenticator).to receive(:scopes_validation).and_return(true)
            get :authenticate, params: { domain: @account.full_domain, format: :json }
            assert_response(200)
          ensure
            @account.features.oncall_scheduling.destroy!
          end
        end
        it 'authenticates with 403 response code for public  endpoint' do
          begin
            org_v2_setup
            fs_oncall_setup
            # overriding for public api
            @request.headers['x-client-path'] = '/api/v2/oncall/'
            @request.headers['authorization'] = 'Bearer fwoauth_tokenval'
            @request.headers['x-api-method'] = 'GET'
            BaseRedis.set_key(Redis::RedisKeys::FID_OAUTH_SUPPORT, true)
            allow(AuthHelper).to receive(:get_decoded_jwt_token).and_return('random_tokne')
            allow(AuthHelper).to receive(:validate_fid_oauth_token).and_return([{ 'scopes': 'dummy', 'sub': '123' }.transform_keys(&:to_s)])
            allow_any_instance_of(FsApi::Auth::FidOauthAuthenticator).to receive(:scopes_validation).and_return(true)
            get :authenticate, params: { domain: @account.full_domain, format: :json }
            assert_response(403)
          ensure
            @account.features.oncall_scheduling.destroy!
          end
        end
        it 'authenticates with 401 response code for public  endpoint' do
          begin
            org_v2_setup
            fs_oncall_setup
            # overriding for public api
            @request.headers['x-client-path'] = '/api/v2/oncall/'
            @request.headers['authorization'] = 'Bearer fwoauth_tokenval'
            @request.headers['x-api-method'] = 'GET'
            BaseRedis.set_key(Redis::RedisKeys::FID_OAUTH_SUPPORT, true)
            allow(AuthHelper).to receive(:get_decoded_jwt_token).and_return('random_tokne')
            allow(AuthHelper).to receive(:validate_fid_oauth_token).and_return([{ 'scopes': 'dummy', 'sub': '2121331214121213412' }.transform_keys(&:to_s)])
            allow_any_instance_of(FsApi::Auth::FidOauthAuthenticator)
              .to receive(:scopes_validation)
              .and_raise(FsApi::Auth::AuthException.new(:access_token_invalid, 401, { message: 'The access token provided is invalid because of invalid scopes' }))
            res = get :authenticate, params: { domain: @account.full_domain, format: :json }
            assert_equal 'The access token provided is invalid because of invalid scopes', JSON.parse(res.body)['message']
            assert_response(401)
          ensure
            @account.features.oncall_scheduling.destroy!
          end
        end
        it 'authenticates with 401 response code for public  endpoint' do
          begin
            org_v2_setup
            fs_oncall_setup
            # overriding for public api
            @request.headers['x-client-path'] = '/api/v2/oncall/'
            @request.headers['authorization'] = 'Bearer fwoauth_tokenval'
            @request.headers['x-api-method'] = 'GET'
            BaseRedis.set_key(Redis::RedisKeys::FID_OAUTH_SUPPORT, true)
            allow(AuthHelper).to receive(:get_decoded_jwt_token).and_return('random_tokne')
            allow(AuthHelper).to receive(:validate_fid_oauth_token).and_return([{ 'scopes': 'dummy', 'sub': '2121331214121213412' }.transform_keys(&:to_s)])
            allow_any_instance_of(FsApi::Auth::FidOauthAuthenticator)
              .to receive(:scopes_validation)
                    .and_raise(FsApi::Auth::AuthException.new(:access_token_invalid, 401, { message: 'The access token provided is invalid because of invalid scopes' }))
            res = get :authenticate, params: { domain: @account.full_domain, format: :json }
            assert_equal 'The access token provided is invalid because of invalid scopes', JSON.parse(res.body)['message']
            assert_response(401)
          ensure
            @account.features.oncall_scheduling.destroy!
          end
        end
        it 'authenticates with 403 response code for public  endpoint when method header is missing' do
          begin
            org_v2_setup
            fs_oncall_setup
            # overriding for public api
            @request.headers['x-client-path'] = '/api/v2/oncall/'
            @request.headers['authorization'] = 'Bearer fwoauth_tokenval'
            BaseRedis.set_key(Redis::RedisKeys::FID_OAUTH_SUPPORT, true)
            allow(AuthHelper).to receive(:get_decoded_jwt_token).and_return('random_tokne')
            allow(AuthHelper).to receive(:valid_organisation?).and_return(true)
            allow_any_instance_of(FsApi::Auth::FidOauthAuthenticator).to receive(:received_invalid_scopes?).and_return(false)
            allow(AuthHelper).to receive(:validate_fid_oauth_token).and_return([{ 'scope': 'freshservice.tickets.view', 'sub': '2121331214121213412' }.transform_keys(&:to_s)])
            res = get :authenticate, params: { domain: @account.full_domain, format: :json }
            assert_equal 'You are not authorized to perform this action.', JSON.parse(res.body)['message']
            assert_response(403)
          ensure
            @account.features.oncall_scheduling.destroy!
          end
        end
        it 'authenticates with 403 response code for X-api-path header ' do
          begin
            org_v2_setup
            fs_oncall_setup
            # overriding for public api
            @request.headers['X-api-path'] = '/api/v2/pm/'
            @request.headers['authorization'] = 'Bearer fwoauth_tokenval'
            BaseRedis.set_key(Redis::RedisKeys::FID_OAUTH_SUPPORT, true)
            allow(AuthHelper).to receive(:get_decoded_jwt_token).and_return('random_tokne')
            allow(AuthHelper).to receive(:valid_organisation?).and_return(true)
            allow_any_instance_of(FsApi::Auth::FidOauthAuthenticator).to receive(:received_invalid_scopes?).and_return(false)
            allow(AuthHelper).to receive(:validate_fid_oauth_token).and_return([{ 'scope': 'freshservice.tickets.view', 'sub': '2121331214121213412' }.transform_keys(&:to_s)])
            res = get :authenticate, params: { domain: @account.full_domain, format: :json }
            assert_equal 'You are not authorized to perform this action.', JSON.parse(res.body)['message']
            assert_response(403)
          ensure
            @account.features.oncall_scheduling.destroy!
          end
        end
        it 'authenticates with 401 response code when oauth flag is off ' do
          begin
            org_v2_setup
            fs_oncall_setup
            allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
            allow_any_instance_of(AuthenticationSystem).to receive(:current_user).and_return(nil)
            @request.headers['x-client-path'] = '/api/v2/oncall/'
            @request.headers['authorization'] = 'Bearer fwoauth_tokenval'
            get :authenticate, params: { domain: @account.full_domain, format: :json }
            assert_response(401)
          ensure
            @account.features.oncall_scheduling.destroy!
          end
        end
      end

      def create_user(user_params, role_id = User::USER_TYPE_CODE[:guest_user])
        user = User.create(user_params)
        RoleAssignmentService::Create.new({role_hash: {user_id: user.id, role_id: role_id}, user_obj: user}).call
        user
      end

      describe '#verify support guests call' do

        before do
          allow(controller).to receive(:current_account).and_return(current_account)
        end

        it 'authenticates with 200 response code for support guest apis' do
          org_v2_setup
          fs_oncall_setup
          guest_user = create_user({name: 'guest_useradd', email: Faker::Internet.email}, User::USER_TYPE_CODE[:guest_user])
          allow_any_instance_of(Account).to receive(:has_features?).with([:journeys]).and_return(true)
          @request.headers['X-client-id'] = 'journey_service'
          @request.headers['x-client-path'] = '/support/v1/guests'
          @request.headers['authorization'] = nil
          @request.headers['x-api-method'] = 'GET'
          @request.headers['X-client-secret'] = AuthHelper.get_iam_service_secret(:journey_service)
          get :authenticate, params: { token: JWT.encode({account_id: current_account.id, user_id: guest_user.id}, Helpdesk::SECRET_2), format: :json }
          assert_response(200)
        end
        it 'authenticates with 401 response code for support guest apis with invalid token' do
          org_v2_setup
          fs_oncall_setup
          allow_any_instance_of(Account).to receive(:has_features?).with([:journeys]).and_return(true)
          @request.headers['X-client-id'] = 'journey_service'
          @request.headers['x-client-path'] = '/support/v1/guests'
          @request.headers['authorization'] = nil
          @request.headers['x-api-method'] = 'GET'
          @request.headers['X-client-secret'] = AuthHelper.get_iam_service_secret(:journey_service)
          expect(controller).to receive(:current_user).and_return(false)
          get :authenticate, params: { token: JWT.encode({account_id: current_account.id, user_id: 112233}, Helpdesk::SECRET_2), format: :json }
          assert_response(401)
        end
      end

      describe '#set_current_portal' do
        before do
          @account.make_current
          allow(controller).to receive(:current_account).and_return(@account)
        end

        it 'does not call Portal.make_current_from_request_host! when authenticator has no needs_portal_from_request_host?' do
          authenticator = Channel::Iam::FrAuthenticator.new('', 'POST')
          allow(controller).to receive(:client_object).and_return(authenticator)
          expect(Portal).not_to receive(:make_current_from_request_host!)
          controller.send(:set_current_portal)
        end

        it 'does not call Portal.make_current_from_request_host! when multi-portal ITSM is off for journey support paths' do
          allow(@account).to receive(:esm_multiple_portals_itsm?).and_return(false)
          authenticator = Channel::Iam::JourneyServiceAuthenticator.new('/support/v1/guests', 'GET')
          allow(controller).to receive(:client_object).and_return(authenticator)
          expect(Portal).not_to receive(:make_current_from_request_host!)
          controller.send(:set_current_portal)
        end

        it 'does not call Portal.make_current_from_request_host! when path is not under /support/' do
          allow(@account).to receive(:esm_multiple_portals_itsm?).and_return(true)
          authenticator = Channel::Iam::JourneyServiceAuthenticator.new('/api/_/journeys', 'GET')
          allow(controller).to receive(:client_object).and_return(authenticator)
          expect(Portal).not_to receive(:make_current_from_request_host!)
          controller.send(:set_current_portal)
        end

        it 'calls Portal.make_current_from_request_host! with account and request host when journey needs portal from host' do
          allow(@account).to receive(:esm_multiple_portals_itsm?).and_return(true)
          authenticator = Channel::Iam::JourneyServiceAuthenticator.new('/support/v1/journeys/requests', 'GET')
          allow(controller).to receive(:client_object).and_return(authenticator)
          allow(controller.request).to receive(:host).and_return('portal-host.example.test')
          expect(Portal).to receive(:make_current_from_request_host!).with(@account, 'portal-host.example.test').and_call_original
          controller.send(:set_current_portal)
        end
      end

      describe '#set_user_from_token' do
        let(:guest_user) { create_user({name: 'guest_user', email: Faker::Internet.email}, User::USER_TYPE_CODE[:guest_user]) }
        let(:valid_token) { JWT.encode({ account_id: current_account.id, user_id: guest_user.id }, Helpdesk::SECRET_2) }
        let(:invalid_token) { 'invalid.token.value' }
        let(:blocked_user) { create_user({name: 'blocked_user', email: Faker::Internet.email, blocked: true}, User::USER_TYPE_CODE[:guest_user]) }
        let(:deleted_user) { create_user({name: 'deleted_user', email: Faker::Internet.email, deleted: true}, User::USER_TYPE_CODE[:guest_user]) }

        before do
          allow(controller).to receive(:current_account).and_return(current_account)
        end

        context 'when the token is valid' do
          it 'sets the current user if the user exists and is not blocked or deleted' do
            request.headers['Authorization'] = valid_token
            expect(Account.current).to receive(:all_users_including_guest).and_return(double(find_by: guest_user))
            controller.send(:set_user_from_token, valid_token)
            expect(controller.instance_variable_get(:@current_user)).to be_present
          end
        end

        context 'when the token is invalid' do
          it 'does not set the current user' do
            request.headers['Authorization'] = invalid_token
            controller.send(:set_user_from_token, invalid_token)
            expect(controller.instance_variable_get(:@current_user)).to be_nil
          end
        end

        context 'when the payload is missing' do
          it 'does not set the current user' do
            allow(controller).to receive(:decode_jwt_token).and_return(nil)
            controller.send(:set_user_from_token, valid_token)
            expect(controller.instance_variable_get(:@current_user)).to be_nil
          end
        end

        context 'when the user is blocked' do
          it 'does not set the current user' do
            token = JWT.encode({ account_id: current_account.id, user_id: blocked_user.id }, Helpdesk::SECRET_2)
            request.headers['Authorization'] = token
            expect(Account.current).to receive(:all_users_including_guest).and_return(double(find_by: blocked_user))
            controller.send(:set_user_from_token, token)
            expect(controller.instance_variable_get(:@current_user)).to be_nil
          end
        end

        context 'when the user is deleted' do
          it 'does not set the current user' do
            token = JWT.encode({ account_id: current_account.id, user_id: deleted_user.id }, Helpdesk::SECRET_2)
            request.headers['Authorization'] = token
            expect(Account.current).to receive(:all_users_including_guest).and_return(double(find_by: deleted_user))
            controller.send(:set_user_from_token, token)
            expect(controller.instance_variable_get(:@current_user)).to be_nil
          end
        end

        context 'when the account ID in the payload does not match the current account' do
          it 'does not set the current user' do
            token = JWT.encode({ account_id: current_account.id + 1, user_id: 112233 }, Helpdesk::SECRET_2)
            request.headers['Authorization'] = token
            controller.send(:set_user_from_token, token)
            expect(controller.instance_variable_get(:@current_user)).to be_nil
          end
        end
      end

      describe '#support_portal_journey_requests' do
        it 'returns false when x-client-path is nil' do
          request.headers['x-client-path'] = nil
          expect(controller.send(:support_portal_journey_requests)).to be false
        end
      end

      describe '#client_object path trimming for itam_service' do
        let(:authenticator) do
          double(required_features: [], public_api?: true, build_headers: {}, guest_api?: false, admin_module?: false)
        end

        before do
          allow(ShardMapping).to receive(:lookup_with_domain).and_return(ShardMapping.first)
          @request.headers['X-client-id'] = 'itam_service'
          @request.headers['X-client-secret'] = AuthHelper.get_iam_service_secret(:itam_service)
        end

        it 'trims query string from path for itam_service GET to public API (/api/v2/)' do
          @request.headers['x-api-method'] = 'GET'
          @request.headers['x-client-path'] = '/api/v2/itam/assets?filter=user_id=197421%20AND%20workspace_id=2'
          received_args = nil
          allow(::Itam::AuthGateway::Device42Core::IamAuth::Authenticator).to receive(:new) do |path, method|
            received_args = [path, method]
            authenticator
          end
          get :authenticate, params: { domain: @account.full_domain, format: :json }
          expect(received_args).to eq(['/api/v2/itam/assets', 'GET'])
        end

        it 'does not trim path for itam_service POST' do
          @request.headers['x-api-method'] = 'POST'
          @request.headers['x-client-path'] = '/api/v2/itam/assets?filter=user_id=1'
          received_args = nil
          allow(::Itam::AuthGateway::Device42Core::IamAuth::Authenticator).to receive(:new) do |path, method|
            received_args = [path, method]
            authenticator
          end
          get :authenticate, params: { domain: @account.full_domain, format: :json }
          expect(received_args).to eq(['/api/v2/itam/assets?filter=user_id=1', 'POST'])
        end

        it 'does not trim path for itam_service GET when path does not start with /api/v2/' do
          @request.headers['x-api-method'] = 'GET'
          @request.headers['x-client-path'] = '/api/_/itam/something?foo=bar'
          received_args = nil
          allow(::Itam::AuthGateway::Device42Core::IamAuth::Authenticator).to receive(:new) do |path, method|
            received_args = [path, method]
            authenticator
          end
          get :authenticate, params: { domain: @account.full_domain, format: :json }
          expect(received_args).to eq(['/api/_/itam/something?foo=bar', 'GET'])
        end

        it 'passes path without trimming anything for non-itam_service client' do
          @request.headers['X-client-id'] = 'fsoncall'
          @request.headers['X-client-secret'] = AuthHelper.get_iam_service_secret(:fsoncall)
          @request.headers['x-api-method'] = 'GET'
          @request.headers['x-client-path'] = '/api/v2/oncall/schedules?foo=bar'
          received_args = nil
          allow(::Ocs::Authenticator).to receive(:new) do |path, method|
            received_args = [path, method]
            authenticator
          end
          get :authenticate, params: { domain: @account.full_domain, format: :json }
          expect(received_args).to eq(['/api/v2/oncall/schedules?foo=bar', 'GET'])
        end
      end
      describe 'task_service forward-auth CSRF enforcement' do
        # The forward-auth subrequest itself is always GET. `x-api-method` carries the
        # proxied browser request's verb. CSRF is only enforced for task_service
        # mutating verbs; other microservices are intentionally unaffected.
        before do
          allow(ShardMapping).to receive(:lookup_with_domain).and_return(ShardMapping.first)
          allow_any_instance_of(User).to receive(:privilege?).and_return(true)
          allow_any_instance_of(Account).to receive(:has_features?).and_return(true)
          # Isolate the CSRF before_action from the authenticator's payload plumbing
          # (current_user privileges, org_uid, etc.), which is covered by
          # task_service_authenticator_spec.rb.
          allow_any_instance_of(::Channel::Iam::TaskServiceAuthenticator)
            .to receive(:build_headers).and_return('authorization' => 'Bearer stub')
          @request.headers['x-client-path'] = '/api/_/task-management/'
          @request.headers['X-client-id'] = 'task_service'
          @request.headers['X-client-secret'] = AuthHelper.get_iam_service_secret(:task_service)
        end

        def set_csrf_request(api_method:, web_request: true)
          @request.headers['x-api-method'] = api_method
          # web_request? checks for session cookie presence
          @request.cookies['_itildesk_session'] = 'test_session' if web_request
        end

        context 'when the proxied verb is mutating' do
          before { set_csrf_request(api_method: 'POST') }

          it 'returns 403 when the CSRF token header is missing' do
            get :authenticate, params: { domain: @account.full_domain, format: :json }
            expect(response).to have_http_status(:forbidden)
          end

          it 'returns 403 when the CSRF token header is present but invalid' do
            allow_any_instance_of(described_class).to receive(:valid_authenticity_token?).and_return(false)
            @request.headers['X-CSRF-Token'] = 'not-a-real-token'
            get :authenticate, params: { domain: @account.full_domain, format: :json }
            expect(response).to have_http_status(:forbidden)
          end

          it 'passes through when the CSRF token header is valid' do
            allow_any_instance_of(described_class).to receive(:valid_authenticity_token?).and_return(true)
            @request.headers['X-CSRF-Token'] = 'valid-token'
            get :authenticate, params: { domain: @account.full_domain, format: :json }
            expect(response).to have_http_status(:ok)
          end

          it 'returns 403 for PUT requests without CSRF token' do
            set_csrf_request(api_method: 'PUT')
            get :authenticate, params: { domain: @account.full_domain, format: :json }
            expect(response).to have_http_status(:forbidden)
          end

          it 'returns 403 for DELETE requests without CSRF token' do
            set_csrf_request(api_method: 'DELETE')
            get :authenticate, params: { domain: @account.full_domain, format: :json }
            expect(response).to have_http_status(:forbidden)
          end
        end

        context 'when the request is not a web request (no session cookie)' do
          it 'skips CSRF enforcement even for mutating task_service requests' do
            set_csrf_request(api_method: 'POST', web_request: false)
            get :authenticate, params: { domain: @account.full_domain, format: :json }
            expect(response).to have_http_status(:ok)
          end
        end

        context 'when the proxied verb is a read' do
          it 'does not enforce CSRF for GET requests' do
            set_csrf_request(api_method: 'GET')
            expect_any_instance_of(described_class).not_to receive(:valid_authenticity_token?)
            get :authenticate, params: { domain: @account.full_domain, format: :json }
            expect(response).to have_http_status(:ok)
          end
        end

        context 'when the client is not task_service' do
          it 'does not enforce CSRF for workflow_service mutating forwards' do
            @account.features.alert_management.create unless @account.features_included?(:alert_management)
            @request.headers['x-client-path'] = '/api/_/automator/'
            @request.headers['X-client-id'] = 'workflow_service'
            @request.headers['X-client-secret'] = AuthHelper.get_service_secret('workflow_service')
            @request.headers['x-api-method'] = 'POST'
            expect_any_instance_of(described_class).not_to receive(:valid_authenticity_token?)
            get :authenticate, params: controller_params(domain: @account.full_domain)[:params]
            expect(response).to have_http_status(:ok)
          ensure
            @account.features.alert_management.destroy!
          end

          it 'does not enforce CSRF for journey_service mutating forwards' do
            allow(ShardMapping).to receive(:lookup_with_domain).and_return(ShardMapping.first)
            allow_any_instance_of(User).to receive(:privilege?).and_return(true)
            allow_any_instance_of(Account).to receive(:has_features?).and_return(true)
            allow_any_instance_of(::Channel::Iam::JourneyServiceAuthenticator)
              .to receive(:build_headers).and_return('authorization' => 'Bearer stub')
            @request.headers['x-client-path'] = '/api/_/journeys/'
            @request.headers['X-client-id'] = 'journey_service'
            @request.headers['X-client-secret'] = AuthHelper.get_iam_service_secret(:journey_service)
            @request.headers['x-api-method'] = 'POST'
            expect_any_instance_of(described_class).not_to receive(:valid_authenticity_token?)
            get :authenticate, params: { domain: @account.full_domain, format: :json }
            expect(response).to have_http_status(:ok)
          end
        end
      end

      describe '#force_jwt_auth_except_actions' do
        it 'returns authenticate and workspace_strategy as excepted actions' do
          expect(@controller.safe_send(:force_jwt_auth_except_actions)).to eq(%w[authenticate workspace_strategy])
        end
      end

      describe '#workspace_strategy' do
        def workspace_strategy_setup
          @request.headers['x-client-path'] = '/api/_/iam/workspace_strategy'
          @request.headers['X-client-id'] = 'workflow_service'
          @request.headers['X-client-secret'] = AuthHelper.get_iam_service_secret(:workflow_service)
          @request.headers['x-api-method'] = 'GET'
        end

        before do
          workspace_strategy_setup
          allow(ShardMapping).to receive(:lookup_with_domain).and_return(ShardMapping.first)
        end

        context 'when version is valid' do
          it 'returns 200 with workspace strategies in YAML format' do
            get :workspace_strategy, params: { strategy_version: AccountConstants::ACCOUNT_STRATEGIES_VERSION, domain: @account.full_domain }

            expect(response).to have_http_status(:ok)
            expect(response.content_type).to include('application/x-yaml')

            # Parse YAML response
            parsed_response = YAML.load(response.body)
            expect(parsed_response).to have_key(:itsm_strategy)
            expect(parsed_response).to have_key(:msp_strategy)
          end

          it 'returns valid YAML content with expected structure' do
            get :workspace_strategy, params: { strategy_version: AccountConstants::ACCOUNT_STRATEGIES_VERSION, domain: @account.full_domain }
            parsed_response = YAML.load(response.body)

            # Check ITSM strategy structure
            expect(parsed_response[:itsm_strategy]).to be_a(Hash)
            expect(parsed_response[:itsm_strategy]).to have_key('scope_type')
            expect(parsed_response[:itsm_strategy]).to have_key('configurations')

            # Check MSP strategy structure
            expect(parsed_response[:msp_strategy]).to be_a(Hash)
            expect(parsed_response[:msp_strategy]).to have_key('scope_type')
            expect(parsed_response[:msp_strategy]).to have_key('configurations')
          end

          it 'includes merged configuration data' do
            get :workspace_strategy, params: { strategy_version: AccountConstants::ACCOUNT_STRATEGIES_VERSION, domain: @account.full_domain }
            parsed_response = YAML.load(response.body)

            # Check for common configurations (should be in both strategies)
            expect(parsed_response[:itsm_strategy]['configurations']).to have_key('workflows')
            expect(parsed_response[:msp_strategy]['configurations']).to have_key('workflows')

            # Check for strategy-specific configurations
            expect(parsed_response[:itsm_strategy]['configurations']).to have_key('departments')
            expect(parsed_response[:msp_strategy]['configurations']).to have_key('departments')
          end
        end

        context 'when version is invalid' do
          it 'returns 400 with error message for wrong version' do
            get :workspace_strategy, params: { strategy_version: 'INVALID_VERSION', domain: @account.full_domain }
            expect(response).to have_http_status(:bad_request)
            parsed_response = JSON.parse(response.body)
            expect(parsed_response['message']).to eq('Bad Request')
          end

          it 'returns 400 when version parameter is missing' do
            get :workspace_strategy, params: { domain: @account.full_domain }

            expect(response).to have_http_status(:bad_request)
            parsed_response = JSON.parse(response.body)
            expect(parsed_response['message']).to eq('Bad Request')
          end

          it 'returns 400 for empty version parameter' do
            get :workspace_strategy, params: { strategy_version: '', domain: @account.full_domain }
            expect(response).to have_http_status(:bad_request)
            parsed_response = JSON.parse(response.body)
            expect(parsed_response['message']).to eq('Bad Request')
          end
        end

        context 'authentication and authorization' do
          context 'when client secret is invalid' do
            before do
              @request.headers['X-client-secret'] = 'invalid_secret'
            end
            it 'returns 401' do
              get :workspace_strategy, params: { strategy_version: AccountConstants::ACCOUNT_STRATEGIES_VERSION, domain: @account.full_domain }
              expect(response).to have_http_status(:unauthorized)
            end
          end

          context 'when client id is invalid' do
            before do
              @request.headers['X-client-id'] = 'invalid_client'
            end
            it 'returns 401' do
              get :workspace_strategy, params: { strategy_version: AccountConstants::ACCOUNT_STRATEGIES_VERSION, domain: @account.full_domain }
              expect(response).to have_http_status(:unauthorized)
            end
          end

          context 'when client secret header is missing' do
            before do
              @request.headers['X-client-secret'] = nil
            end
            it 'returns 401' do
              get :workspace_strategy, params: { strategy_version: AccountConstants::ACCOUNT_STRATEGIES_VERSION, domain: @account.full_domain }
              expect(response).to have_http_status(:unauthorized)
            end
          end
        end

        context 'edge cases' do
          before do
            allow(FreshserviceSdk::WorkspaceStrategies::Scoper::Util)
              .to receive(:strategy_configs)
              .and_return(nil)
          end
          it 'handles case when strategy configs return nil gracefully' do
            get :workspace_strategy, params: {
              strategy_version: AccountConstants::ACCOUNT_STRATEGIES_VERSION,
              domain: @account.full_domain
            }
            expect(response).to have_http_status(:ok)
            parsed_response = YAML.load(response.body)
            expect(parsed_response[:itsm_strategy]).to be_nil
            expect(parsed_response[:msp_strategy]).to be_nil
          end
        end

        context 'mocking SDK behavior' do
          let(:mock_itsm_strategy) do
            {
              'scope_type' => { 'local' => { 'global' => false, 'local' => true } },
              'configurations' => { 'groups' => { 'global' => false, 'local' => true } }
            }
          end

          let(:mock_msp_strategy) do
            {
              'scope_type' => { 'global' => { 'global' => true, 'local' => false } },
              'configurations' => { 'groups' => { 'global' => true, 'local' => false } }
            }
          end

          let(:mock_common_strategy) do
            {
              'scope_type' => { 'global' => { 'global' => true, 'local' => false } },
              'configurations' => { 'workflows' => { 'global' => true, 'local' => false } }
            }
          end

          before do
            allow(FreshserviceSdk::WorkspaceStrategies::Scoper::Util)
              .to receive(:strategy_configs)
              .with('itsm_strategy')
              .and_return(mock_itsm_strategy)
            allow(FreshserviceSdk::WorkspaceStrategies::Scoper::Util)
              .to receive(:strategy_configs)
              .with('msp_strategy')
              .and_return(mock_msp_strategy)
            allow(FreshserviceSdk::WorkspaceStrategies::Scoper::Util)
              .to receive(:strategy_configs)
              .with('common_strategy')
              .and_return(mock_common_strategy)
          end

          it 'uses SDK method correctly and returns expected format' do
            get :workspace_strategy, params: {
              strategy_version: AccountConstants::ACCOUNT_STRATEGIES_VERSION,
              domain: @account.full_domain
            }
            expect(response).to have_http_status(:ok)
            parsed_response = YAML.load(response.body)

            expect(parsed_response[:itsm_strategy]).to eq(mock_common_strategy.deep_merge(mock_itsm_strategy))
            expect(parsed_response[:msp_strategy]).to eq(mock_common_strategy.deep_merge(mock_msp_strategy))
          end
        end
      end
    end
  end
end
