# frozen_string_literal: true

require_relative '../../spec_helper'
require 'webmock'
require 'httparty'
require 'spec_helper'

module Cmdb
  module Channel
    module Device42
      RSpec.describe FreshidProxyController, type: :controller, v2_controller: true do
        routes { Cmdb::Engine.routes }
        include(Cmdb::FreshidProxyHelper)
        include(ControllerTestHelper)

        before_all do
          secret = Psych.load_file(
            Rails.root.join('config/service_configs.yml')
          )[Rails.env]['service_configs']['device_42']
          body = {
            iss: 'device_42',
            iat: (Time.now.utc.to_f * 1000).to_i,
            exp: ((Time.now.utc + 7.days).to_f * 1000).to_i,
            aud: 'Freshservice'
          }
          @token = JWT.encode(body, secret)
        end

        let(:account) { Account.current }
        before(:each) do
          setup
          request.headers['Authorization'] = "Token #{@token}"
          allow(Account).to receive(:current).and_return(account)
          allow(account).to receive(:organisation_domain).and_return('sample.freshworks.com') # Stub org domain
          org = Organisation.new(
            id: 80,
            org_uid: 'org_1',
            name: 'sample-dnd',
            msp_org: false,
            created_at: Time.zone.parse('2024-01-19 10:02:08'),
            updated_at: Time.zone.parse('2024-01-19 10:02:08'),
            domain: 'sample-dnd.myfreshworks.dev',
            alternate_domain: nil
          )
          allow(account).to receive(:organisation_from_cache).and_return(org)

          # Stub the OAuth post request
          stub_request(:post, "https://#{FRESH_ID_V2_CONFIG[:end_point]}/oauth/token")
            .with(
              query: { grant_type: 'client_credentials' },
              basic_auth: [FRESH_ID_V2_CONFIG[:client_id], FRESH_ID_V2_CONFIG[:client_secret],]
            )
            .to_return(
              status: 200,
              body: {
                access_token: 'dummy.jwt.token',
                token_type: 'bearer',
                expires_in: 3600
              }.to_json,
              headers: { 'Content-Type' => 'application/json' }
            )
        end

        context 'success scenarios' do
          it 'should register a new client/app with freshid' do
            @req_response = stub_req_resp_for_create
            request_body = @req_response[:request]
            post(:create, request_body)
            assert_response(200)
            response_data = JSON.parse(response.body).deep_symbolize_keys
            expect(response_data[:name]).to be_eql(request_body[:params][:name])
            expect(response_data[:client_id]).to_not(be_nil)
            expect(response_data[:client_secret]).to_not(be_nil)
          end

          it 'should fetch the freshid bearer token from cache' do
            @req_response = stub_req_resp_for_create
            request_body = @req_response[:request]
            token_key = Redis::RedisKeys::FID_OAUTH_TOKEN % { account_id: Account.current.id, org_id: Account.current.organisation_from_cache&.org_uid }
            allow(BaseRedis).to receive(:key_exists?).with(token_key).and_return(true)
            allow(BaseRedis).to receive(:get_key).with(Redis::RedisKeys::CHANNEL_API_JWT_ENFORCED).and_return(nil)
            allow(BaseRedis).to receive(:get_key).with(token_key).and_return('dummy.jwt.token')
            post(:create, request_body)
            assert_response(200)
            response_data = JSON.parse(response.body).deep_symbolize_keys
            expect(response_data[:name]).to be_eql(request_body[:params][:name])
            expect(response_data[:client_id]).to_not(be_nil)
            expect(response_data[:client_secret]).to_not(be_nil)
          end

          it 'should update the client/app in freshid' do
            @req_response = stub_req_resp_for_update
            app_id = @req_response[:response][:id]
            request_body = @req_response[:request]
            request_body[:params][:app_id] = app_id
            patch(:update, request_body)
            assert_response(200)
            response_data = JSON.parse(response.body).deep_symbolize_keys
            expect(response_data[:name]).to be_eql(request_body[:params][:name])
            expect(response_data[:client_id]).to_not(be_nil)
            expect(response_data[:client_secret]).to_not(be_nil)
          end

          it 'should delete the specified client/app registered in freshid' do
            @app_id = stub_req_resp_for_delete
            delete(:delete, { params: { app_id: @app_id, version: 'v2', format: 'json', app_id: @app_id, action: 'delete', version: 'private' } })
            assert_response(200)
            expect(JSON.parse(response.body)['status']).to be_eql(true)
          end
        end

        context 'app failure scenarios' do
          it 'should return error when app creation limit is exceeded' do
            @req_response = stub_req_resp_for_create_exceeding_app_limit
            request_body = @req_response[:request]
            post(:create, request_body)
            assert_response(400)
            expected_response = { 'error' => 'max_internal_apps_per_org_exceeded', 'count' => 0, 'description' => 'Max internal apps per organisation exceeded', 'details' => [{ '@type' => 'INVALID_ARGUMENT', 'field_violations' => [{ 'field' => 'MAX_INTERNAL_APPS_PER_ORG_EXCEEDED' }] }] }
            expect(JSON.parse(response.body)).to be_eql(expected_response)
          end
        end

        context 'http failure scenarios' do
          before(:each) do
            allow_any_instance_of(FreshidProxy).to receive(:call).and_raise(Net::OpenTimeout)
          end

          it 'should return internal server error when exception occurs during app creation' do
            @req_response = stub_req_resp_for_create_exceeding_app_limit
            request_body = @req_response[:request]
            post(:create, request_body)
            assert_response(500)
            expected_response = { 'message' => 'We\'re sorry, but something went wrong.' }
            expect(JSON.parse(response.body)).to be_eql(expected_response)
          end

          it 'should return internal server error when exception occurs during app deletion' do
            @app_id = stub_req_resp_for_delete
            delete(:delete, { params: { app_id: @app_id, version: 'v2', format: 'json', app_id: @app_id, action: 'delete', version: 'private' } })
            assert_response(500)
            expected_response = { 'message' => 'We\'re sorry, but something went wrong.' }
            expect(JSON.parse(response.body)).to be_eql(expected_response)
          end

          it 'should return internal server error when exception occurrs during app update' do
            @req_response = stub_req_resp_for_update
            app_id = @req_response[:response][:id]
            request_body = @req_response[:request]
            request_body[:params][:app_id] = app_id
            patch(:update, request_body)
            assert_response(500)
            expected_response = { 'message' => 'We\'re sorry, but something went wrong.' }
            expect(JSON.parse(response.body)).to be_eql(expected_response)
          end
        end

        context 'fetching org details' do
          it 'should fetch the relevant org details' do
            get(:get_org_url, format: :json)
            assert_response(200)
            response_body = JSON.parse(response.body)
            expected_response = { 'organisation_url' => 'sample.freshworks.com' }
            expected_org_url = expected_response['organisation_url']
            expect(expected_org_url).to be_eql(response_body['organisation_url'])
            expect(response_body).to be_eql(expected_response)
            expect(response).to render_template('json_response')
            expect(response.content_type).to eq('application/json; charset=utf-8')
          end

          it 'should handle an empty org_domain' do
            allow(account).to receive(:organisation_domain).and_return('') # Stub org domain
            get :get_org_url, format: :json
            expect(response).to have_http_status(:ok)
            response_body = JSON.parse(response.body)
            expect(response_body['organisation_url']).to eq('')
          end

          it 'should handle a nil org_domain' do
            allow(account).to receive(:organisation_domain).and_return(nil) # Stub org domain
            get :get_org_url, format: :json
            expect(response).to have_http_status(:ok)
            response_body = JSON.parse(response.body)
            expect(response_body['organisation_url']).to eq('')
          end
        end
      end
    end
  end
end
