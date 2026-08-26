# frozen_string_literal: true
require 'spec_helper'
module Channel
  RSpec.describe CredentialsController, type: :controller, v2_controller: true do

    before do
      setup
    end

    before_all do
      Account.current.itil_credentials.destroy_all
    end

    it 'show valid' do
      payload = { "timestamp": (Time.now.to_f * 1000).to_i, "iss": 'workflow_service' }
      token = JWT.encode(payload, '', 'HS256')
      request.headers['Authorization'] = "Bearer #{token}"
      credential = Account.current.itil_credentials.new({name: Faker::Name.name, workspace_id: Workspace.primary_workspace_display_id})
      credential.save(validate: false)
      get :show , format: 'json', params: controller_params(workspace_id: Workspace.primary_workspace_display_id , id: credential.id, version: 'channel')[:params]
      assert_response(200)
    end

    it 'show invalid' do
      payload = { "timestamp": (Time.now.to_f * 1000).to_i, "iss": 'workflow_service' }
      token = JWT.encode(payload, '', 'HS256')
      request.headers['Authorization'] = "Bearer #{token}"
      get :show , format: 'json', params: controller_params(workspace_id: Workspace.primary_workspace_display_id , id: Random.rand(999), version: 'channel')[:params]
      assert_response(404)
    end

    describe 'issuer validation' do
      let(:credential) do
        cred = Account.current.itil_credentials.new({name: Faker::Name.name, workspace_id: Workspace.primary_workspace_display_id})
        cred.save(validate: false)
        cred
      end

      context 'with valid issuer token' do
        before do
          payload = { "timestamp": (Time.now.to_f * 1000).to_i, "iss": 'workflow_service' }
          token = JWT.encode(payload, '', 'HS256')
          request.headers['Authorization'] = "Bearer #{token}"
        end

        it 'allows access when token is valid' do
          get :show, format: 'json', params: controller_params(workspace_id: Workspace.primary_workspace_display_id, id: credential.id, version: 'channel')[:params]
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        end
      end

      context 'with invalid issuer token' do
        before do
          payload = { "timestamp": (Time.now.to_f * 1000).to_i, "iss": 'wrong_service' }
          token = JWT.encode(payload, '', 'HS256')
          request.headers['Authorization'] = "Bearer #{token}"
        end

        it 'returns 401 unauthorized' do
          get :show, format: 'json', params: controller_params(workspace_id: Workspace.primary_workspace_display_id, id: credential.id, version: 'channel')[:params]
          expect(response).to have_http_status(401)
        end
      end

      context 'with missing token' do
        it 'returns 401 unauthorized' do
          get :show, format: 'json', params: controller_params(workspace_id: Workspace.primary_workspace_display_id, id: credential.id, version: 'channel')[:params]
          expect(response).to have_http_status(401)
        end
      end

      context 'with malformed token' do
        before do
          request.headers['Authorization'] = 'invalid.token.format'
        end

        it 'returns 401 unauthorized' do
          get :show, format: 'json', params: controller_params(workspace_id: Workspace.primary_workspace_display_id, id: credential.id, version: 'channel')[:params]
          expect(response).to have_http_status(401)
        end
      end
    end
  end
end
