# frozen_string_literal: true
require_relative '../../../spec_helper'
require 'spec_helper'
module Itil
  RSpec.describe CredentialsController, type: :controller, v2_controller: true  do
    include ::Itil::CredentialsConstants
    include JsonPattern
    include CredentialsHelper
    include ::Ticket::TicketsTestHelper
    include WorkspaceHelper
    include WorkspacesHelper
    include ControllerTestHelper
    include TestCaseMethods

    attr_accessor :account

    before { setup }

    def setup
      super
      @account = Account.fetch_by_id(@account.id).make_current
    end

    before_all do
      account.itil_credentials.destroy_all
    end

    def wrap_cname(params)
      { credential: params }
    end

    it 'create no auth credential valid' do
      params = { name: Faker::Lorem.words(number: 10).join(' '), credential_type: ::Itil::CredentialsConstants::INVERT_TYPES['No Auth'] }
      post(:create, params: construct_params(params)[:params])
      assert_response(201)
      cred_response = JSON.parse(response.body)
      match_json(credential_pattern(cred_response))
    end

    it 'create no auth credential valid - with audit log flag enabled' do
      allow(controller).to receive(:load_orchestration_apps).and_return(non_installed_resp)
      params = { name: Faker::Lorem.words(number: 10).join(' '), credential_type: ::Itil::CredentialsConstants::INVERT_TYPES['No Auth'] }
      post(:create, params: construct_params(params)[:params])
      assert_response(201)
      credential = Itil::Credentials.last
      credential.parse_model_changes({credential_data: [nil, { 'credentials' => { grant_type: 1, req_type: 1, scope: 'user:read', app_name: 'zoom_-_orch' } }.to_json], name: credential.name })
    end

    it 'esm create no auth credential valid' do
      begin
        allow(controller).to receive(:check_user_workspace).and_return(true)
        (global_workspace = Account.current.workspaces.find_by(display_id: (Workspace::GLOBAL_WORKSPACE_DISPLAY_ID))
         global_workspace.make_current
         cred_name = Faker::Lorem.words(number: 10).join(' ')
         params1 = { name: cred_name, credential_type: ::Itil::CredentialsConstants::INVERT_TYPES['No Auth'], workspace_id: global_workspace.display_id }
         post(:create, params: construct_params(params1)[:params])
         assert_response(201)
         cred_response = JSON.parse(@response.body)
         match_json(credential_pattern(cred_response))
         post(:create, params: construct_params(params1)[:params])
         assert_response(400)
         original_wrapper = controller.class._wrapper_options
         controller.class.wrap_parameters false
         get(:index, params: controller_params(workspace_id: global_workspace.display_id)[:params])
         assert_response(200)
         controller.class._wrapper_options = original_wrapper
         resp = JSON.parse(@response.body)
         global_cred_count = resp['credentials'].count
         expect(global_workspace.ws_itil_credentials.count).to(eq(global_cred_count))
         primary_workspace = Account.current.workspaces.find_by(primary: true).make_current
         allow_any_instance_of(Itil::CredentialsController).to receive(:fetch_current_workspace).and_return(primary_workspace)
         primary_cred_name = Faker::Lorem.words(number: 10).join(' ')
         params2 = { name: primary_cred_name, credential_type: ::Itil::CredentialsConstants::INVERT_TYPES['No Auth'], workspace_id: primary_workspace.display_id }
         post(:create, params: construct_params(params2, params2.except(:workspace_id))[:params])
         assert_response(201)
         cred_response = JSON.parse(@response.body)
         match_json(credential_pattern(cred_response))
         post(:create, params: construct_params(params2, params2.except(:workspace_id))[:params])
         assert_response(400)
         original_wrapper = controller.class._wrapper_options
         controller.class.wrap_parameters false
         get(:index, params: controller_params(workspace_id: primary_workspace.display_id)[:params])
         assert_response(200)
         controller.class._wrapper_options = original_wrapper
         resp = JSON.parse(@response.body)
         primary_cred_count = resp['credentials'].count
         expect(primary_workspace.ws_itil_credentials.count).to(eq(primary_cred_count))
         expect(primary_workspace.itil_credentials.count).to(eq((global_cred_count + primary_cred_count))))
      ensure

      end
    end

    it 'esm create basic auth credential valid' do
      begin
        primary_workspace = Account.current.workspaces.detect { |ws| ws.primary = true }
        primary_workspace.make_current
        cred_name = Faker::Lorem.words(number: 10).join(' ')
        params = { name: cred_name, credential_type: ::Itil::CredentialsConstants::INVERT_TYPES['Basic Auth'], credential_data: ({ credentials: ({ username: Faker::Internet.email, password: SecureRandom.hex(6) }) }) }
        post(:create, params: construct_params(params)[:params])
        assert_response(201)
        cred_response = JSON.parse(response.body)
        match_json(credential_pattern(cred_response))
        post(:create, params: construct_params(params)[:params])
        assert_response(400)
        original_wrapper = controller.class._wrapper_options
        controller.class.wrap_parameters false
        get(:index, params: controller_params(workspace_id: primary_workspace.display_id)[:params])
        assert_response(200)
        controller.class._wrapper_options = original_wrapper
      end
    end

    it 'esm search credentials' do
      begin
        primary_workspace = Account.current.workspaces.detect { |ws| ws.primary = true }
        primary_workspace.make_current
        params = { name: Faker::Lorem.words(number: 10).join(' '), credential_type: ::Itil::CredentialsConstants::INVERT_TYPES['Basic Auth'], credential_data: ({ credentials: ({ username: Faker::Internet.email, password: SecureRandom.hex(6) }) }) }
        post(:create, params: construct_params(params)[:params])
        cred_response = JSON.parse(response.body)
        get(:search, params: controller_params(q: cred_response.dig('credential', 'name'), workspace_id: primary_workspace.display_id)[:params])
        assert_response(200)
      end
    end

    it 'esm create api auth credential valid' do
      begin
        primary_workspace = Account.current.workspaces.detect { |ws| ws.primary = true }
        primary_workspace.make_current
        cred_name = Faker::Lorem.words(number: 10).join(' ')
        params = { name: cred_name, credential_type: ::Itil::CredentialsConstants::INVERT_TYPES['API Key'], credential_data: ({ credentials: ({ api_key: SecureRandom.hex(6), api_value: SecureRandom.hex(6) }) }) }
        post(:create, params: construct_params(params)[:params])
        assert_response(201)
        cred_response = JSON.parse(response.body)
        match_json(credential_pattern(cred_response))
        post(:create, params: construct_params(params)[:params])
        assert_response(400)
        original_wrapper = controller.class._wrapper_options
