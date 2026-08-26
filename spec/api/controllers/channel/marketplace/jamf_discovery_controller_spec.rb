# frozen_string_literal: true
require 'spec_helper'
module Channel
  module Marketplace
    RSpec.describe JamfDiscoveryController, type: :controller, v2_controller: true do
      include JamfConnectorHelper
      include ::Itil::CredentialsConstants
      include ::CredentialsHelper
      include DepartmentsTestHelper

      before do
        setup
        stub_private_api
        @controller.request.env['HTTP_AUTHORIZATION'] = auth_token
      end

      before_all do
        Account.current.itil_credentials.destroy_all
      end

      describe '#force_jwt_auth_except_actions' do
        it 'returns verify_credential, sync, and sync_status as excepted actions' do
          expect(@controller.safe_send(:force_jwt_auth_except_actions)).to eq(%i[verify_credential sync sync_status])
        end
      end

      describe '#force_jwt_auth?' do
        before do
          allow(@controller).to receive(:channel_api_jwt_enforced?).and_return(true)
          allow(@controller).to receive(:channel_api?).and_return(true)
        end

        context 'when action is verify_credential' do
          it 'returns false (verify_credential is excepted from forced JWT)' do
            allow(@controller).to receive(:action_name).and_return('verify_credential')
            expect(@controller.safe_send(:force_jwt_auth?)).to be false
          end
        end

        context 'when action is sync' do
          it 'returns false (sync is excepted from forced JWT)' do
            allow(@controller).to receive(:action_name).and_return('sync')
            expect(@controller.safe_send(:force_jwt_auth?)).to be false
          end
        end

        context 'when action is sync_status' do
          it 'returns false (sync_status is excepted from forced JWT)' do
            allow(@controller).to receive(:action_name).and_return('sync_status')
            expect(@controller.safe_send(:force_jwt_auth?)).to be false
          end
        end

        context 'when action is not excepted from forced JWT' do
          it 'returns true' do
            allow(@controller).to receive(:action_name).and_return('destroy')
            expect(@controller.safe_send(:force_jwt_auth?)).to be true
          end
        end
      end

      describe '#jamf verify_credential' do

        it 'should verify the valid OAuth credential' do
          access_token = SecureRandom.hex(6)
          options = { name: Faker::Lorem.words(number: 10).join(' '), credential_type: Itil::CredentialsConstants::INVERT_TYPES['OAuth 2.0'], credential_data: ({ credentials: ({ client_id: SecureRandom.hex(6), client_secret: SecureRandom.hex(6), scope: Faker::Lorem.words(number: 2).join(' '), grant_type: ::Itil::CredentialsConstants::INVERTED_GRANT['auth_code'], req_type: ::Itil::CredentialsConstants::REQUEST_TYPE.invert['request_header'], token_url: Faker::Internet.url }), token: ({ access_token: access_token, refresh_token: SecureRandom.hex(6) }) }), oauth_token: ({ 'access_token' => access_token, 'refresh_token' => SecureRandom.hex(6), 'expires_at' => (Time.zone.now + 50.minutes).to_i }) }
          allow_any_instance_of(HttpRequestProxy).to receive(:verify_url).and_return(true)
          @credential = create_test_credentials(options)
          token_url = @credential.credential_data['credentials']['token_url']
          computer_url = "#{token_url}/api/v1/computers-inventory?page=0&page-size=1"
          mobile_device_url = "#{token_url}/api/v2/mobile-devices?page=0&page-size=1"
          token = "Bearer #{access_token}"
          headers = { 'Accept': 'application/json', 'Authorization': token, 'Content-Type': 'application/json', 'User-Agent': 'Freshservice/1.0'}
          stub_request(:get, computer_url).with(headers: headers).to_return(status: 200, body: '', headers: {'Content-Type': 'application/json'})
          stub_request(:get, mobile_device_url).with(headers: headers).to_return(status: 200, body: '', headers: {'Content-Type': 'application/json'})
          post :verify_credential, format: 'json', params: {credential_id: @credential.id, version: 'private'}
          assert_response(200)
        end

        it 'should throw validation error with invalid credentials' do
         access_token = SecureRandom.hex(6)
         options = { name: Faker::Lorem.words(number: 10).join(' '), credential_type: Itil::CredentialsConstants::INVERT_TYPES['OAuth 2.0'], credential_data: { 'credentials': {'client_id': SecureRandom.hex(6), 'client_secret': SecureRandom.hex(6), 'scope': '', 'grant_type': Itil::CredentialsConstants::INVERTED_GRANT['client_credential'], 'req_type': 2, 'token_url': Faker::Internet.url }, 'token': {'access_token': access_token, 'refresh_token': SecureRandom.hex(6) , 'scope': Faker::Lorem.words(number: 2).join(' '), 'token_type': 'Bearer'}}, oauth_token: {'access_token': access_token, 'refresh_token': SecureRandom.hex(6) }}
         @credential = create_test_credentials(options)
         post :verify_credential, format: 'json', params: {credential_id: @credential.id + 1 , version: 'private'}
         assert_response(400)
         match_json([bad_request_error_pattern('base', 'Credential not found.', code: :credential_not_found)])
       end

        it 'should throw validation error for the API key' do
         options = { name: Faker::Lorem.words(number: 10).join(' '), credential_type: Itil::CredentialsConstants::INVERT_TYPES['API Key'], credential_data: { 'credentials': {'api_key': SecureRandom.hex(16), 'api_value': SecureRandom.hex(16) } } }
         @credential = create_test_credentials(options)
         post :verify_credential, format: 'json', params: {credential_id: @credential.id, version: 'private'}
         assert_response(400)
         JSON.parse(response.body)['errors'].should be_eql([{'field' => 'base', 'message' => 'The provided credential is of type API Key. Only OAuth 2.0 is allowed.', 'code' => 'invalid_credential_type'}])
       end

        it 'should throw validation error when passed without credentials' do
          post :verify_credential, format: 'json', params: {version: 'private'}
          assert_response(400)
          JSON.parse(response.body).should be_eql({'description' => 'Validation failed', 'errors' => [{'field' => 'credential_id', 'message' => 'This field cannot be empty', 'code' => 'missing_field'}]})
        end

        it 'should check with invalid actions in accessible_permit_keys' do # Mocked the behaviour with invalid actions for coverage
          controller = Channel::Marketplace::JamfDiscoveryController.new
          allow(controller).to receive(:action).and_return(:verify_credentials)
          result = controller.send(:accessible_permit_keys)
          expect(result).to(be_nil)
        end

        it 'should throw error for verify_credential with wrong params ' do
          post :verify_credential, format: 'json', params: {config_id: @config_id, version: 'private'}
          assert_response(400)
          JSON.parse(response.body).should be_eql({'description' => 'Validation failed', 'errors' => [{'field' => 'config_id', 'message' => 'Unexpected/invalid field in request', 'code' => 'invalid_field'}]})
        end
      end

      it 'should sync the JAMF Devices' do
        access_token = SecureRandom.hex(6)
        options = { name: Faker::Lorem.words(number: 10).join(' '), credential_type: ::Itil::CredentialsConstants::INVERT_TYPES['OAuth 2.0'], credential_data: ({ credentials: ({ client_id: SecureRandom.hex(6), client_secret: SecureRandom.hex(6), scope: Faker::Lorem.words(number: 2).join(' '), grant_type: ::Itil::CredentialsConstants::INVERTED_GRANT['auth_code'], req_type: ::Itil::CredentialsConstants::REQUEST_TYPE.invert['request_header'], token_url: Faker::Internet.url }), token: ({ access_token: access_token, refresh_token: SecureRandom.hex(6) , token_type: 'Bearer'}) }), oauth_token: ({ 'access_token' => access_token, 'refresh_token' => SecureRandom.hex(6), 'expires_at' => (Time.zone.now + 50.minutes).to_i }) }
        @credential = create_test_credentials(options)
        config_id = Faker::Lorem.characters(number: 24)
        get :sync, params:{config_id: config_id, credential_id: @credential.id}
        assert_response(202)
      end

      describe '#jamf Sync' do
        before_all do
          @access_token = SecureRandom.hex(6)
          options = { name: Faker::Lorem.words(number: 10).join(' '), credential_type: Itil::CredentialsConstants::INVERT_TYPES['OAuth 2.0'], credential_data: { 'credentials': {'client_id': SecureRandom.hex(6), 'client_secret': SecureRandom.hex(6), 'scope': '', 'grant_type': Itil::CredentialsConstants::INVERTED_GRANT['client_credential'], 'req_type': 2, 'token_url': Faker::Internet.url }, 'token': {'access_token': @access_token, 'refresh_token': SecureRandom.hex(6) , 'scope': Faker::Lorem.words(number: 2).join(' '), 'token_type': 'Bearer'}}, oauth_token: {'access_token': @access_token, 'refresh_token': SecureRandom.hex(6) }}
          @credential = create_test_credentials(options)
          @config_id = Faker::Lorem.characters(number: 24)
        end

        it 'should sync the JAMF Devices with overwrite param' do
          post :sync, params:{config_id: @config_id, credential_id: @credential.id, overwrite_user_and_department: true}
          assert_response(202)
        end

        it 'should throw error in sync when credential id is wrong' do
          post :sync, params:{config_id: @config_id, credential_id: @credential.id + 1, overwrite_user_and_department: true}
          assert_response(400)
          JSON.parse(response.body).should be_eql({'description' => 'Validation failed', 'errors' => [{'field' => 'base', 'message' => 'Credential not found.', 'code' => 'credential_not_found'}]})
        end
      end

      describe '#jamf sync_status' do
        before_all do
         @access_token = SecureRandom.hex(6)
         options = { name: Faker::Lorem.words(number: 10).join(' '), credential_type: Itil::CredentialsConstants::INVERT_TYPES['OAuth 2.0'], credential_data: { 'credentials': {'client_id': SecureRandom.hex(6), 'client_secret': SecureRandom.hex(6), 'scope': '', 'grant_type': Itil::CredentialsConstants::INVERTED_GRANT['client_credential'], 'req_type': 2, 'token_url': Faker::Internet.url }, 'token': {'access_token': @access_token, 'refresh_token': SecureRandom.hex(6) , 'scope': Faker::Lorem.words(number: 2).join(' '), 'token_type': 'Bearer'}}, oauth_token: {'access_token': @access_token, 'refresh_token': SecureRandom.hex(6) }}
         @credential = create_test_credentials(options)
       end

        it 'should throw error when wrong params are passed' do
          get :sync_status, params: {config_ids: @config_id, format: 'json'}
          assert_response(400)
          JSON.parse(response.body).should be_eql({'description' => 'Validation failed', 'errors' => [{'field' => 'config_id', 'message' => 'This field cannot be empty', 'code' => 'missing_field'}]})
        end

        it 'should check the JAMF sync status for in progress sync' do
          config_id = Faker::Lorem.characters(number: 24)
          redis_key = Itil::RedisKeys::JAMF_SYNC_STATUS % { account_id: @account.id, config_id: config_id }
          BaseRedis.set_key(redis_key, Asset::Channel::JamfSyncStatusHelper::SYNC_STATUS['IN_PROGRESS'])
          get :sync_status, params: {config_id: config_id, format: 'json'}
          assert_response(200)
          response_data = JSON.parse(response.body)
          expect(response_data['config_id']).to be_eql(config_id)
          expect(response_data['status']).to be_eql('IN_PROGRESS')
          BaseRedis.remove_key(redis_key)
        end

        it 'should check the JAMF sync status for completed sync' do
          config_id = Faker::Lorem.characters(number: 24)
          redis_key = Itil::RedisKeys::JAMF_SYNC_STATUS % { account_id: @account.id, config_id: config_id }
          BaseRedis.set_key(redis_key, Asset::Channel::JamfSyncStatusHelper::SYNC_STATUS['COMPLETED'])
          get :sync_status, params: {config_id: config_id, format: 'json'}
          assert_response(200)
          response_data = JSON.parse(response.body)
          expect(response_data['config_id']).to be_eql(config_id)
          expect(response_data['status']).to be_eql('COMPLETED')
          BaseRedis.remove_key(redis_key)
        end

        it 'check the JAMF sync status for failed sync' do
          config_id = Faker::Lorem.characters(number: 24)
          redis_key = Itil::RedisKeys::JAMF_SYNC_STATUS % { account_id: @account.id, config_id: config_id }
          BaseRedis.set_key(redis_key, Asset::Channel::JamfSyncStatusHelper::SYNC_STATUS['FAILED'])
          get :sync_status, params: {config_id: config_id, format: 'json'}
          assert_response(200)
          response_data = JSON.parse(response.body)
          expect(response_data['config_id']).to be_eql(config_id)
          expect(response_data['status']).to be_eql('FAILED')
          BaseRedis.remove_key(redis_key)
        end

        it 'should throw error when no sync is performed' do
          config_id = Faker::Lorem.characters(number: 24)
          get :sync_status, params: {config_id: config_id, format: 'json'}
          assert_response(404)
        end
      end

      describe '#advanced_jamf_sync' do
        before do
          @installed_app = double('InstalledApplication')
          allow(@installed_app).to receive(:account).and_return(@account)
          allow_any_instance_of(Integrations::JamfAdapter).to receive(:get_jamf_response).and_return({ text: '{"computer": {}}' })
          @it_department = create_itil_department(name: 'IT Department')
          @engineering_department = create_itil_department(name: 'Engineering')
          @marketing_department = create_itil_department(name: 'Marketing')
          @it_user = add_new_user(@account, email: 'it.user@company.com')
          @it_user.department_users.create!(department_id: @it_department.id)
          @engineering_user = add_new_user(@account, email: 'eng.user@company.com')
          @engineering_user.department_users.create!(department_id: @engineering_department.id)
          @user_without_department = add_new_user(@account, email: 'no.dept@company.com')
        end

        context 'Jamf payload contains department' do
          it 'assigns JAMF department when CI has no department and no user' do
            payload = jamf_discovery_payload(
              serial_number: 'SERIAL001',
              name: 'MacBook-No-User',
              department: @it_department.name,
              user: nil
            )

            jamf_connector = create_jamf_connector
            allow_any_instance_of(Integrations::JamfAdapter).to receive(:generate_hash).and_return(payload)
            jamf_connector.update_device('computers', { id: 1 })
            created_asset = find_asset_by_serial('SERIAL001')
            expect(created_asset.name).to eq('MacBook-No-User')
            expect(created_asset.department_id).to eq(@it_department.id)
            expect(created_asset.user_id).to be_nil
          end

          it 'assigns JAMF department when user department matches JAMF department' do
            payload = jamf_discovery_payload(
              serial_number: 'SERIAL002',
              name: 'MacBook-Matching-Dept',
              department: @it_department.name,
              user: @it_user.email
            )

            jamf_connector = create_jamf_connector
            allow_any_instance_of(Integrations::JamfAdapter).to receive(:generate_hash).and_return(payload)
            jamf_connector.update_device('computers', { id: 2 })
            created_asset = find_asset_by_serial('SERIAL002')
            expect(created_asset.name).to eq('MacBook-Matching-Dept')
            expect(created_asset.department_id).to eq(@it_department.id)
            expect(created_asset.user_id).to eq(@it_user.id)
          end

          it 'sets department to nil when user department conflicts with JAMF department' do
            payload = jamf_discovery_payload(
              serial_number: 'SERIAL003',
              name: 'MacBook-Conflict-Dept',
              department: @it_department.name,
              user: @engineering_user.email
            )

            jamf_connector = create_jamf_connector
            allow_any_instance_of(Integrations::JamfAdapter).to receive(:generate_hash).and_return(payload)
            jamf_connector.update_device('computers', { id: 3 })
            created_asset = find_asset_by_serial('SERIAL003')
            expect(created_asset.name).to eq('MacBook-Conflict-Dept')
            expect(created_asset.department_id).to be_nil
            expect(created_asset.user_id).to eq(@engineering_user.id)
          end

          it 'keeps department nil when JAMF department does not exist' do
            payload = jamf_discovery_payload(
              serial_number: 'SERIAL005',
              name: 'MacBook-Unknown-Dept',
              department: 'Unknown Department',
              user: nil
            )

            jamf_connector = create_jamf_connector
            allow_any_instance_of(Integrations::JamfAdapter).to receive(:generate_hash).and_return(payload)
            jamf_connector.update_device('computers', { id: 4 })
            created_asset = find_asset_by_serial('SERIAL005')
            expect(created_asset.name).to eq('MacBook-Unknown-Dept')
            expect(created_asset.department_id).to be_nil
            expect(created_asset.user_id).to be_nil
          end

          it 'should return nil when user is not having any departments assigned' do
            allow_any_instance_of(User).to receive(:departments).and_return(nil)
            payload = jamf_discovery_payload(
              serial_number: 'SERIAL_006',
              name: 'MacBook-Mock',
              department: @it_department.name,
              user: @it_user.email
            )

            jamf_connector = create_jamf_connector
            allow_any_instance_of(Integrations::JamfAdapter).to receive(:generate_hash).and_return(payload)
            jamf_connector.update_device('computers', { id: 401 })

            created_asset = find_asset_by_serial('SERIAL_006')
            expect(created_asset.department_id).to be_nil
          end
        end

        context 'User available without JAMF department' do
          it 'assigns user department when no JAMF department and user has department' do
            payload = jamf_discovery_payload(
              serial_number: 'SERIAL007',
              name: 'MacBook-User-Dept',
              department: nil,
              user: @it_user.email
            )

            jamf_connector = create_jamf_connector
            allow_any_instance_of(Integrations::JamfAdapter).to receive(:generate_hash).and_return(payload)
            jamf_connector.update_device('computers', { id: 5 })
            created_asset = find_asset_by_serial('SERIAL007')
            expect(created_asset.name).to eq('MacBook-User-Dept')
            expect(created_asset.department_id).to eq(@it_department.id)
            expect(created_asset.user_id).to eq(@it_user.id)
          end

          it 'keeps department nil when user has no department' do
            payload = jamf_discovery_payload(
              serial_number: 'SERIAL008',
              name: 'MacBook-No-Depts',
              department: nil,
              user: @user_without_department.email
            )

            jamf_connector = create_jamf_connector
            allow_any_instance_of(Integrations::JamfAdapter).to receive(:generate_hash).and_return(payload)
            jamf_connector.update_device('computers', { id: 6 })
            created_asset = find_asset_by_serial('SERIAL008')
            expect(created_asset.name).to eq('MacBook-No-Depts')
            expect(created_asset.department_id).to be_nil
            expect(created_asset.user_id).to eq(@user_without_department.id)
          end
        end

        context 'Either JAMF department or user is present' do
          it 'does not assign any department when no JAMF department and no user' do
            payload = jamf_discovery_payload(
              serial_number: 'SERIAL010',
              name: 'MacBook-No-Processing',
              department: nil,
              user: nil
            )

            jamf_connector = create_jamf_connector
            allow_any_instance_of(Integrations::JamfAdapter).to receive(:generate_hash).and_return(payload)
            jamf_connector.update_device('computers', { id: 7 })
            created_asset = find_asset_by_serial('SERIAL010')
            expect(created_asset.name).to eq('MacBook-No-Processing')
            expect(created_asset.department_id).to be_nil
            expect(created_asset.user_id).to be_nil
          end

          it 'does not process when asset has department and no overwrite' do
            existing_payload = jamf_discovery_payload(
              serial_number: 'SERIAL011',
              name: 'MacBook-Dept',
              department: @marketing_department.name,
              user: nil
            )

            jamf_connector = create_jamf_connector
            allow_any_instance_of(Integrations::JamfAdapter).to receive(:generate_hash).and_return(existing_payload)
            jamf_connector.update_device('computers', { id: 8 })
            update_payload = jamf_discovery_payload(
              serial_number: 'SERIAL011',
              name: 'MacBook-Updated-Name',
              department: @it_department.name,
              user: nil
            )

            allow_any_instance_of(Integrations::JamfAdapter).to receive(:overwrite_user?).and_return(false)
            allow_any_instance_of(Integrations::JamfAdapter).to receive(:generate_hash).and_return(update_payload)
            jamf_connector.update_device('computers', { id: 9 })
            asset = find_asset_by_serial('SERIAL011')
            expect(asset.department_id).to eq(@marketing_department.id)
          end

          it 'does not process when JAMF department is blank string and no user' do
            payload = jamf_discovery_payload(
              serial_number: 'SERIAL012',
              name: 'MacBook-No-User',
              department: '',
              user: nil
            )

            jamf_connector = create_jamf_connector
            allow_any_instance_of(Integrations::JamfAdapter).to receive(:generate_hash).and_return(payload)
            jamf_connector.update_device('computers', { id: 10 })
            created_asset = find_asset_by_serial('SERIAL012')
            expect(created_asset.name).to eq('MacBook-No-User')
            expect(created_asset.department_id).to be_nil
            expect(created_asset.user_id).to be_nil
          end

          it 'does not process when JAMF department is whitespace and no user' do
            payload = jamf_discovery_payload(
              serial_number: 'SERIAL013',
              name: 'MacBook-No-User',
              department: '   ',
              user: nil
            )

            jamf_connector = create_jamf_connector
            allow_any_instance_of(Integrations::JamfAdapter).to receive(:generate_hash).and_return(payload)
            jamf_connector.update_device('computers', { id: 11 })
            created_asset = find_asset_by_serial('SERIAL013')
            expect(created_asset.name).to eq('MacBook-No-User')
            expect(created_asset.department_id).to be_nil
            expect(created_asset.user_id).to be_nil
          end

          it 'when the request comes from non-jamf_client' do
            payload = jamf_discovery_payload(
              serial_number: 'SERIAL_EXPLICIT_001',
              name: 'MacBook-Explicit',
              department: @it_department.name,
              user: nil
            )

            jamf_connector = create_jamf_connector
            allow_any_instance_of(Integrations::JamfAdapter).to receive(:generate_hash).and_return(payload)
            original_set_department = Cmdb::Client::HardwareCiService.instance_method(:set_department)
            allow_any_instance_of(Cmdb::Client::HardwareCiService).to receive(:set_department) do |service|
              service.instance_variable_set(:@jamf_client, nil)
              original_set_department.bind_call(service)
            end

            expect_any_instance_of(Cmdb::Client::HardwareCiService).to receive(:find_department_id).and_call_original
            jamf_connector.update_device('computers', { id: 3003 })
            created_asset = find_asset_by_serial('SERIAL_EXPLICIT_001')
            expect(created_asset).not_to be_nil
            expect(created_asset.department_id).to eq(@it_department.id)
          end
        end

        def create_jamf_connector
          Integrations::JamfAdapter.new(@installed_app)
        end

        def find_asset_by_serial(serial_number)
          asset_field = Cmdb::CiLevel_0Field.where('string_ci_02 = ?', serial_number).first
          asset_field&.config_item
        end
      end
    end
  end
end
