# frozen_string_literal: true
require 'spec_helper'
module Channel
  module Marketplace
    RSpec.describe OrchestrationAppsController, type: :controller, v2_controller: true do
      include ::Itil::CredentialsConstants
      include ::CredentialsHelper
      before do
        setup
        stub_private_api
        options = { name: 'tanium creds 1', credential_type: Itil::CredentialsConstants::INVERT_TYPES['API Key'], credential_data: { 'credentials': {'api_key': SecureRandom.hex(16), 'api_value': 'token-valid-token' } } }
        @credential = create_test_credentials(options)
        @domain = 'tk-freshworks-api.titankube.com'
        @app_name = 'TANIUM'
      end

      it 'get_fields should return 200 if response is successful' do
        payload = [
          {
              'computed': nil,
              'id': 112,
              'entityId': 1,
              'attributeName': SecureRandom.hex(4),
              'enabled': true,
              'ephemeral': false,
              'status': 'ready',
              'fieldName': SecureRandom.hex(4),
              'assetDataType': 'boolean',
              'displayName': 'Used'
          },
          {
              'computed': nil,
              'id': 115,
              'entityId': 1,
              'attributeName': SecureRandom.hex(4),
              'enabled': false,
              'ephemeral': false,
              'status': 'ready',
              'fieldName': SecureRandom.hex(4),
              'assetDataType': 'boolean',
              'displayName': 'Computer Name'
          },
          {
              'computed': nil,
              'id': 116,
              'entityId': 2,
              'attributeName': SecureRandom.hex(4),
              'enabled': true,
              'ephemeral': false,
              'status': 'ready',
              'fieldName': SecureRandom.hex(4),
              'assetDataType': 'boolean',
              'displayName': 'Not Used'
          }
        ]
        entities_payload = [
          {
            "id": 1,
            "sourceId": 1,
            "entityName": SecureRandom.hex(4),
            "tableName": 'ci_item',
          },
          {
            "id": 2,
            "sourceId": 1,
            "entityName": SecureRandom.hex(4),
            "tableName": 'non_ci_item',
          }
        ]
        stub_request(:get, 'https://' + @domain + MkpOrchestrationAppsConstant::GET_ENTITIES[@app_name.to_sym][:rest_url]).
          with(
            headers: {
            'Accept' => 'application/json',
            'Content-Type' => 'application/json',
            'Session' => @credential.credential_data_decrypted.dig('credentials', 'api_value'),
            'User-Agent' => 'Freshdesk'
          }).to_return(status: 200, body: entities_payload.to_json.to_s, headers: {})
        stub_request(:get, 'https://' + @domain + MkpOrchestrationAppsConstant::GET_FIELDS[@app_name.to_sym][:rest_url]).
         with(
           headers: {
          'Accept' => 'application/json',
          'Content-Type' => 'application/json',
          'Session' => @credential.credential_data_decrypted.dig('credentials', 'api_value'),
          'User-Agent' => 'Freshdesk'
        }).to_return(status: 200, body: payload.to_json.to_s, headers: {})
        get(:get_fields, params: controller_params(credential_id: @credential.id, domain: @domain, app_name:@app_name)[:params])
        assert_response(200)
        parsed_respons = JSON.parse(response.body)
        expect(parsed_respons['fields'].length).to eq(1)
        expect(JSON.parse(response.body).to_s).to include(payload.first[:fieldName])
      end

      it 'get_fields should return 401 if credentials is expired ' do
        payload = {
          error: 'default',
          error_text: '{\"Message\":\"User is not authorized to access this resource with an explicit deny\"}',
          status: 401
        }
        stub_request(:get, 'https://' + @domain + MkpOrchestrationAppsConstant::GET_FIELDS[@app_name.to_sym][:rest_url]).
         with(
           headers: {
          'Accept' => 'application/json',
          'Content-Type' => 'application/json',
          'Session' => @credential.credential_data_decrypted.dig('credentials', 'api_value'),
          'User-Agent' => 'Freshdesk'
           }).to_return(status: 401, body: payload.to_json.to_s, headers: {})
        get(:get_fields, params: controller_params(credential_id: @credential.id, domain: @domain, app_name:@app_name)[:params])
        assert_response(200)
        expect(JSON.parse(response.body).to_s).to include('401')
      end

      it 'verify_credential exception handling' do
        stub_request(:get, 'https://' + @domain + MkpOrchestrationAppsConstant::VERIFY_CREDENTIAL[@app_name.to_sym][:rest_url]).
         with(
           headers: {
          'Accept' => 'application/json',
          'Content-Type' => 'application/json',
          'Session' =>  @credential.credential_data_decrypted.dig('credentials', 'api_value'),
          'User-Agent' => 'Freshdesk'
           }).to_return(status: 200, body: '', headers: {})
        expect(controller).to receive(:construct_params).and_raise('Exception - Invalid JSON passed')
        post :verify_credential, format: 'json', params: {credential_id: @credential.id, version: 'private', domain: @domain, app_name: @app_name}
        assert_response(200)
        expect(JSON.parse(response.body).to_s).to include('Error calling the verify_credential app')
      end

      it 'verify_credential should return 200 if response is successful' do
        stub_request(:get, 'https://' + @domain + MkpOrchestrationAppsConstant::VERIFY_CREDENTIAL[@app_name.to_sym][:rest_url]).
         with(
           headers: {
          'Accept' => 'application/json',
          'Content-Type' => 'application/json',
          'Session' =>  @credential.credential_data_decrypted.dig('credentials', 'api_value'),
          'User-Agent' => 'Freshdesk'
           }).to_return(status: 200, body: '', headers: {})
        post :verify_credential, format: 'json', params: {credential_id: @credential.id, version: 'private', domain: @domain, app_name: @app_name}
        assert_response(200)
      end

      it 'verify_credential should return 400 if domain is not sent' do
        stub_request(:get, 'https://' + @domain + MkpOrchestrationAppsConstant::VERIFY_CREDENTIAL[@app_name.to_sym][:rest_url]).
         with(
           headers: {
          'Accept' => 'application/json',
          'Content-Type' => 'application/json',
          'Session' =>  @credential.credential_data_decrypted.dig('credentials', 'api_value'),
          'User-Agent' => 'Freshdesk'
           }).to_return(status: 200, body: '', headers: {})
        post :verify_credential, format: 'json', params: {credential_id: @credential.id, version: 'private', app_name: @app_name}
        assert_response(400)
      end

      it 'verify_credential should return 400 if credentials is not sent' do
        stub_request(:get, 'https://' + @domain + MkpOrchestrationAppsConstant::VERIFY_CREDENTIAL[@app_name.to_sym][:rest_url]).
         with(
           headers: {
          'Accept' => 'application/json',
          'Content-Type' => 'application/json',
          'Session' =>  @credential.credential_data_decrypted.dig('credentials', 'api_value'),
          'User-Agent' => 'Freshdesk'
           }).to_return(status: 200, body: '', headers: {})
        post :verify_credential, format: 'json', params: {version: 'private', domain: @domain, app_name: @app_name}
        assert_response(400)
      end

      it 'verify_credential should return 200 and 401 in response if credentials is invalid or expired' do
        payload = {
          error: 'default',
          error_text: '{\"Message\":\"User is not authorized to access this resource with an explicit deny\"}',
          status: 401
        }
        stub_request(:get, 'https://' + @domain + MkpOrchestrationAppsConstant::VERIFY_CREDENTIAL[@app_name.to_sym][:rest_url]).
         with(
           headers: {
          'Accept' => 'application/json',
          'Content-Type' => 'application/json',
          'Session' =>  @credential.credential_data_decrypted.dig('credentials', 'api_value'),
          'User-Agent' => 'Freshdesk'
           }).to_return(status: 401, body: payload.to_s, headers: {})
        post :verify_credential, format: 'json', params: {credential_id: @credential.id, version: 'private', domain: @domain, app_name: @app_name}
        assert_response(200)
        expect(JSON.parse(response.body).to_s).to include('401')
        expect(JSON.parse(response.body).to_s).to include('authenticate')
      end

      it 'verify_credential should return 200 and 400 in response if domain in invalid' do
        stub_request(:get, 'https://' + @domain + MkpOrchestrationAppsConstant::VERIFY_CREDENTIAL[@app_name.to_sym][:rest_url]).
         with(
           headers: {
          'Accept' => 'application/json',
          'Content-Type' => 'application/json',
          'Session' =>  @credential.credential_data_decrypted.dig('credentials', 'api_value'),
          'User-Agent' => 'Freshdesk'
           }).to_return(status: 400, body: '', headers: {})
        post :verify_credential, format: 'json', params: {credential_id: @credential.id, version: 'private', domain: @domain, app_name: @app_name}
        assert_response(200)
        expect(JSON.parse(response.body).to_s).to include('400')
      end

      it 'verify_credential should return 400 if credentials is not found' do
        stub_request(:get, 'https://' + @domain + MkpOrchestrationAppsConstant::VERIFY_CREDENTIAL[@app_name.to_sym][:rest_url]).
         with(
           headers: {
          'Accept' => 'application/json',
          'Content-Type' => 'application/json',
          'Session' =>  @credential.credential_data_decrypted.dig('credentials', 'api_value'),
          'User-Agent' => 'Freshdesk'
           }).to_return(status: 200, body: '', headers: {})
        post :verify_credential, format: 'json', params: {credential_id: Faker::Base.numerify('####'), version: 'private', domain: @domain, app_name: @app_name}
        assert_response(400)
      end

      it 'verify_credential should return 200 and 500 in response for other issues' do
        stub_request(:get, 'https://' + @domain + MkpOrchestrationAppsConstant::VERIFY_CREDENTIAL[@app_name.to_sym][:rest_url]).
         with(
           headers: {
          'Accept' => 'application/json',
          'Content-Type' => 'application/json',
          'Session' =>  @credential.credential_data_decrypted.dig('credentials', 'api_value'),
          'User-Agent' => 'Freshdesk'
           }).to_return(status: 403, body: '', headers: {})
        post :verify_credential, format: 'json', params: {credential_id: @credential.id, version: 'private', domain: @domain, app_name: @app_name}
        assert_response(200)
        expect(JSON.parse(response.body).to_s).to include('403')
      end

      it 'verify_credential should return 400 if invalid credentials type is passed' do
        options = { name: SecureRandom.hex(5), credential_type: Itil::CredentialsConstants::INVERT_TYPES['No Auth'], credential_data: { 'credentials': { } } }
        invalid_credential = create_test_credentials(options)
        stub_request(:get, 'https://' + @domain + MkpOrchestrationAppsConstant::VERIFY_CREDENTIAL[@app_name.to_sym][:rest_url]).
         with(
           headers: {
          'Accept' => 'application/json',
          'Content-Type' => 'application/json',
          'Session' =>  @credential.credential_data_decrypted.dig('credentials', 'api_value'),
          'User-Agent' => 'Freshdesk'
        }).to_return(status: 403, body: '', headers: {})
        post :verify_credential, format: 'json', params: {credential_id: invalid_credential.id, version: 'private', domain: @domain, app_name: @app_name}
        assert_response(400)
      end

      def create_test_credentials(options)
        test_creds = Account.current.itil_credentials.new.tap do |credential|
          credential.name = options[:name]
          credential.credential_type = options[:credential_type]
          credential.credential_data = options[:credential_data].deep_stringify_keys!
          credential.last_updated_by = Account.current.users.first.id
          credential.active = 1
          credential.save
        end
        test_creds
      end
    end
  end
end