controller.class.wrap_parameters false
        get(:index, params: controller_params(workspace_id: primary_workspace.display_id)[:params])
        assert_response(200)
        controller.class._wrapper_options = original_wrapper
      end
    end

    it 'create basic auth valid' do
      params = { name: Faker::Lorem.words(number: 10).join(' '), credential_type: ::Itil::CredentialsConstants::INVERT_TYPES['Basic Auth'], credential_data: ({ credentials: ({ username: Faker::Internet.email, password: SecureRandom.hex(6) }) }) }
      post(:create, params: construct_params(params)[:params])
      assert_response(201)
      cred_response = JSON.parse(response.body)
      match_json(credential_pattern(cred_response))
    end

    it 'create api key auth valid' do
      params = { name: Faker::Lorem.words(number: 10).join(' '), credential_type: ::Itil::CredentialsConstants::INVERT_TYPES['API Key'], credential_data: ({ credentials: ({ api_key: SecureRandom.hex(6), api_value: SecureRandom.hex(6) }) }) }
      post(:create, params: construct_params(params)[:params])
      assert_response(201)
      cred_response = JSON.parse(response.body)
      match_json(credential_pattern(cred_response))
    end

    it 'create oauth2 valid' do
      params = { name: Faker::Lorem.words(number: 10).join(' '), credential_type: ::Itil::CredentialsConstants::INVERT_TYPES['OAuth 2.0'], credential_data: ({ credentials: ({ client_id: SecureRandom.hex(6), client_secret: SecureRandom.hex(6), scope: Faker::Lorem.words(number: 2).join(' '), grant_type: ::Itil::CredentialsConstants::INVERTED_GRANT['auth_code'], req_type: ::Itil::CredentialsConstants::REQUEST_TYPE.invert['request_header'] }), token: ({ access_token: SecureRandom.hex(6), refresh_token: SecureRandom.hex(6) }) }), oauth_token: ({ 'access_token' => SecureRandom.hex(6), 'refresh_token' => SecureRandom.hex(6), 'expires_at' => (Time.zone.now + 50.minutes).to_i }) }
      post(:create, params: construct_params(params)[:params])
      assert_response(201)
      cred_response = JSON.parse(response.body)
      match_json(credential_pattern(cred_response))
    end

    it 'create no auth valid with empty credentials' do
      params = { name: Faker::Lorem.words(number: 10).join(' '), credential_type: ::Itil::CredentialsConstants::INVERT_TYPES['No Auth'], credential_data: ({ credentials: ({ }) }) }
      post(:create, params: construct_params(params)[:params])
      assert_response(201)
      cred_response = JSON.parse(response.body)
      match_json(credential_pattern(cred_response))
    end

    it 'create oauth2 valid - with audit log flag enabled' do
      allow(controller).to receive(:load_orchestration_apps).and_return(non_installed_resp)
      params = { name: Faker::Lorem.words(number: 10).join(' '), credential_type: ::Itil::CredentialsConstants::INVERT_TYPES['OAuth 2.0'], credential_data: ({ credentials: ({ client_id: SecureRandom.hex(6), client_secret: SecureRandom.hex(6), scope: Faker::Lorem.words(number: 2).join(' '), grant_type: ::Itil::CredentialsConstants::INVERTED_GRANT['auth_code'], req_type: ::Itil::CredentialsConstants::REQUEST_TYPE.invert['request_header'] }), token: ({ access_token: SecureRandom.hex(6), refresh_token: SecureRandom.hex(6) }) }), oauth_token: ({ 'access_token' => SecureRandom.hex(6), 'refresh_token' => SecureRandom.hex(6), 'expires_at' => (Time.zone.now + 50.minutes).to_i }) }
      post :create, params: construct_params(params)[:params]
      assert_response(201)
      credential = Itil::Credentials.last
      credential.parse_model_changes({credential_type: [1, 4], credential_data: [nil, { 'credentials' => { grant_type: 1, req_type: 1, scope: 'user:read', app_name: 'zoom_-_orch' } }.to_json], name: credential.name })
    end

    it 'create oauth2 valid - with audit log flag enabled, without credential_type' do
      allow(controller).to receive(:load_orchestration_apps).and_return(non_installed_resp)
      params = { name: Faker::Lorem.words(number: 10).join(' '), credential_type: ::Itil::CredentialsConstants::INVERT_TYPES['OAuth 2.0'], credential_data: ({ credentials: ({ client_id: SecureRandom.hex(6), client_secret: SecureRandom.hex(6), scope: Faker::Lorem.words(number: 2).join(' '), grant_type: ::Itil::CredentialsConstants::INVERTED_GRANT['auth_code'], req_type: ::Itil::CredentialsConstants::REQUEST_TYPE.invert['request_header'] }), token: ({ access_token: SecureRandom.hex(6), refresh_token: SecureRandom.hex(6) }) }), oauth_token: ({ 'access_token' => SecureRandom.hex(6), 'refresh_token' => SecureRandom.hex(6), 'expires_at' => (Time.zone.now + 50.minutes).to_i }) }
      post :create, params: construct_params(params)[:params]
      assert_response(201)
      credential = Itil::Credentials.last
      credential.parse_model_changes({credential_data: [nil, { 'credentials' => { grant_type: 1, req_type: 1, scope: 'user:read', app_name: 'zoom_-_orch'}}.to_json], name: credential.name })
    end

    it 'create oauth2 valid - with audit log flag enabled, without credential_type case1' do
      allow(controller).to receive(:load_orchestration_apps).and_return(non_installed_resp)
      params = { name: Faker::Lorem.words(number: 10).join(' '), credential_type: ::Itil::CredentialsConstants::INVERT_TYPES['OAuth 2.0'], credential_data: ({ credentials: ({ client_id: SecureRandom.hex(6), client_secret: SecureRandom.hex(6), scope: Faker::Lorem.words(number: 2).join(' '), grant_type: ::Itil::CredentialsConstants::INVERTED_GRANT['auth_code'], req_type: ::Itil::CredentialsConstants::REQUEST_TYPE.invert['request_header'] }), token: ({ access_token: SecureRandom.hex(6), refresh_token: SecureRandom.hex(6) }) }), oauth_token: ({ 'access_token' => SecureRandom.hex(6), 'refresh_token' => SecureRandom.hex(6), 'expires_at' => (Time.zone.now + 50.minutes).to_i }) }
      post :create, params: construct_params(params)[:params]
      assert_response(201)
      credential = Itil::Credentials.last
      credential.parse_model_changes({credential_data: [{'credentials' => {grant_type: 1, req_type: 1, scope: 'user:read1', app_name: 'zoom_-_orch'}}.to_json, {'credentials' => {grant_type: 1, req_type: 1, scope: 'user:read', app_name: 'slack_-_orch'}}.to_json], name: credential.name })
    end

    it 'create oauth2 valid - with audit log flag enabled, without credential_type case2' do
      allow(controller).to receive(:load_orchestration_apps).and_return(non_installed_resp)
      params = { name: Faker::Lorem.words(number: 10).join(' '), credential_type: ::Itil::CredentialsConstants::INVERT_TYPES['OAuth 2.0'], credential_data: ({ credentials: ({ client_id: SecureRandom.hex(6), client_secret: SecureRandom.hex(6), scope: Faker::Lorem.words(number: 2).join(' '), grant_type: ::Itil::CredentialsConstants::INVERTED_GRANT['auth_code'], req_type: ::Itil::CredentialsConstants::REQUEST_TYPE.invert['request_header'] }), token: ({ access_token: SecureRandom.hex(6), refresh_token: SecureRandom.hex(6) }) }), oauth_token: ({ 'access_token' => SecureRandom.hex(6), 'refresh_token' => SecureRandom.hex(6), 'expires_at' => (Time.zone.now + 50.minutes).to_i }) }
      post :create, params: construct_params(params)[:params]
      assert_response(201)
      credential = Itil::Credentials.last
      credential.parse_model_changes({credential_data: [{'credentials' => {grant_type: 1, req_type: 1, scope: 'user:read1', app_name: 'zoom_-_orch'}}.to_json, {'credentials' => {grant_type: 1, req_type: 1, scope: 'user:read', app_name: '...'}}.to_json], name: credential.name })
    end

    it 'check expires in' do
      params = { name: Faker::Lorem.words(number: 10).join(' '), credential_type: ::Itil::CredentialsConstants::INVERT_TYPES['OAuth 2.0'], credential_data: ({ credentials: ({ client_id: SecureRandom.hex(6), client_secret: SecureRandom.hex(6), scope: Faker::Lorem.words(number: 2).join(' '), grant_type: ::Itil::CredentialsConstants::INVERTED_GRANT['auth_code'], req_type: ::Itil::CredentialsConstants::REQUEST_TYPE.invert['request_header'] }), token: ({ access_token: SecureRandom.hex(6), refresh_token: SecureRandom.hex(6) }) }), oauth_token: ({ 'access_token' => SecureRandom.hex(6), 'refresh_token' => SecureRandom.hex(6), 'expires_in' => (Time.zone.now + 50.minutes).to_i }) }
      post(:create, params: construct_params(params)[:params])
      assert_response(201)
      cred_response = JSON.parse(response.body)
      credential = Account.current.itil_credentials.find_by(id: cred_response['credential']['id'])
      key = (Itil::RedisKeys::OAUTH2_CREDENTIAL % { account_id: Account.current.id, obj_id: credential.id })
      expect((BaseRedis.get_expiry(key) != -1)).to be_truthy
    end

    it 'jwt oauth token' do
      post(:create, params: construct_params(name: Faker::Lorem.words(number: 10).join(' '), credential_type: ::Itil::CredentialsConstants::INVERT_TYPES['OAuth 2.0'], credential_data: ({ credentials: ({ client_id: SecureRandom.hex(6), client_secret: SecureRandom.hex(6) }), token: ({ access_token: SecureRandom.hex(6) }) }), oauth_token: ({ 'access_token' => JWT.encode(create_ticket.as_json, SecureRandom.hex(6)), 'expires_at' => (Time.now.to_i + 50.minutes.to_i) }))[:params])
      assert_response(201)
      match_json(credential_pattern(JSON.parse(response.body)))
    end

    it 'check access token' do
      access_token = SecureRandom.hex(6)
      params = { name: Faker::Lorem.words(number: 10).join(' '), credential_type: ::Itil::CredentialsConstants::INVERT_TYPES['OAuth 2.0'], credential_data: ({ credentials: ({ client_id: SecureRandom.hex(6), client_secret: SecureRandom.hex(6), scope: Faker::Lorem.words(number: 2).join(' '), grant_type: ::Itil::CredentialsConstants::INVERTED_GRANT['auth_code'], req_type: ::Itil::CredentialsConstants::REQUEST_TYPE.invert['request_header'] }), token: ({ access_token: access_token, refresh_token: SecureRandom.hex(6), expires_at: (Time.zone.now + 50.minutes).to_i }) }), oauth_token: ({ 'access_token' => access_token, 'refresh_token' => SecureRandom.hex(6), 'expires_at' => (Time.zone.now + 50.minutes).to_i }) }
      post(:create, params: construct_params(params)[:params])
      cred_response = JSON.parse(response.body)
      credential = Account.current.itil_credentials.find_by(id: cred_response['credential']['id'])
      access_token_cred = credential.access_token
      expect(access_token_cred).to(eq(access_token))
    end

    it 'index valid' do
      get(:index, params: controller_params({})[:params])
      assert_response(200)
    end

    it 'index invalid' do
      get(:index, params: controller_params(type: Faker::Lorem.words(number: 2).join(' '))[:params])
      match_json([bad_request_error_pattern('type', :invalid_field)])
      assert_response(400)
    end

    it 'show valid' do
      new_access_token = SecureRandom.hex(6)
      allow_any_instance_of(OauthHelper).to receive(:grant_client_credential).and_return(Response.new(access_token: new_access_token, expires_at: (Time.zone.now + 50.minutes).to_i).to_data)
      access_token = SecureRandom.hex(6)
      params = { name: Faker::Lorem.words(number: 10).join(' '), credential_type: ::Itil::CredentialsConstants::INVERT_TYPES['OAuth 2.0'], credential_data: ({ credentials: ({ client_id: SecureRandom.hex(6), client_secret: SecureRandom.hex(6), scope: Faker::Lorem.words(number: 2).join(' '), grant_type: ::Itil::CredentialsConstants::INVERTED_GRANT['client_credential'], req_type: ::Itil::CredentialsConstants::REQUEST_TYPE.invert['request_header'] }), token: ({ access_token: access_token, refresh_token: SecureRandom.hex(6), expires_at: (Time.zone.now + 50.minutes).to_i }) }), oauth_token: ({ 'access_token' => access_token, 'refresh_token' => SecureRandom.hex(6), 'expires_at' => (Time.zone.now + 50.minutes).to_i }) }
      post(:create, params: construct_params(params)[:params])
      cred_response = JSON.parse(response.body)
      get(:show, params: controller_params(id: cred_response['credential']['id'])[:params])
      assert_response(200)
      cred_response = JSON.parse(response.body)
      match_json(credential_pattern(cred_response))
    end

    it 'show invalid' do
      get(:show, params: controller_params(id: Random.rand(999))[:params])
      assert_response(404)
    end

    def create_invalid_parameters
      params = { name: Faker::Lorem.words(number: 10).join(' '), type: ::Itil::CredentialsConstants::INVERT_TYPES['No Auth'] }
      post(:create, params: construct_params(params)[:params])
      match_json([bad_request_error_pattern('type', :invalid_field)])
      assert_response(400)
    end

    it 'update no auth credential valid' do
      create_params = { name: Faker::Lorem.words(number: 10).join(' '), credential_type: ::Itil::CredentialsConstants::INVERT_TYPES['No Auth'] }
      post(:create, params: construct_params(create_params)[:params])
      credential_id = JSON.parse(response.body)['credential']['id']
      update_params = { name: Faker::Lorem.words(number: 10).join(' ') }
      put(:update, params: construct_params({ id: credential_id }.merge(update_params), update_params)[:params])
      assert_response(200)
      cred_response = JSON.parse(response.body)
      expect((update_params[:name] == cred_response['credential']['name'])).to be_truthy
      match_json(credential_pattern(cred_response))
    end

    it 'update basic auth valid' do
      params = { name: Faker::Lorem.words(number: 10).join(' '), credential_type: ::Itil::CredentialsConstants::INVERT_TYPES['Basic Auth'], credential_data: ({ credentials: ({ username: Faker::Internet.email, password: 'xyz' }) }) }
      post(:create, params: construct_params(params)[:params])
      credential_id = JSON.parse(response.body)['credential']['id']
      update_params = { name: Faker::Lorem.words(number: 10).join(' ') }
      put(:update, params: construct_params({ id: credential_id }.merge(update_params), update_params)[:params])
      assert_response(200)
      cred_response = JSON.parse(response.body)
      expect((update_params[:name] == cred_response['credential']['name'])).to be_truthy
      match_json(credential_pattern(cred_response))
    end

    it 'update api key auth valid' do
      params = { name: Faker::Lorem.words(number: 10).join(' '), credential_type: ::Itil::CredentialsConstants::INVERT_TYPES['API Key'], credential_data: ({ credentials: ({ api_key: SecureRandom.hex(6), api_value: 'xyz' }) }) }
      post(:create, params: construct_params(params)[:params])
      credential_id = JSON.parse(response.body)['credential']['id']
      update_params = { name: Faker::Lorem.words(number: 10).join(' ') }
      put(:update, params: construct_params({ id: credential_id }.merge(update_params), update_params)[:params])
      assert_response(200)
      cred_response = JSON.parse(response.body)
      expect((update_params[:name] == cred_response['credential']['name'])).to be_truthy
      match_json(credential_pattern(cred_response))
    end

    describe '#credential_data=' do
      let(:subject) { Itil::Credentials.new }
      let(:credential_type) { 'some_credential_type' }
      let(:credential_auth_map) { 'api_key' }
      let(:val) { { 'credentials' => { 'some_auth_key' => 'auth_token' }, 'token' => {} } }
      before do
        allow(subject).to receive(:credential_type).and_return(credential_type)
        allow(subject).to receive(:credential_auth_map).and_return(credential_auth_map)
        allow(subject).to receive(:oauth2?).and_return(false)
        allow(subject).to receive(:write_attribute)
      end
      context 'when credential_type is not "No Auth" and not oauth2' do
        context 'when the token is not present in val' do
          let(:val) { { 'credentials' => { 'api_key' => '' }, 'token' => {} } }
          it 'uses the token from credential_data if present' do
            allow(subject).to receive(:credential_data).and_return({ 'credentials' => { 'api_key' => 'previous_token' } })
            subject.credential_data = val
            expect(val['credentials'][credential_auth_map]).to eq('previous_token')
          end
        end

        context 'when credential_data has the key but the value is nil' do
          let(:val) { { 'credentials' => { 'api_key' => '' }, 'token' => {} } }
          before do
            allow(subject).to receive(:credential_data).and_return({ 'credentials' => { 'api_key' => 'old_token' } })
          end
          it 'uses the token from credential_data if present' do
            subject.credential_data = val
            expect(val['credentials'][credential_auth_map]).to eq('old_token')
          end
        end
        context 'when credential_data is empty' do
          let(:val) { { 'credentials' => { 'api_key' => '' }, 'token' => {} } }
          before do
            allow(subject).to receive(:credential_data).and_return(nil)
          end
          it 'uses the token from credential_data if present' do
            subject.credential_data = val
            expect(val['credentials'][credential_auth_map]).to eq('')
          end
        end

        context 'when credentials is empty' do
          let(:val) { { 'credentials' => { 'api_key' => '' }, 'token' => {} } }
          before do
            allow(subject).to receive(:credential_data).and_return({ 'credentials' => nil})
          end
          it 'uses the token from credential_data if present' do
            subject.credential_data = val
            expect(val['credentials'][credential_auth_map]).to eq('')
          end
        end

        context 'when api_key is empty' do
          let(:val) { { 'credentials' => { 'api_key' => '' }, 'token' => {} } }
          before do
            allow(subject).to receive(:credential_data).and_return({'credentials' => { 'api_key' => '' } })
          end
          it 'uses the token from credential_data if present' do
            subject.credential_data = val
            expect(val['credentials'][credential_auth_map]).to eq('')
          end
        end
      end
    end

    it 'update no auth credential valid - active/deactive' do
      create_params = { name: Faker::Lorem.words(number: 10).join(' '), credential_type: ::Itil::CredentialsConstants::INVERT_TYPES['No Auth'] }
      post(:create, params: construct_params(create_params)[:params])
      credential = JSON.parse(response.body)['credential']
      update_params = { active: 0, name: credential['name'] }
      put(:update, params: construct_params({ id: credential['id'] }.merge(update_params), update_params)[:params])
      assert_response(200)
      credential = Itil::Credentials.last
      credential.parse_model_changes({active: [1, 0]})
    end

    it 'destroy credential' do
      create_params = { name: Faker::Lorem.words(number: 10).join(' '), credential_type: ::Itil::CredentialsConstants::INVERT_TYPES['No Auth'] }
      post(:create, params: construct_params(create_params)[:params])
      credential_id = JSON.parse(response.body)['credential']['id']
      params = { id: credential_id }
      delete(:destroy, params: construct_params(params)[:params])
      assert_response(204)
      expect(Account.current.itil_credentials.find_by(id: params[:id]).nil?).to(eq(true))
    end

    it 'get auth url' do
      params = { credential_data: ({ credentials: ({ client_id: Random.rand(1000), client_secret: Faker::Internet.password, auth_url: Faker::Internet.url, token_url: Faker::Internet.url, grant_type: ::Itil::CredentialsConstants::INVERTED_GRANT['auth_code'], req_type: ::Itil::CredentialsConstants::REQUEST_TYPE.invert['request_header'] }) }) }
      post(:authenticate_token, params: construct_params(params)[:params])
      assert_response(200)
      match_json(get_auth_url_pattern(JSON.parse(response.body)))
    end

    it 'get client credential invalid' do
      begin
        (allow_any_instance_of(OAuth2::Strategy::ClientCredentials).to receive(:get_token).and_return(success: true)
         params = { credential_data: ({ credentials: ({ client_id: Random.rand(1000), client_secret: Faker::Internet.password, auth_url: Faker::Internet.url, token_url: Faker::Internet.url, grant_type: ::Itil::CredentialsConstants::INVERTED_GRANT['client_credential'], req_type: ::Itil::CredentialsConstants::REQUEST_TYPE.invert['request_header'] }) }) }
         post(:authenticate_token, params: construct_params(params)[:params])
         assert_response(400)
         match_json(invalid_client_cred_pattern(JSON.parse(response.body))))
      ensure

      end
    end

    it 'oauth 2.0 credential creation throw exception' do
      begin
        (allow_any_instance_of(OAuth2::Strategy::ClientCredentials).to receive(:get_token).and_raise(StandardError.new('Auth error'))
         params = { credential_data: ({ credentials: ({ client_id: Random.rand(1000), client_secret: Faker::Internet.password, auth_url: Faker::Internet.url, token_url: Faker::Internet.url, grant_type: ::Itil::CredentialsConstants::INVERTED_GRANT['client_credential'], req_type: ::Itil::CredentialsConstants::REQUEST_TYPE.invert['request_header'] }) }) }
         post(:authenticate_token, params: construct_params(params)[:params])
         assert_response(400))
      ensure

      end
    end

    it 'oauth 2.0 credential creation throw exception with detailed error context' do
      begin
        allow(Rails.logger).to receive(:error)
        allow(NewRelic::Agent).to receive(:notice_error)

        error_message = 'OAuth authentication failed'
        allow_any_instance_of(OauthHelper).to receive(:grant_client_credential).and_raise(StandardError.new(error_message))

        params = {
          credential_data: ({
            credentials: ({
              client_id: Random.rand(1000),
              client_secret: Faker::Internet.password,
              auth_url: Faker::Internet.url,
              token_url: Faker::Internet.url,
              grant_type: ::Itil::CredentialsConstants::INVERTED_GRANT['client_credential'],
              req_type: ::Itil::CredentialsConstants::REQUEST_TYPE.invert['request_header']
            }),
            some_other_data: 'test_value'
          })
        }

        post(:authenticate_token, params: construct_params(params)[:params])

        assert_response(400)

        # Verify error context is logged
        expect(Rails.logger).to have_received(:error).with(/Error while adding oauth credentials for account: #{Account.current.id}/)

        # Verify NewRelic is called with proper error context
        expect(NewRelic::Agent).to have_received(:notice_error) do |error, options|
          expect(error).to be_a(Workflow::Exceptions::Credential::OAuthAuthenticationError)
          expect(error.message).to include(error_message)
          expect(options[:custom_params]).to include(
            component: 'credentials_controller',
            operation: 'authenticate_token',
            grant_type: ::Itil::CredentialsConstants::INVERTED_GRANT['client_credential'],
            error_class: 'StandardError',
            error_message: error_message
          )
        end
      ensure

      end
    end

    it 'get client credential valid' do
      begin
        (allow_any_instance_of(OAuth2::Strategy::ClientCredentials).to receive(:get_token).and_return(Response.new(access_token: SecureRandom.hex(8), expires_at: (Time.zone.now + 50.minutes).to_i))
         params = { credential_data: ({ credentials: ({ client_id: Random.rand(1000), client_secret: Faker::Internet.password, auth_url: Faker::Internet.url, token_url: Faker::Internet.url, grant_type: ::Itil::CredentialsConstants::INVERTED_GRANT['client_credential'], req_type: ::Itil::CredentialsConstants::REQUEST_TYPE.invert['request_header'], scope: 'client_credential' }) }) }
         post(:authenticate_token, params: construct_params(params)[:params])
         assert_response(200)
         match_json(valid_client_cred_pattern(JSON.parse(response.body))))
      ensure

      end
    end

    it 'oauth helper initialize' do
      client_id = Random.rand(1000)
      client_secret = Faker::Internet.password
      credential = { grant_type: ::Itil::CredentialsConstants::INVERTED_GRANT['client_credential'], req_type: ::Itil::CredentialsConstants::REQUEST_TYPE.invert['request_header'], app_name: 'test', token_url: Faker::Internet.url, client_id: client_id, client_secret: client_secret, scope: 'client_credential' }
      client_auth = ::Itil::CredentialsConstants::REQUEST_TYPE.invert['request_header']
      oauth_helper = OauthHelper.new(credential, client_auth)
      expect(oauth_helper.oauth2_client.options[:scope]).to(eq(credential[:scope]))
    end

    it 'auth url invalid grant type' do
      invalid_grant_type = ::Itil::CredentialsConstants::GRANT_TYPE.keys.max + 1
      params = { credential_data: ({ credentials: ({ client_id: Random.rand(1000), client_secret: Faker::Internet.password, auth_url: Faker::Internet.url, token_url: Faker::Internet.url, grant_type: invalid_grant_type, req_type: ::Itil::CredentialsConstants::REQUEST_TYPE.invert['request_header'] }) }) }
      post(:authenticate_token, params: construct_params(params)[:params])
      assert_response(400)
      match_json(invalid_grant_pattern(JSON.parse(response.body)))
    end
    it 'oauth callback success' do
      begin
        (allow_any_instance_of(OAuth2::Strategy::AuthCode).to receive(:get_token).and_return(Response.new(access_token: SecureRandom.hex(8), expires_at: (Time.zone.now + 50.minutes).to_i))
         params = { credential_data: ({ credentials: ({ client_id: Random.rand(1000), client_secret: Faker::Internet.password, auth_url: Faker::Internet.url, token_url: Faker::Internet.url, grant_type: ::Itil::CredentialsConstants::INVERTED_GRANT['auth_code'], req_type: ::Itil::CredentialsConstants::REQUEST_TYPE.invert['request_header'] }) }), iss: 'oauth2_callback', iat: Time.now.to_i, exp: (Time.zone.now + 10.minutes).to_i }
         auth_params = JWT.encode(params, AuthHelper.get_service_secret('oauth2_callback'))
         code = SecureRandom.hex(12)
         get(:oauth_callback, params: controller_params(state: auth_params, code: code)[:params])
         assert_response(200)
         match_json(grant_pattern(JSON.parse(response.body))))
      ensure

      end
    end
    it 'oauth callback invalid' do
      begin
        (allow_any_instance_of(OAuth2::Strategy::AuthCode).to receive(:get_token).and_return(success: true)
         params = { credential_data: ({ credentials: ({ client_id: Random.rand(1000), client_secret: Faker::Internet.password, auth_url: Faker::Internet.url, token_url: Faker::Internet.url, grant_type: ::Itil::CredentialsConstants::INVERTED_GRANT['auth_code'] }) }), iss: 'oauth2_callback', iat: Time.now.to_i, exp: (Time.zone.now + 10.minutes).to_i }
         auth_params = JWT.encode(params, AuthHelper.get_service_secret('oauth2_callback'))
         code = SecureRandom.hex(12)
         get(:oauth_callback, params: controller_params(state: auth_params, code: code)[:params])
         assert_response(400)
         match_json(grant_pattern(JSON.parse(response.body))))
      ensure

      end
    end
    it 'oauth callback exception' do
      begin
        (allow_any_instance_of(OAuth2::Strategy::AuthCode).to receive(:get_token).and_return(success: true)
         params = { credential_data: ({ credentials: ({ client_id: Random.rand(1000), client_secret: Faker::Internet.password, auth_url: Faker::Internet.url, token_url: Faker::Internet.url, grant_type: ::Itil::CredentialsConstants::INVERTED_GRANT['auth_code'] }) }), iss: 'oauth2_callback', iat: Time.now.to_i, exp: (Time.zone.now - 10.minutes).to_i }
         auth_params = JWT.encode(params, AuthHelper.get_service_secret('oauth2_callback'))
         code = SecureRandom.hex(12)
         get(:oauth_callback, params: controller_params(state: auth_params, code: code)[:params])
         assert_response(401))
      ensure

      end
    end

    it 'check oauth response not found' do
      params = { preview_code: Random.rand(1000) }
      post(:check_oauth_response, params: construct_params(params)[:params])
      assert_response(200)
    end
    it 'check oauth response found' do
      params = { preview_code: Random.rand(1000) }
      key = Redis::RedisKeys.multi_key(:credentials_callback_code, Account.current.id, params[:preview_code])
      BaseRedis.set_key(key, { cred: :testing }.to_json.to_s)
      post(:check_oauth_response, params: construct_params(params)[:params])
      assert_response(200)
    end
    it 'search credentials' do
      params = { name: Faker::Lorem.words(number: 10).join(' '), credential_type: ::Itil::CredentialsConstants::INVERT_TYPES['Basic Auth'], credential_data: ({ credentials: ({ username: Faker::Internet.email, password: SecureRandom.hex(6) }) }) }
      post(:create, params: construct_params(params)[:params])
      cred_response = JSON.parse(response.body)
      get(:search, params: controller_params(q: cred_response.dig('credential', 'name'))[:params])
      assert_response(200)
    end
    it 'search credentials with non installed apps' do
      allow(controller).to receive(:load_orchestration_apps).and_return(non_installed_resp)
      params = { name: Faker::Lorem.words(number: 10).join(' '), credential_type: ::Itil::CredentialsConstants::INVERT_TYPES['Basic Auth'], credential_data: ({ credentials: ({ username: Faker::Internet.email, password: SecureRandom.hex(6) }) }) }
      post(:create, params: construct_params(params)[:params])
      cred_response = JSON.parse(response.body)
      get(:search, params: controller_params(q: cred_response.dig('credential', 'name'))[:params])
      assert_response(200)

    end
    it 'search credentials with installed apps' do
      allow(controller).to receive(:load_orchestration_apps).and_return(non_installed_resp)
      params = { name: Faker::Lorem.words(number: 10).join(' '), credential_type: ::Itil::CredentialsConstants::INVERT_TYPES['Basic Auth'], credential_data: ({ credentials: ({ username: Faker::Internet.email, password: SecureRandom.hex(6) }) }) }
      post(:create, params: construct_params(params)[:params])
      cred_response = JSON.parse(response.body)
      get(:search, params: controller_params(q: cred_response.dig('credential', 'name'))[:params])
      assert_response(200)

    end
    it 'oauth callback success - esm enabled' do

      (allow_any_instance_of(OAuth2::Strategy::AuthCode).to receive(:get_token).and_return(Response.new( access_token: SecureRandom.hex(8), expires_at: (Time.zone.now + 50.minutes).to_i ))
       params = {
         credential_data: { credentials: { client_id: Random.rand(1000), client_secret: Faker::Internet.password,
                                           auth_url: Faker::Internet.url, token_url: Faker::Internet.url, grant_type: ::Itil::CredentialsConstants::INVERTED_GRANT['auth_code'], req_type: ::Itil::CredentialsConstants::REQUEST_TYPE.invert['request_header'] } }, iss: 'oauth2_callback', iat: Time.now.to_i, exp: (Time.zone.now + 10.minutes).to_i
       }
       auth_params = JWT.encode(params, AuthHelper.get_service_secret('oauth2_callback'))
       code = SecureRandom.hex(12)
       controller_params = controller_params(state: auth_params, code: code)
       get(:oauth_callback, params: controller_params[:params])
       assert_response(200)
       match_json(grant_pattern(JSON.parse(response.body))))
    end
    it 'create credential with random params' do
      params = { name: Faker::Lorem.words(number: 10).join(' '), credential_type: ::Itil::CredentialsConstants::INVERT_TYPES['No Auth'], test1: 'sample_test1', test2: 'sample_test1' }
      post(:create, params: construct_params(params)[:params])
      assert_response(400)
      match_json([bad_request_error_pattern(:test1, :invalid_field, message: 'Unexpected/invalid field in request'), bad_request_error_pattern(:test2, :invalid_field, message: 'Unexpected/invalid field in request')])
    end
    describe 'list' do
      before(:each) do
        @app_name = Itil::CredentialsConstants::DEVOPS_APP_NAME[0]
        @account.reload
        @account.technicians.first.make_current
        @global_workspace = Account.current.workspaces.find_by(display_id: (Workspace::GLOBAL_WORKSPACE_DISPLAY_ID))
        @global_workspace.make_current
        params = { name: Faker::Lorem.words(number: 10).join(' '), credential_type: ::Itil::CredentialsConstants::INVERT_TYPES['Personal Access Token'], active: true, credential_data: ({ credentials: ({ app_name: @app_name, personal_access_token: SecureRandom.hex(6) }) }) }
        post :create, params: construct_params(params)[:params]
        @create_cred_response = JSON.parse(response.body)
        @search_key = @create_cred_response.dig('credential', 'name')
        @original_wrapper = controller.class._wrapper_options
        controller.class.wrap_parameters false
      end
      after(:each) do
        controller.class._wrapper_options = @original_wrapper
      end
      it 'should list credentials based on app_name, search_key, credential_type' do
        get :list,  params: controller_params({app_name: @app_name, credential_type: 5, search_key: @search_key, workspace_id: 2})[:params]
        assert_response(200)
        match_json(credential_list_pattern(@create_cred_response))
      end
      it 'should not render credentials if app_name does not belong devops apps' do
        get :list, params: controller_params({app_name: Faker::Lorem.word, credential_type: 5, search_key: @search_key, workspace_id: 2})[:params]
        match_json([bad_request_error_pattern(:app_name, :not_included, list: Itil::CredentialsConstants::DEVOPS_APP_NAME.join(','))])
        assert_response(400)
      end
      it 'should not render credentials if credentials type does not belong to credential_type' do
        get :list, params: controller_params({app_name: @app_name, credential_type: 7, search_key: @search_key, workspace_id: 2})[:params]
        match_json([bad_request_error_pattern(:credential_type, :not_included, list: Itil::CredentialsConstants::TYPES.keys.join(','))])
        assert_response(400)
      end
      it 'should not render credentials if params other than app_name credential_type and search_key is entered' do
        get :list, params: controller_params({app_name: @app_name, credential_type: 5, random_param: @search_key, workspace_id: 2})[:params]
        match_json([bad_request_error_pattern(:random_param, :invalid_field)])
        assert_response(400)
      end
    end

    describe 'index' do
      before(:each) do
        login_admin
        @key = MemcacheKeys::MARKETPLACE_DEVOPS_CATEGORY
        MemcacheKeys.delete_from_cache(@key)
        @account.reload
        @account.technicians.first.make_current
        @global_workspace = Account.current.workspaces.find_by(display_id: (Workspace::GLOBAL_WORKSPACE_DISPLAY_ID))
        @global_workspace.make_current
      end

      it 'should return devops apps when devops and itil modeules enabled and cache returns proper apps' do
        allow_any_instance_of(Account).to receive(:features_included?).and_call_original
        allow_any_instance_of(Account).to receive(:features_included?).with(:devops_platform).and_return(true)
        allow_any_instance_of(Account).to receive(:features_included?).with(:itil_modules).and_return(true)
        allow(controller).to receive(:load_orchestration_apps).and_return(installed_resp)
        allow(Cache::Memcache::Global).to receive(:fetch_mkp_devops_apps_from_cache).and_return(devops_response)
        get :index, params: controller_params(workspace_id: @global_workspace.display_id)[:params]
        response_data = JSON.parse(response.body)['mkp_data']['github_devops']
        expected_data = {category_id: 154, display_name: 'Github Connector', id: nil}
        assert_response(200)
        expect(response_data.transform_keys(&:to_sym)).to eq(expected_data)
      end

      it 'should return only orch apps when devops not enabled' do
        allow_any_instance_of(Account).to receive(:features_included?).and_call_original
        allow_any_instance_of(Account).to receive(:features_included?).with(:devops_platform).and_return(false)
        allow(controller).to receive(:load_orchestration_apps).and_return(installed_resp)
        allow(Cache::Memcache::Global).to receive(:fetch_mkp_devops_apps_from_cache).and_return(devops_response)
        get :index, params: controller_params(workspace_id: @global_workspace.display_id)[:params]
        expect(JSON.parse(response.body)['mkp_data'].keys).to eq(%w(dropbox_-_saas_management pagerduty_-_orch zoom_-_orch jira_-_orch adobe_sign_-_orch))
        assert_response(200)
      end

      it 'should return only orch apps when devops apps are not rendered' do
        allow_any_instance_of(Account).to receive(:features_included?).and_call_original
        allow_any_instance_of(Account).to receive(:features_included?).with(:devops_platform).and_return(true)
        allow(controller).to receive(:load_orchestration_apps).and_return(installed_resp)
        allow(Cache::Memcache::Global).to receive(:fetch_mkp_devops_apps_from_cache).and_return(installed_resp[:installed_apps])
        get :index, params: controller_params(workspace_id: @global_workspace.display_id)[:params]
        expect(JSON.parse(response.body)['mkp_data'].keys).to eq(%w(dropbox_-_saas_management pagerduty_-_orch zoom_-_orch jira_-_orch adobe_sign_-_orch))
        assert_response(200)
      end

      it 'should return only orch apps when devops cache retruns empty hash' do
        allow_any_instance_of(Account).to receive(:features_included?).and_call_original
        allow_any_instance_of(Account).to receive(:features_included?).with(:devops_platform).and_return(true)
        allow(controller).to receive(:load_orchestration_apps).and_return(installed_resp)
        allow(Cache::Memcache::Global).to receive(:fetch_mkp_devops_apps_from_cache).and_return({})
        get :index, params: controller_params(workspace_id: @global_workspace.display_id)[:params]
        expect(JSON.parse(response.body)['mkp_data'].keys).to eq(%w(dropbox_-_saas_management pagerduty_-_orch zoom_-_orch jira_-_orch adobe_sign_-_orch))
        assert_response(200)
      end
    end

    def devops_response
      azure_devops = Itil::CredentialsConstants::DEVOPS_APP_NAME[1]
      github_devops = Itil::CredentialsConstants::DEVOPS_APP_NAME[0]
      jira_devops = Itil::CredentialsConstants::DEVOPS_APP_NAME[2]
      { azure_devops => ({ id: '8941', name: '', type: 'marketplace', subscription_type: 'free', state: (['live']), categories: ([{ id: '11', name: 'azure_devops', type: 'product', product: 'freshservice', global_category: ({ id: '151', name: 'DevOps' }) }]), 'locale' => ({ 'texts' => ({ 'display_name' => 'Azure DevOps Connector' }) }) }),
        github_devops => ({ id: '8941', name: '', type: 'marketplace', subscription_type: 'free', state: (['live']), categories: ([{ id: '11', name: 'github_devops', type: 'product', product: 'freshservice', global_category: ({ id: '151', name: 'DevOps' }) }]), 'locale' => ({ 'texts' => ({ 'display_name' => 'Github Connector' }) }) }),
        jira_devops => ({ id: '8941', name: '', type: 'marketplace', subscription_type: 'free', state: (['live']), categories: ([{ id: '11', name: 'github_devops', type: 'product', product: 'freshservice', global_category: ({ id: '151', name: 'DevOps' }) }]), 'locale' => ({ 'texts' => ({ 'display_name' => 'jira Connector' }) }) })
        }
    end

    def non_installed_resp
      { installed_apps: ({ 'gsuite_-_orch' => ({ id: '134', app_id: '133', version_id: '11341' }) }), non_installed_apps: ({ 'dropbox_-_saas_management' => ({ id: '8941', name: 'zoom_-_orch', type: 'marketplace', subscription_type: 'free', state: (['live']), categories: ([{ id: '136', name: 'Orchestration Apps', type: 'product', product: 'freshservice', global_category: ({ id: '94', name: 'Bots & Workflows' }) }]), locale: ({ texts: ({ display_name: 'Zoom - Orch' }) }) }) }) }
    end
    def installed_resp
      { installed_apps: ({ 'dropbox_-_saas_management' => ({ id: '134', app_id: '133', version_id: '11341' }),
                           'pagerduty_-_orch' => ({ id: '135', app_id: '134', version_id: '11342' }),
                           'zoom_-_orch' => ({ id: '136', app_id: '135', version_id: '11343' }),
                           'jira_-_orch' => ({ id: '137', app_id: '136', version_id: '11344' }),
                           'adobe_sign_-_orch' => ({ id: '138', app_id: '137', version_id: '11345' })
                        }),
        non_installed_apps: ({ 'gsuite_-_orch' => ({ id: '8941', name: 'zoom_-_orch', type: 'marketplace', subscription_type: 'free', state: (['live']), categories: ([{ id: '136', name: 'Orchestration Apps', type: 'product', product: 'freshservice', global_category: ({ id: '94', name: 'Bots & Workflows' }) }]), locale: ({ texts: ({ display_name: 'Zoom - Orch' }) }) }) }) }
    end
    class Response
      attr_accessor(:arg, :access_token, :to_hash, :token, :to_data)
      def initialize(arg)
        self.token = arg[:access_token]
        self.to_hash = arg
        self.to_data = { data: arg }
      end
    end
  end
end
